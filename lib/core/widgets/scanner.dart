import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../app_prefs.dart';
import '../barcode.dart';

/// Full-screen barcode / QR / IMEI scanner.
///
/// Single mode returns the first code. Continuous mode ([onScan] given) keeps
/// the camera open, de-duplicates repeats and shows a running count — used for
/// POS, bulk serial receiving and the serial manager.
class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key, this.title, this.onScan, this.hint});

  final String? title;
  final String? hint;

  /// Return `true` if the code was accepted (counts it), `false` to reject.
  final FutureOr<bool> Function(String code)? onScan;

  bool get continuous => onScan != null;

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  // `normal`, not `noDuplicates`: on Android, noDuplicates remembers every code
  // in the whole camera frame *before* the scan window filters them, so a code
  // first seen outside the window (i.e. while aiming) was suppressed for good
  // once it was centred — scans never matched. Repeats are de-duplicated here
  // instead (`_seen` / `_busy`).
  final _controller = MobileScannerController(detectionSpeed: DetectionSpeed.normal, detectionTimeoutMs: 150, autoZoom: true);
  final _seen = <String>{};
  int _accepted = 0;
  String? _last;
  bool _busy = false;
  bool _torch = false;

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy) return;
    final code = _pickCode(capture);
    if (code == null) return;

    final prefs = ref.read(appPrefsProvider);
    if (!widget.continuous) {
      _busy = true;
      if (prefs.scanVibrate) await HapticFeedback.mediumImpact();
      if (prefs.scanSound) await SystemSound.play(SystemSoundType.click);
      if (mounted) Navigator.of(context).pop(code);
      return;
    }

    if (_seen.contains(code)) return;
    _busy = true;
    final accepted = await widget.onScan!(code);
    _seen.add(code);
    if (accepted) {
      if (prefs.scanVibrate) await HapticFeedback.mediumImpact();
      if (prefs.scanSound) await SystemSound.play(SystemSoundType.click);
    } else if (prefs.scanVibrate) {
      await HapticFeedback.heavyImpact();
    }
    if (mounted) {
      setState(() {
        if (accepted) _accepted++;
        _last = code;
      });
    }
    // Brief pause so one physical scan isn't counted twice.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    _busy = false;
  }

  /// The usable code nearest the frame centre — a box often carries several
  /// barcodes (EAN, IMEI 1/2, serial) and the one the user aimed at wins.
  String? _pickCode(BarcodeCapture capture) {
    String? best;
    var bestDistance = double.infinity;
    final size = capture.size;
    for (final barcode in capture.barcodes) {
      final code = normalizeScannedCode(barcode.rawValue ?? '');
      if (code.isEmpty) continue;
      final corners = barcode.corners;
      var distance = 0.0;
      if (corners.isNotEmpty && !size.isEmpty) {
        final cx = corners.fold<double>(0, (sum, p) => sum + p.dx) / corners.length;
        final cy = corners.fold<double>(0, (sum, p) => sum + p.dy) / corners.length;
        distance = (Offset(cx, cy) - size.center(Offset.zero)).distanceSquared;
      }
      if (best == null || distance < bestDistance) {
        best = code;
        bestDistance = distance;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final window = Rect.fromCenter(center: Offset(size.width / 2, size.height * 0.42), width: size.width * 0.78, height: 220);
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text(widget.title ?? context.l10n.scan, style: const TextStyle(color: Colors.white)),
        actions: [
          IconButton(
            tooltip: context.l10n.flash,
            icon: Icon(_torch ? AppIcons.flashOn : AppIcons.flashOff),
            onPressed: () async {
              await _controller.toggleTorch();
              setState(() => _torch = !_torch);
            },
          ),
          IconButton(tooltip: context.l10n.switchCamera, icon: const Icon(AppIcons.cameraSwitch), onPressed: () => _controller.switchCamera()),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect, scanWindow: window),
          IgnorePointer(child: CustomPaint(size: size, painter: _ScanOverlay(window))),
          Positioned(
            left: 24,
            right: 24,
            top: window.bottom + 24,
            child: Text(
              widget.hint ?? context.l10n.pointCameraHint,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
          ),
          if (widget.continuous)
            Positioned(
              left: 16,
              right: 16,
              bottom: 24,
              child: SafeArea(
                child: Card(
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
                            _last == null ? context.l10n.scannedItemsAppearHere : context.l10n.lastScanned(_last!),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.black87),
                          ),
                        ),
                        FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.l10n.done)),
                      ],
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

class _ScanOverlay extends CustomPainter {
  _ScanOverlay(this.window);
  final Rect window;

  @override
  void paint(Canvas canvas, Size size) {
    final background = Path()..addRect(Offset.zero & size);
    final hole = Path()..addRRect(RRect.fromRectAndRadius(window, const Radius.circular(16)));
    canvas.drawPath(Path.combine(PathOperation.difference, background, hole), Paint()..color = Colors.black54);
    canvas.drawRRect(
      RRect.fromRectAndRadius(window, const Radius.circular(16)),
      Paint()
        ..color = AppColors.brand
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(covariant _ScanOverlay oldDelegate) => oldDelegate.window != window;
}

/// Opens the scanner and returns one code (or null).
Future<String?> scanOnce(BuildContext context, {String? title, String? hint}) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute(fullscreenDialog: true, builder: (_) => ScannerScreen(title: title, hint: hint)),
  );
}

/// Opens the scanner in continuous mode.
Future<void> scanContinuous(BuildContext context, {required FutureOr<bool> Function(String) onScan, String? title, String? hint}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(fullscreenDialog: true, builder: (_) => ScannerScreen(title: title, hint: hint, onScan: onScan)),
  );
}
