import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Keeps a page at a readable width on desktop: centered, no wider than
/// [maxWidth], on the page canvas (docs/UI_UX.md §3). Narrower than that, as
/// on every phone, it changes nothing.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, required this.child, this.maxWidth = Layout.readable});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth <= maxWidth) return child;
      return ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(width: maxWidth, child: child),
        ),
      );
    });
  }
}
