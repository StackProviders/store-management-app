import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../app_platform.dart';
import '../app_prefs.dart';
import '../barcode.dart';
import '../device_caps.dart';
import '../scan_camera.dart';
import '../visual_search/camera_frame.dart';
import '../visual_search/live_camera.dart' show readFrameCodes;
import 'feedback.dart';
import 'premium.dart';
import 'scan_feedback.dart';

/// The scan result types travel with the scanner: every `onScan` returns one.
export 'scan_feedback.dart' show ScanOutcome, ScanReject;

/// What a shop scans: retail barcodes, IMEI / serial labels (Code 128/39/93,
/// ITF) and 2D codes. Leaving out the rest keeps each frame quick to decode.
const scannerFormats = [
  BarcodeFormat.code128,
  BarcodeFormat.code39,
  BarcodeFormat.code93,
  BarcodeFormat.codabar,
  BarcodeFormat.ean13,
  BarcodeFormat.ean8,
  BarcodeFormat.upcA,
  BarcodeFormat.upcE,
  BarcodeFormat.itf14,
  BarcodeFormat.qrCode,
  BarcodeFormat.dataMatrix,
  BarcodeFormat.pdf417,
];

/// Gets scanning ready before it is asked for: the phone's camera service, and
/// the code reader, which loads itself on the first picture it is given. The
/// first scan of the day is otherwise the slow one. Once for each run of the
/// app, and nothing is shown or asked.
Future<void> warmScanner() => _warming ??= _warmScanner();
Future<void>? _warming;

Future<void> _warmScanner() async {
  await ScanCamera.warm();
  if (!AppPlatform.isAndroid) return;
  try {
    // Any picture does: a small grey one.
    final blank = CameraFrame(width: 64, height: 64, planes: [Uint8List(64 * 64)], rowStrides: const [64], pixelStrides: const [1]);
    await readFrameCodes(blank, 0, const FrameSquare(0, 0, 64), scannerFormats);
  } catch (_) {
    // The first scan loads it, as it always did.
  }
}

/// Linear zoom added to where the camera opened, tried in turn while nothing
/// is read, so a small or distant label gets bigger on its own: roughly 1Ã—, 1.4Ã—, 2Ã—.
const _assistZoomSteps = [0.0, 0.3, 0.55];
const _assistInterval = Duration(milliseconds: 2800);

/// After a read the zoom that worked is kept this long before stepping again.
const _holdZoomAfterRead = Duration(seconds: 6);

/// Full-screen barcode / QR / IMEI scanner.
///
/// Single mode returns the first code. Continuous mode ([onScan] given) keeps
/// the camera open, de-duplicates repeats and shows a running count â€” used for
/// POS, bulk serial receiving and the serial manager.
///
/// Small labels: the camera runs at 1080p (Android's default 640Ã—480 loses
/// thin bars), and takes pinch-to-zoom, a zoom slider and tap-to-focus. A code
/// can also be read from a photo (gallery or a full-resolution camera shot),
/// which works when the preview can't focus close enough. Stepping the zoom
/// on its own while nothing is read is off unless App settings turn it on
/// ([AppPrefs.scanAutoZoom]).
class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key, this.title, this.onScan, this.hint});

  final String? title;
  final String? hint;

  /// What the screen made of the code: [ScanOutcome.accepted] counts it,
  /// [ScanOutcome.rejected] says why, which the scanner shows and sounds.
  final FutureOr<ScanOutcome> Function(String code)? onScan;

  bool get continuous => onScan != null;

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> with SingleTickerProviderStateMixin {
  // `normal`, not `noDuplicates`: on Android, noDuplicates remembers every code
  // in the whole camera frame *before* the scan window filters them, so a code
  // first seen outside the window (i.e. while aiming) was suppressed for good
  // once it was centred â€” scans never matched. Repeats are de-duplicated here
  // instead (`_seen` / `_busy`).
  // ML Kit's own auto zoom stays off: it zoomed in on a code it couldn't read
  // and never zoomed back out. The assist below steps and resets instead.
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    // Between one frame read and the next.
    detectionTimeoutMs: 40,
    initialZoom: ScanCamera.startZoom,
    cameraResolution: const Size(1920, 1080),
    formats: scannerFormats,
  );
  late final _sweep = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  /// Codes already taken. Permanent: a unit must not be added twice.
  final _seen = <String>{};

  /// Codes refused, and when. Unlike [_seen] these expire, so pointing the
  /// camera at a rejected label again explains itself again rather than
  /// going quiet — while a label held in frame is not re-reported every
  /// 700ms for as long as it is there.
  final _refused = <String, DateTime>{};
  static const _refusalCooldown = Duration(seconds: 4);

  int _accepted = 0;
  String? _last;

  /// The last outcome, shown over the camera until [_outcomeTimer] clears it.
  ScanOutcome? _outcome;
  Timer? _outcomeTimer;

  bool _busy = false;
  bool _readingPhoto = false;

  double _zoom = 0;

  /// The zoom the camera opened with. Not 0 on a phone with an ultra-wide
  /// lens: that is the far end of *its* range, and it focuses poorly up close.
  double _openZoom = 0;

  /// The zoom has been changed since, by hand or by the assist.
  bool _zoomed = false;

  /// Where the codes are looked for, and what the camera focuses on.
  Rect _window = Rect.zero;
  Size _view = Size.zero;

  /// Moments after the camera opened to make it look for focus again, if
  /// nothing has been read by then.
  static const _sweeps = [Duration(milliseconds: 700), Duration(milliseconds: 2500), Duration(seconds: 5)];
  final _sweepTimers = <Timer>[];
  bool _running = false;
  double _pinchFrom = 0;
  bool _manualZoom = false;
  int _assistStep = 0;
  Timer? _assistTimer;
  DateTime _lastReadAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Read once: changing the setting mid-scan would move the picture under
  /// whoever is aiming.
  late final bool _autoZoom = ref.read(appPrefsProvider).scanAutoZoom;

  Offset? _focusPoint;
  Timer? _focusTimer;
  bool _flash = false;
  Timer? _flashTimer;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onCamera);
    if (_autoZoom) _assistTimer = Timer.periodic(_assistInterval, (_) => _stepAssistZoom());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !context.reduceMotion) unawaited(_sweep.repeat(reverse: true));
    });
  }

  @override
  void dispose() {
    _assistTimer?.cancel();
    _controller.removeListener(_onCamera);
    for (final timer in _sweepTimers) {
      timer.cancel();
    }
    _focusTimer?.cancel();
    _flashTimer?.cancel();
    _outcomeTimer?.cancel();
    _sweep.dispose();
    unawaited(_controller.dispose());
    super.dispose();
  }

  // â”€â”€ Zoom & focus â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  /// The camera has opened: focus on the box, and nowhere else, from the
  /// first frame.
  void _onCamera() {
    final running = _controller.value.isRunning;
    // What it opened with is told a moment after it has opened; until then the
    // package says 1, the far end.
    final zoom = _controller.value.zoomScale;
    if (running && mounted && !_zoomed && zoom < 1 && zoom != _openZoom) setState(() => _openZoom = _zoom = zoom);
    if (running == _running) return;
    _running = running;
    for (final timer in _sweepTimers) {
      timer.cancel();
    }
    _sweepTimers.clear();
    if (!running || !mounted) return;
    unawaited(_focusWindow());
    final opened = DateTime.now();
    for (final after in _sweeps) {
      _sweepTimers.add(Timer(after, () {
        if (mounted && !_busy && _lastReadAt.isBefore(opened) && _focusPoint == null) unawaited(_focusWindow(sweep: true));
      }));
    }
  }

  Future<void> _focusWindow({bool sweep = false}) async {
    // The front camera has one focus for everything.
    if (_controller.value.cameraDirection == CameraFacing.front) return;
    await ScanCamera.focus(_window, view: _view, picture: _controller.value.size, sweep: sweep);
  }

  Future<void> _setZoom(double value) async {
    final zoom = value.clamp(0.0, 1.0);
    if ((zoom - _zoom).abs() < 0.004) return;
    _zoomed = true;
    setState(() => _zoom = zoom);
    try {
      await _controller.setZoomScale(zoom);
    } catch (_) {
      // Camera not running (yet): the next step or gesture applies it.
    }
  }

  void _zoomByUser(double value) {
    if (!_manualZoom) setState(() => _manualZoom = true);
    unawaited(_setZoom(value));
  }

  void _resetZoom() {
    setState(() => _manualZoom = false);
    _assistStep = 0;
    unawaited(_setZoom(_openZoom));
  }

  void _stepAssistZoom() {
    if (!_autoZoom || !mounted || _manualZoom || _busy || _readingPhoto || !_controller.value.isRunning) return;
    if (DateTime.now().difference(_lastReadAt) < _holdZoomAfterRead) return;
    _assistStep = (_assistStep + 1) % _assistZoomSteps.length;
    unawaited(_setZoom(_openZoom + _assistZoomSteps[_assistStep]));
  }

  Future<void> _focusAt(Offset position, Size size) async {
    _focusTimer?.cancel();
    setState(() => _focusPoint = position);
    _focusTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() => _focusPoint = null);
      // Long enough to read what was tapped; then the box again.
      _focusTimer = Timer(const Duration(seconds: 3), () => unawaited(_focusWindow()));
    });
    try {
      // A patch about a label wide; the package's own way where this can't be.
      final patch = Rect.fromCenter(center: position, width: size.width * 0.3, height: size.width * 0.2);
      if (await ScanCamera.focus(patch, view: size, picture: _controller.value.size, sweep: true)) return;
      await _controller.setFocusPoint(Offset(position.dx / size.width, position.dy / size.height));
    } catch (_) {
      // Fixed-focus camera or not running: nothing to do.
    }
  }

  // â”€â”€ Reading codes â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  void _onDetect(BarcodeCapture capture) {
    final code = _pickCode(capture);
    if (code == null) return;
    _lastReadAt = DateTime.now();
    unawaited(_handle(code));
  }

  Future<void> _handle(String code) async {
    if (_busy) return;
    final prefs = ref.read(appPrefsProvider);
    if (!widget.continuous) {
      _busy = true;
      _showFlash();
      await scanFeedback(prefs, outcome: const ScanOutcome.accepted());
      if (mounted) Navigator.of(context).pop(code);
      return;
    }

    if (_seen.contains(code)) return;
    final refusedAt = _refused[code];
    if (refusedAt != null && DateTime.now().difference(refusedAt) < _refusalCooldown) return;

    _busy = true;
    ScanOutcome outcome;
    try {
      outcome = await widget.onScan!(code);
    } catch (_) {
      outcome = const ScanOutcome.rejected(ScanReject.failed);
    }
    if (outcome.accepted) {
      _seen.add(code);
      _refused.remove(code);
      _showFlash();
    } else {
      _refused[code] = DateTime.now();
    }
    unawaited(scanFeedback(prefs, outcome: outcome));
    if (mounted) {
      setState(() {
        if (outcome.accepted) _accepted++;
        _last = code;
        _outcome = outcome;
      });
      _holdOutcome();
    }
    // Brief pause before the next label: a code taken is in [_seen] already.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    _busy = false;
  }

  /// Keeps the banner up long enough to read, then clears it.
  ///
  /// A refusal stays longer than an acceptance: it has something to say, and
  /// the next scan replaces it anyway.
  void _holdOutcome() {
    _outcomeTimer?.cancel();
    final accepted = _outcome?.accepted ?? true;
    _outcomeTimer = Timer(Duration(milliseconds: accepted ? 1400 : 4000), () {
      if (mounted) setState(() => _outcome = null);
    });
  }

  void _showFlash() {
    _flashTimer?.cancel();
    setState(() => _flash = true);
    _flashTimer = Timer(const Duration(milliseconds: 380), () {
      if (mounted) setState(() => _flash = false);
    });
  }

  /// The usable code nearest the frame centre â€” a box often carries several
  /// barcodes (EAN, IMEI 1/2, serial) and the one the user aimed at wins.
  String? _pickCode(BarcodeCapture capture) {
    String? best;
    var bestDistance = double.infinity;
    final size = capture.size;
    final window = size.isEmpty || _view.isEmpty ? null : areaOfPicture(_window, view: _view, picture: size);
    for (final barcode in capture.barcodes) {
      final code = normalizeScannedCode(barcode.rawValue ?? '');
      if (code.isEmpty) continue;
      final corners = barcode.corners;
      var distance = 0.0;
      if (corners.isNotEmpty && window != null) {
        // On its side the phone's picture is wider than tall, and the package
        // still says otherwise.
        final upright = (_view.width > _view.height) == (size.width > size.height) ? size : size.flipped;
        final centre = Offset(
          corners.fold<double>(0, (sum, p) => sum + p.dx) / corners.length / upright.width,
          corners.fold<double>(0, (sum, p) => sum + p.dy) / corners.length / upright.height,
        );
        // The middle of the code has to be in the box; its ends need not.
        if (!window.contains(centre)) continue;
        distance = (centre - window.center).distanceSquared;
      }
      if (best == null || distance < bestDistance) {
        best = code;
        bestDistance = distance;
      }
    }
    return best;
  }

  /// Reads codes from a gallery picture or a full-resolution camera shot. A
  /// photo holds every label on the box, so the user picks when there are
  /// several.
  Future<void> _scanPhoto() async {
    final l10n = context.l10n;
    final sources = DeviceCaps.photoSources;
    final source = sources.length == 1
        ? sources.single
        : await pickOption<ImageSource>(
            context,
            title: l10n.scanFromPhoto,
            options: sources.reversed.toList(),
            label: (s) => s == ImageSource.gallery ? l10n.chooseFromGallery : l10n.takePhoto,
            icon: (s) => s == ImageSource.gallery ? AppIcons.gallery : AppIcons.camera,
          );
    if (source == null || !mounted) return;

    XFile? file;
    try {
      // The camera app needs the camera this preview holds.
      if (source == ImageSource.camera) await _controller.stop();
      file = await ImagePicker().pickImage(source: source, requestFullMetadata: false);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (source == ImageSource.camera) unawaited(_restartCamera());
    }
    if (file == null || !mounted) return;

    setState(() => _readingPhoto = true);
    var codes = <String>[];
    var unsupported = false;
    try {
      final capture = await _controller.analyzeImage(file.path, formats: scannerFormats);
      codes = {
        for (final barcode in capture?.barcodes ?? const <Barcode>[]) normalizeScannedCode(barcode.rawValue ?? ''),
      }.where((code) => code.isNotEmpty).toList();
    } on UnsupportedError {
      unsupported = true;
    } catch (_) {
      codes = [];
    } finally {
      if (mounted) setState(() => _readingPhoto = false);
    }
    if (!mounted) return;

    if (codes.isEmpty) {
      unawaited(scanFeedback(ref.read(appPrefsProvider), outcome: const ScanOutcome.rejected(ScanReject.notFound)));
      showInfo(context, unsupported ? l10n.photoScanUnsupported : l10n.noBarcodeInPhoto);
      return;
    }
    final code = codes.length == 1
        ? codes.single
        : await pickOption<String>(context, title: l10n.codesInPhoto(codes.length), options: codes, label: (c) => c, icon: (_) => AppIcons.barcode);
    if (code == null || !mounted) return;
    _lastReadAt = DateTime.now();
    await _handle(code);
  }

  Future<void> _restartCamera() async {
    // Coming back from another app also restarts it (MobileScanner's
    // lifecycle handling); only start when that hasn't happened.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final state = _controller.value;
    if (!mounted || state.isRunning || state.isStarting) return;
    try {
      await _controller.start();
    } catch (_) {
      // Shown by the preview's error view.
    }
  }

  // â”€â”€ UI â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final l10n = context.l10n;
    final width = math.min(size.width * 0.84, 440.0);
    final window = _window = Rect.fromCenter(center: Offset(size.width / 2, size.height * 0.38), width: width, height: math.min(width * 0.62, 250.0));
    if (_view != size) {
      _view = size;
      // Turned on its side: the box is elsewhere in the picture.
      if (_running) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? unawaited(_focusWindow()) : null);
    }
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        // The theme's own icon colour wins over `foregroundColor`.
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        title: Text(widget.title ?? l10n.scan, style: const TextStyle(color: Colors.white)),
        actions: [
          ValueListenableBuilder<MobileScannerState>(
            valueListenable: _controller,
            builder: (context, state, _) => IconButton(
              tooltip: l10n.flash,
              icon: Icon(state.torchState == TorchState.on ? AppIcons.flashOn : AppIcons.flashOff),
              onPressed: state.torchState == TorchState.unavailable ? null : () => _controller.toggleTorch(),
            ),
          ),
          IconButton(tooltip: l10n.switchCamera, icon: const Icon(AppIcons.cameraSwitch), onPressed: () => _controller.switchCamera()),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            // Wider than the box drawn: the package drops a code with one corner
            // outside, and [_pickCode] keeps to the box itself.
            scanWindow: Rect.fromCenter(center: window.center, width: size.width, height: window.height * 1.7),
            errorBuilder: (context, error) => _CameraError(error: error, onPhoto: _scanPhoto),
          ),
          // Pinch to zoom, tap to focus â€” over the preview, under the controls.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTapUp: (details) => _focusAt(details.localPosition, size),
              onScaleStart: (_) => _pinchFrom = _zoom,
              onScaleUpdate: (details) {
                if (details.pointerCount < 2) return;
                _zoomByUser(_pinchFrom + (details.scale - 1) * 0.5);
              },
            ),
          ),
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _sweep,
              builder: (context, _) => CustomPaint(
                size: size,
                painter: ScanOverlay(window, sweep: _sweep.isAnimating ? _sweep.value : null, success: _flash),
              ),
            ),
          ),
          if (_focusPoint != null)
            Positioned(
              left: _focusPoint!.dx - 32,
              top: _focusPoint!.dy - 32,
              child: const IgnorePointer(child: _FocusRing()),
            ),
          Positioned(
            left: 24,
            right: 24,
            top: window.bottom + 20,
            child: IgnorePointer(
              child: Column(
                children: [
                  Text(
                    widget.hint ?? l10n.pointCameraHint,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.scannerGesturesHint,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: Insets.md),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ZoomBar(value: _zoom, auto: _autoZoom && !_manualZoom, onChanged: _zoomByUser, onReset: _resetZoom),
                    const SizedBox(height: Insets.sm),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _GlassButton(
                        key: const ValueKey('scan-photo'),
                        icon: AppIcons.image,
                        label: l10n.scanFromPhoto,
                        onTap: _readingPhoto ? null : _scanPhoto,
                      ),
                    ),
                    if (widget.continuous) ...[
                      const SizedBox(height: Insets.md),
                      if (_outcome case final outcome? when !outcome.accepted || outcome.message != null)
                        _OutcomeBanner(outcome: outcome),
                      Card(
                        margin: EdgeInsets.zero,
                        color: Colors.white,
                        child: Padding(
                          padding: const EdgeInsets.all(Insets.md),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: AppColors.brand,
                                child: Text('$_accepted', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                              ),
                              const SizedBox(width: Insets.md),
                              Expanded(
                                child: Text(
                                  _last == null ? l10n.scannedItemsAppearHere : l10n.lastScanned(_last!),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.black87),
                                ),
                              ),
                              FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.done)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (_readingPhoto)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black54,
                child: Center(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Insets.xl, vertical: Insets.lg),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)),
                          const SizedBox(width: Insets.md),
                          Text(l10n.readingPhoto),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Zoom slider with âˆ’ / + ends; "Auto" while the assist drives it.
class _ZoomBar extends StatelessWidget {
  const _ZoomBar({required this.value, required this.auto, required this.onChanged, required this.onReset});
  final double value;
  final bool auto;
  final ValueChanged<double> onChanged;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DecoratedBox(
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(999)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            IconButton(
              tooltip: l10n.zoomOut,
              color: Colors.white,
              icon: const Icon(AppIcons.zoomOut, size: 20),
              onPressed: () => onChanged(value - 0.1),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  activeTrackColor: Colors.white,
                  inactiveTrackColor: Colors.white24,
                  thumbColor: Colors.white,
                  overlayColor: Colors.white24,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                ),
                child: Slider(value: value.clamp(0.0, 1.0), onChanged: onChanged),
              ),
            ),
            IconButton(
              tooltip: l10n.zoomIn,
              color: Colors.white,
              icon: const Icon(AppIcons.zoomIn, size: 20),
              onPressed: () => onChanged(value + 0.1),
            ),
            // With auto zoom off and the slider untouched there is nothing to
            // say, so the chip stays out of the way.
            if (auto || value > 0)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: ActionChip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: auto ? AppColors.brand : Colors.white.withValues(alpha: 0.15),
                  side: BorderSide.none,
                  labelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                  label: Text(auto ? l10n.autoZoom : l10n.resetZoom),
                  onPressed: auto ? null : onReset,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FocusRing extends StatelessWidget {
  const _FocusRing();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1.35, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
      ),
    );
  }
}

/// Camera unavailable (permission denied, in useâ€¦): say why, and offer a photo.
class _CameraError extends StatelessWidget {
  const _CameraError({required this.error, required this.onPhoto});
  final MobileScannerException error;
  final VoidCallback onPhoto;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(Insets.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(AppIcons.camera, color: Colors.white70, size: 48),
              const SizedBox(height: Insets.md),
              Text(
                denied ? l10n.cameraPermissionDenied : l10n.cameraUnavailable,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
              const SizedBox(height: Insets.lg),
              FilledButton.icon(onPressed: onPhoto, icon: const Icon(AppIcons.image), label: Text(l10n.scanFromPhoto)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The dimmed picture with a framed opening, here and over the live photo
/// search (live_search_screen.dart).
class ScanOverlay extends CustomPainter {
  ScanOverlay(this.window, {this.sweep, this.success = false});
  final Rect window;

  /// 0â€“1 position of the moving scan line, or null for none (reduced motion).
  final double? sweep;
  final bool success;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius(window, const Radius.circular(18));
    final background = Path()..addRect(Offset.zero & size);
    final hole = Path()..addRRect(frame);
    canvas.drawPath(Path.combine(PathOperation.difference, background, hole), Paint()..color = Colors.black54);

    final color = success ? const Color(0xFF22C55E) : AppColors.brand;
    canvas.drawRRect(
      frame,
      Paint()
        ..color = color.withValues(alpha: success ? 0.9 : 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = success ? 3 : 1.5,
    );

    // Corner brackets.
    const arm = 26.0;
    final corner = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    final r = window;
    for (final (start, a, b) in [
      (r.topLeft, const Offset(arm, 0), const Offset(0, arm)),
      (r.topRight, const Offset(-arm, 0), const Offset(0, arm)),
      (r.bottomLeft, const Offset(arm, 0), const Offset(0, -arm)),
      (r.bottomRight, const Offset(-arm, 0), const Offset(0, -arm)),
    ]) {
      canvas.drawLine(start, start + a, corner);
      canvas.drawLine(start, start + b, corner);
    }

    if (sweep != null && !success) {
      final y = r.top + 14 + (r.height - 28) * sweep!;
      final line = Rect.fromLTRB(r.left + 18, y - 1, r.right - 18, y + 1);
      canvas.drawRect(
        line,
        Paint()..shader = LinearGradient(colors: [color.withValues(alpha: 0), color, color.withValues(alpha: 0)]).createShader(line),
      );
    }
  }

  @override
  bool shouldRepaint(covariant ScanOverlay oldDelegate) =>
      oldDelegate.window != window || oldDelegate.sweep != sweep || oldDelegate.success != success;
}

/// Desktop stand-in for the camera scanner (no camera scanning on Windows): a
/// USB or Bluetooth barcode reader types the code and presses Enter, or the
/// user types it. Same single / continuous behaviour as [ScannerScreen].
class ReaderScanScreen extends ConsumerStatefulWidget {
  const ReaderScanScreen({super.key, this.title, this.onScan, this.hint});

  final String? title;
  final String? hint;
  final FutureOr<ScanOutcome> Function(String code)? onScan;

  bool get continuous => onScan != null;

  @override
  ConsumerState<ReaderScanScreen> createState() => _ReaderScanScreenState();
}

class _ReaderScanScreenState extends ConsumerState<ReaderScanScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  final _seen = <String>{};
  int _accepted = 0;
  String? _last;

  /// The last outcome, shown above the entry box until it is cleared.
  ScanOutcome? _outcome;
  Timer? _outcomeTimer;

  bool _busy = false;

  @override
  void dispose() {
    _outcomeTimer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = normalizeScannedCode(_code.text);
    if (code.isEmpty || _busy) return;
    final prefs = ref.read(appPrefsProvider);
    if (!widget.continuous) {
      await scanFeedback(prefs, outcome: const ScanOutcome.accepted());
      if (mounted) Navigator.of(context).pop(code);
      return;
    }
    _busy = true;
    // Typed or fired by a hardware reader, a repeat is a deliberate act here
    // rather than the camera seeing the same label again — so it is answered
    // every time, including to say it is already on the list.
    ScanOutcome outcome;
    if (_seen.contains(code)) {
      outcome = const ScanOutcome.rejected(ScanReject.alreadyAdded);
    } else {
      try {
        outcome = await widget.onScan!(code);
      } catch (_) {
        outcome = const ScanOutcome.rejected(ScanReject.failed);
      }
      if (outcome.accepted) _seen.add(code);
    }
    unawaited(scanFeedback(prefs, outcome: outcome));
    if (mounted) {
      setState(() {
        if (outcome.accepted) _accepted++;
        _last = code;
        _outcome = outcome;
      });
      _outcomeTimer?.cancel();
      _outcomeTimer = Timer(Duration(milliseconds: outcome.accepted ? 1400 : 4000), () {
        if (mounted) setState(() => _outcome = null);
      });
      _code.clear();
      _focus.requestFocus();
    }
    _busy = false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? l10n.scan)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(Insets.xl),
            children: [
              const Center(child: IconTile(AppIcons.barcode, size: 72, radius: 24)),
              const SizedBox(height: Insets.lg),
              Text(widget.hint ?? l10n.scanWithReaderHint, textAlign: TextAlign.center, style: context.text.titleMedium),
              const SizedBox(height: Insets.xl),
              if (_outcome case final outcome? when !outcome.accepted || outcome.message != null) ...[
                _OutcomeBanner(outcome: outcome),
                const SizedBox(height: Insets.sm),
              ],
              TextField(
                key: const ValueKey('reader-code'),
                controller: _code,
                focusNode: _focus,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: l10n.typeOrScanCode,
                  prefixIcon: const Icon(AppIcons.scan),
                  suffixIcon: IconButton(tooltip: l10n.useCode, icon: const Icon(AppIcons.check), onPressed: _submit),
                ),
              ),
              if (widget.continuous) ...[
                const SizedBox(height: Insets.lg),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(Insets.md),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: AppColors.brand,
                          child: Text('$_accepted', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: Insets.md),
                        Expanded(
                          child: Text(
                            _last == null ? l10n.scannedItemsAppearHere : l10n.lastScanned(_last!),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.done)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// `rootNavigator: true` matters on the tab screens (Sales, Items, Parties).
// Their Navigator is a StatefulShellBranch's, which lives inside the shell's
// IndexedStack. A route pushed there is a child of that stack, not a page over
// the app: the scanner mounted and ran (camera on, ML Kit decoding) but never
// painted, Back didn't reach it, and the shell then stopped switching tabs —
// the tab bar moved while the body stayed on the old branch. The root
// navigator is the one `fullscreenDialog` means, and it leaves the branches
// alone.

/// Opens the scanner and returns one code (or null).
Future<String?> scanOnce(BuildContext context, {String? title, String? hint}) {
  return Navigator.of(context, rootNavigator: true).push<String>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => DeviceCaps.cameraScanner ? ScannerScreen(title: title, hint: hint) : ReaderScanScreen(title: title, hint: hint),
    ),
  );
}

/// Opens the scanner in continuous mode.
Future<void> scanContinuous(BuildContext context, {required FutureOr<ScanOutcome> Function(String) onScan, String? title, String? hint}) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => DeviceCaps.cameraScanner
          ? ScannerScreen(title: title, hint: hint, onScan: onScan)
          : ReaderScanScreen(title: title, hint: hint, onScan: onScan),
    ),
  );
}

/// What became of the last scanned code, over the camera.
///
/// The screens behind the scanner report with a snackbar on their own
/// context, which a full-screen scanner covers completely: a serial that was
/// already sold buzzed and explained nothing. This says it where the person
/// is actually looking, and stays up long enough to read.
class _OutcomeBanner extends StatelessWidget {
  const _OutcomeBanner({required this.outcome});

  final ScanOutcome outcome;

  /// What to say when the screen that refused the code added nothing.
  static String describe(BuildContext context, ScanOutcome outcome) {
    final l10n = context.l10n;
    final message = outcome.message;
    if (message != null && message.isNotEmpty) return message;
    return switch (outcome.rejection) {
      // Only reached for a rejection: an acceptance with nothing to add shows
      // no banner at all, because the flash and the count already said it.
      null => '',
      ScanReject.notFound => l10n.scanNotFound,
      ScanReject.alreadySold => l10n.scanAlreadySold,
      ScanReject.alreadyAdded => l10n.scanAlreadyAdded,
      ScanReject.alreadyExists => l10n.serialExists,
      ScanReject.notForThisItem => l10n.scanNotForThisItem,
      ScanReject.failed => l10n.scanLookupFailed,
    };
  }

  @override
  Widget build(BuildContext context) {
    // Colour carries the same three-way meaning as the three tones: taken,
    // understood but unusable, wrong.
    final (color, icon) = switch (outcome.rejection) {
      null => (context.status.success, AppIcons.check),
      ScanReject.alreadySold || ScanReject.alreadyAdded || ScanReject.alreadyExists => (context.status.warning, AppIcons.warning),
      _ => (context.status.danger, AppIcons.error),
    };
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: Insets.sm),
        padding: const EdgeInsets.symmetric(horizontal: Insets.md, vertical: Insets.md - 2),
        decoration: BoxDecoration(color: color, borderRadius: Radii.field),
        child: Row(children: [
          Icon(icon, size: 20, color: Colors.white),
          const SizedBox(width: Insets.sm),
          Expanded(
            child: Text(
              describe(context, outcome),
              maxLines: 3,
              style: context.text.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ]),
      ),
    );
  }
}
