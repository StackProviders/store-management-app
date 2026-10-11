import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Receives codes from USB / Bluetooth barcode scanners that act as keyboards
/// ("keyboard wedge"): a fast burst of characters ending in Enter.
///
/// No text field needs focus, so the on-screen keyboard stays hidden. While
/// the user is typing in a text field, keys go to that field instead. Only the
/// top-most route listens, so a sheet or picker above the screen doesn't
/// trigger the screen underneath. See docs/ARCHITECTURE.md §14.
class HardwareScanListener extends StatefulWidget {
  const HardwareScanListener({super.key, required this.onScan, required this.child, this.enabled = true});

  final ValueChanged<String> onScan;
  final Widget child;
  final bool enabled;

  @override
  State<HardwareScanListener> createState() => _HardwareScanListenerState();
}

class _HardwareScanListenerState extends State<HardwareScanListener> {
  final _detector = ScanBurstDetector();

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  /// False while this screen sits in a hidden tab (tickers are muted there).
  bool _visible = true;

  bool _onKey(KeyEvent event) {
    if (!widget.enabled || !mounted || !_visible || event is! KeyDownEvent) return false;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    final focused = FocusManager.instance.primaryFocus?.context?.widget;
    if (focused is EditableText) return false;

    final isEnter = event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.numpadEnter;
    final code = _detector.add(event.character, isEnter: isEnter, at: event.timeStamp);
    if (code == null) return false;
    widget.onScan(code);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    _visible = TickerMode.valuesOf(context).enabled;
    return widget.child;
  }
}

/// Turns key presses into scanned codes. Scanners type much faster than
/// people, so a gap longer than [maxGap] starts a new code. Pure for tests.
class ScanBurstDetector {
  ScanBurstDetector({this.maxGap = const Duration(milliseconds: 80), this.minLength = 3});

  final Duration maxGap;
  final int minLength;
  final _buffer = StringBuffer();
  Duration? _last;

  /// Feed one key; returns a complete code when Enter ends a burst.
  String? add(String? character, {required bool isEnter, required Duration at}) {
    if (_last != null && at - _last! > maxGap) _buffer.clear();
    _last = at;
    if (isEnter) {
      final code = _buffer.toString().trim();
      _buffer.clear();
      return code.length >= minLength ? code : null;
    }
    if (character != null && character.length == 1 && character.codeUnitAt(0) >= 32) {
      _buffer.write(character);
    }
    return null;
  }
}
