import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/device_caps.dart';
import '../../core/models/models.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/scan_lookup.dart';
import '../../core/visual_search/camera_frame.dart';
import '../../core/visual_search/embedding_index.dart';
import '../../core/visual_search/live_camera.dart';
import '../../core/visual_search/live_recognizer.dart';
import '../../core/visual_search/look_index.dart';
import '../../core/visual_search/model_manager.dart';
import '../../core/visual_search/onnx_embedder.dart';
import '../../core/visual_search/visual_search.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/scan_feedback.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';
import 'live_panel.dart';
import 'live_teach_sheet.dart';
import 'visual_search_sheet.dart';

/// Whether photo search opens the live camera: a phone, with the AI model on
/// it (docs/VISUAL_SEARCH.md §11). Anywhere else it is the sheet it was.
final liveSearchProvider = Provider<bool>((ref) => DeviceCaps.liveCamera && ref.watch(installedVisualModelProvider) != null);

/// How the screen reads codes off a frame. Replaced in tests.
final frameCodeReaderProvider = Provider<FrameCodeReader>((ref) => (frame, rotation, square) => readFrameCodes(frame, rotation, square, scannerFormats));

/// Point the camera at a product and it says which one it is (NEXT_TASKS ২২).
///
/// Everything happens on the phone: frames go to the AI model here and are
/// compared with the shop's looks kept here (look_index.dart). Nothing is ever
/// chosen without a tap, however sure it is: a product the shop never showed
/// it can look like one it did. A barcode is another matter, and is taken as
/// the scanner takes it.
///
/// With [onAdd] the camera stays open and each tap puts a product on the bill;
/// without it the first product picked is the answer.
class LiveSearchScreen extends ConsumerStatefulWidget {
  const LiveSearchScreen({super.key, this.onAdd, this.onCode});

  /// Puts a product on the bill. False when the person backed out of it.
  final Future<bool> Function(Item item)? onAdd;

  /// A barcode that is this shop's.
  final Future<ScanOutcome> Function(ScanMatch match)? onCode;

  @override
  ConsumerState<LiveSearchScreen> createState() => _LiveSearchScreenState();
}

enum _Problem { denied, camera, model }

class _LiveSearchScreenState extends ConsumerState<LiveSearchScreen> with WidgetsBindingObserver {
  late final VisualIndexController _index = ref.read(visualIndexProvider.notifier);
  late final LiveRecognizer _recognizer = LiveRecognizer(
    embed: (tensor) {
      final embedder = ref.read(onnxEmbedderProvider);
      if (embedder == null) throw const EmbedException(EmbedFailure.session, 'no model installed');
      return embedder.embedTensor(tensor);
    },
    rank: (vector) => ref.read(visualSearchProvider).rankOnDevice(vector),
  );
  final _hold = LiveHold();

  LiveCamera? _camera;
  bool _open = false;
  bool _torch = false;
  _Problem? _problem;

  /// A frame is being read: the ones that come meanwhile are let go.
  bool _busy = false;

  /// Something else is on screen.
  bool _away = false;

  /// The model has answered once, so it is loaded.
  bool _awake = false;

  /// The last clear look, to show when teaching.
  FrameRequest? _picture;

  int _added = 0;
  ScanOutcome? _notice;
  Timer? _noticeTimer;

  bool get _keepsOpen => widget.onAdd != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // A phone on its side has no room for the product and the answer both.
      if (MediaQuery.sizeOf(context).shortestSide < 600) {
        unawaited(SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]));
      }
      unawaited(_start());
      unawaited(_fetchLooks());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _noticeTimer?.cancel();
    unawaited(_camera?.dispose());
    unawaited(SystemChrome.setPreferredOrientations(DeviceCaps.orientations));
    super.dispose();
  }

  /// What the shop's other phones taught since. An older server has nothing to
  /// give, so this phone reads the photos itself, as it always did.
  Future<void> _fetchLooks() async {
    await ref.read(lookIndexProvider.notifier).pull();
    if (mounted && !ref.read(lookIndexProvider).served) unawaited(_index.start());
  }

  // The camera.

  Future<void> _start() async {
    if (_camera != null) return;
    final camera = _camera = ref.read(liveCameraProvider)();
    try {
      await camera.start(_onFrame);
      if (!mounted || _camera != camera) return unawaited(camera.dispose());
      setState(() {
        _open = true;
        _problem = null;
      });
    } on LiveCameraException catch (error) {
      unawaited(camera.dispose());
      if (_camera == camera) _camera = null;
      if (mounted) setState(() => _problem = error.denied ? _Problem.denied : _Problem.camera);
    }
  }

  Future<void> _stop() async {
    final camera = _camera;
    _camera = null;
    if (mounted) {
      setState(() {
        _open = false;
        _torch = false;
      });
    }
    await camera?.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Not `inactive`: asking for the camera is that already.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      unawaited(_stop());
    } else if (state == AppLifecycleState.resumed && !_away && _problem != _Problem.model) {
      unawaited(_start());
    }
  }

  @override
  void didHaveMemoryPressure() => unawaited(_index.releaseResources());

  /// Does [work] over this screen. [closing] lets the camera go first: what
  /// opens may want it (the barcode scanner in the item picker, the gallery).
  Future<T> _aside<T>(Future<T> Function() work, {bool closing = false}) async {
    _away = true;
    if (closing) await _stop();
    try {
      return await work();
    } finally {
      _away = false;
      if (mounted) {
        _recognizer.reset();
        setState(_hold.clear);
        if (closing && _problem != _Problem.model) unawaited(_start());
      }
    }
  }

  // Reading frames.

  /// The room the picture has: less than the screen under the offline bar.
  Size _view = Size.zero;

  static Rect _guide(Size size) {
    final side = math.min(math.min(size.width * 0.74, size.height * 0.42), 340.0);
    return Rect.fromCenter(center: Offset(size.width / 2, size.height * 0.34), width: side, height: side);
  }

  void _onFrame(CameraFrame frame, int rotation) {
    if (!mounted || _away || _busy || _problem != null || _view.isEmpty) return;
    final model = ref.read(installedVisualModelProvider)?.manifest;
    if (model == null) return;
    final size = _view;
    final guide = _guide(size);
    final turned = rotation == 90 || rotation == 270;
    final square = squareUnder(
      guide: (left: guide.left, top: guide.top, side: guide.width),
      viewWidth: size.width,
      viewHeight: size.height,
      uprightWidth: (turned ? frame.height : frame.width).toDouble(),
      uprightHeight: (turned ? frame.width : frame.height).toDouble(),
    );
    _busy = true;
    unawaited(_readCodes(frame, rotation, square));
    unawaited(_read(FrameRequest(
      frame: frame,
      rotation: rotation,
      square: square,
      cropWidth: model.inputWidth,
      cropHeight: model.inputHeight,
    )).whenComplete(() => _busy = false));
  }

  Future<void> _read(FrameRequest request) async {
    try {
      final reading = await compute(readFrame, request);
      if (!mounted || _away) return;
      final kept = await _recognizer.add(reading);
      if (!mounted || _away) return;
      if (kept) _picture = request;
      setState(() {
        _awake = _awake || kept;
        _hold.update(_coded ?? _recognizer.view, DateTime.now());
      });
    } on EmbedException {
      if (!mounted) return;
      setState(() => _problem = _Problem.model);
      unawaited(_stop());
    }
    // A breath between frames: the preview and the battery need one.
    await Future<void>.delayed(const Duration(milliseconds: 60));
  }

  // Barcodes.

  bool _readingCode = false;
  DateTime _codeReadAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Codes that are not this shop's: the maker's own is on every packet, and
  /// says nothing here.
  final _foreign = <String>{};

  /// Codes taken already, and what each stands for.
  final _taken = <String, ScanMatch>{};

  /// The product whose barcode is in view, and when it was last read. There is
  /// no guessing at its looks then.
  Item? _codedItem;
  DateTime _codedAt = DateTime.fromMillisecondsSinceEpoch(0);

  LiveView? get _coded {
    final item = _codedItem;
    if (item == null || DateTime.now().difference(_codedAt) > const Duration(seconds: 2)) return null;
    return LiveFound(VisualMatch(item: item, score: 1));
  }

  /// A serial number is one unit, gone once it is on the bill; an item's own
  /// code is every packet of it.
  void _sawCode(ScanMatch match) {
    if (match.serial != null) return;
    _codedItem = match.item;
    _codedAt = DateTime.now();
  }

  Future<void> _readCodes(CameraFrame frame, int rotation, FrameSquare square) async {
    if (_readingCode || !ref.read(itemScanProvider)) return;
    if (DateTime.now().difference(_codeReadAt) < const Duration(milliseconds: 700)) return;
    _readingCode = true;
    _codeReadAt = DateTime.now();
    try {
      for (final code in await ref.read(frameCodeReaderProvider)(frame, rotation, square)) {
        if (!mounted || _away) return;
        if (_foreign.contains(code)) continue;
        if (_taken[code] case final match?) {
          _sawCode(match);
          continue;
        }
        final match = await resolveScannedCode(ref, code);
        if (!mounted || _away) return;
        if (match == null) {
          _foreign.add(code);
          continue;
        }
        _taken[code] = match;
        await _takeCode(match);
        _sawCode(match);
        return;
      }
    } on ApiException {
      // No connection to ask about a serial: the camera goes on looking.
    } catch (_) {
      // No code reader here, or a picture it could not read.
    } finally {
      _readingCode = false;
    }
  }

  Future<void> _takeCode(ScanMatch match) async {
    final onCode = widget.onCode;
    if (onCode == null) return _finish(match.item);
    final outcome = await _aside(() => onCode(match), closing: _asks(match.item));
    if (mounted) _say(outcome, match.item);
  }

  // What the person does.

  /// Adding this one opens a sheet that may want the camera (serial numbers).
  static bool _asks(Item item) => item.serialNoTracking || item.countsByOption;

  void _finish(Item item) {
    unawaited(scanFeedback(ref.read(appPrefsProvider), outcome: const ScanOutcome.accepted()));
    Navigator.of(context).pop(item);
  }

  Future<void> _take(Item item) async {
    final add = widget.onAdd;
    if (add == null) return _finish(item);
    final added = await _aside(() => add(item), closing: _asks(item));
    if (mounted && added) _say(const ScanOutcome.accepted(), item);
  }

  void _say(ScanOutcome outcome, Item item) {
    unawaited(scanFeedback(ref.read(appPrefsProvider), outcome: outcome));
    _noticeTimer?.cancel();
    setState(() {
      if (outcome.accepted) _added++;
      _notice = outcome.accepted ? ScanOutcome.accepted(message: outcome.message ?? context.l10n.liveAdded(item.name)) : outcome;
    });
    _noticeTimer = Timer(Duration(milliseconds: outcome.accepted ? 1800 : 4000), () {
      if (mounted) setState(() => _notice = null);
    });
  }

  void _tap(VoidCallback action) {
    if (_hold.settled(DateTime.now())) action();
  }

  /// The person says which product it is, and the camera may keep that look.
  Future<void> _pickByName() async {
    final views = _recognizer.views;
    final picture = _picture;
    final picked = await _aside<Item?>(() async {
      final item = await pickItem(context, type: 'product');
      if (item == null || !mounted) return null;
      final mayTeach = ref.read(storeProvider)?.can('items', 'update') ?? false;
      if (!mayTeach || views.isEmpty || picture == null) return item;
      final remembered = await showLiveTeachSheet(context, item: item, views: views, picture: picture);
      if (remembered == null) return null;
      if (remembered && mounted && !_keepsOpen) showSuccess(context, context.l10n.liveRemembered(item.name));
      return item;
    }, closing: true);
    if (picked != null && mounted) await _take(picked);
  }

  Future<void> _fromPhoto() async {
    final item = await _aside(() => showVisualSearchSheet(context, live: false), closing: true);
    if (item != null && mounted) await _take(item);
  }

  // On screen.

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        // The theme's own icon colour wins over `foregroundColor`.
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        title: Text(l10n.findByPhoto, style: const TextStyle(color: Colors.white)),
        actions: [
          IconButton(
            tooltip: l10n.flash,
            icon: Icon(_torch ? AppIcons.flashOn : AppIcons.flashOff),
            onPressed: _open
                ? () {
                    setState(() => _torch = !_torch);
                    unawaited(_camera?.setTorch(_torch));
                  }
                : null,
          ),
          IconButton(tooltip: l10n.chooseFromGallery, icon: const Icon(AppIcons.gallery), onPressed: _fromPhoto),
        ],
      ),
      body: LayoutBuilder(builder: (context, constraints) => _body(context, _view = constraints.biggest)),
    );
  }

  Widget _body(BuildContext context, Size size) {
    final l10n = context.l10n;
    final camera = _camera;
    final problem = _problem;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_open && camera != null)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) => unawaited(camera.focusOn(_onPicture(details.localPosition, size, camera.upright))),
            child: ClipRect(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox.fromSize(size: camera.upright, child: camera.preview()),
              ),
            ),
          ),
        if (problem == null)
          IgnorePointer(child: CustomPaint(size: size, painter: ScanOverlay(_guide(size), success: _hold.shown is LiveFound))),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: LivePanel(
            view: _hold.shown,
            ready: _open && _awake,
            problem: switch (problem) {
              null => null,
              _Problem.denied => l10n.cameraPermissionDenied,
              _Problem.camera => l10n.cameraUnavailable,
              _Problem.model => l10n.aiFailedRuntime,
            },
            knows: ref.watch(lookIndexProvider.select((looks) => looks.products)),
            teaches: ref.watch(storeProvider.select((store) => store?.can('items', 'update') ?? false)),
            added: _keepsOpen ? _added : null,
            notice: _notice,
            onPick: (item) => _tap(() => unawaited(_take(item))),
            onByName: () => _tap(() => unawaited(_pickByName())),
            onPhoto: _fromPhoto,
            onDone: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
  }

  /// A point of the screen as a point of the picture that covers it.
  static Offset _onPicture(Offset point, Size view, Size picture) {
    final scale = math.max(view.width / picture.width, view.height / picture.height);
    return Offset(
      ((point.dx + (picture.width * scale - view.width) / 2) / (picture.width * scale)).clamp(0.0, 1.0),
      ((point.dy + (picture.height * scale - view.height) / 2) / (picture.height * scale)).clamp(0.0, 1.0),
    );
  }
}
