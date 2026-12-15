import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// A settings page opened to show one setting on it (NEXT_TASKS ২৮): scrolls
/// to where the page says [title] and marks it for a moment.
///
/// It reads the page as it is built, so a page needs nothing for its settings
/// to be found by their names: not the rows of a long list, which are not
/// built until scrolled near, nor what only shows once it has loaded. A
/// setting that isn't there (its switch is off, the role may not see it)
/// leaves the page at its top.
class SettingFinder extends StatefulWidget {
  const SettingFinder({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  State<SettingFinder> createState() => _SettingFinderState();
}

class _SettingFinderState extends State<SettingFinder> {
  /// Long enough for a page to load over a slow connection.
  static const _giveUpAfter = 160;
  Timer? _timer;
  var _ticks = 0;
  Rect? _mark;

  /// Where it is written the way headings are: "THEME".
  late final _wanted = {widget.title, widget.title.toUpperCase()};

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => _look());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _look() {
    if (!mounted || ++_ticks > _giveUpAfter) return _timer?.cancel();
    // A page may have two: the memo settings scroll under the memo itself.
    final pages = <ScrollPosition>[];
    Element? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is StatefulElement && element.state is ScrollableState) {
        final position = (element.state as ScrollableState).position;
        if (position.axis == Axis.vertical && position.hasContentDimensions) pages.add(position);
      }
      // The page's own heading says the same at times; only what scrolls counts.
      if (pages.isNotEmpty && element.widget is Text && _wanted.contains((element.widget as Text).data)) found = element;
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    if (found case final element?) {
      _timer?.cancel();
      unawaited(_show(element));
      return;
    }
    for (final page in pages) {
      if (_ticks == _giveUpAfter) {
        page.jumpTo(0);
      } else if (page.pixels < page.maxScrollExtent) {
        page.jumpTo((page.pixels + page.viewportDimension * 0.8).clamp(0, page.maxScrollExtent));
      }
    }
  }

  Future<void> _show(Element label) async {
    // The whole row, where the name is part of one.
    var row = label;
    label.visitAncestorElements((element) {
      if (element.widget is ListTile) row = element;
      return element.widget is! ListTile && element.widget is! Scrollable;
    });
    await Scrollable.ensureVisible(row, alignment: 0.3, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    final box = row.mounted ? row.renderObject : null;
    final own = mounted ? context.findRenderObject() : null;
    if (box is! RenderBox || own is! RenderBox || !box.attached) return;
    setState(() => _mark = box.localToGlobal(Offset.zero, ancestor: own) & box.size);
    _timer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _mark = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final mark = _mark;
    return Stack(children: [
      widget.child,
      if (mark != null)
        Positioned.fromRect(
          rect: mark.inflate(2),
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.primary.withValues(alpha: 0.10),
                border: Border.all(color: context.colors.primary, width: 2),
                borderRadius: BorderRadius.circular(Radii.md),
              ),
            ),
          ),
        ),
    ]);
  }
}
