import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// A sheet from the bottom on a phone, a dialog in the middle of the window
/// on a computer: a sheet stuck to the bottom edge is a thumb's shape.
Future<T?> showAppModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = false,
  bool useRootNavigator = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  BoxConstraints? constraints,
}) {
  if (!context.isExpanded) {
    return showModalBottomSheet<T>(
      context: context,
      builder: builder,
      isScrollControlled: isScrollControlled,
      useSafeArea: useSafeArea,
      useRootNavigator: useRootNavigator,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      showDragHandle: showDragHandle,
      constraints: constraints,
    );
  }
  return showDialog<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: isDismissible,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(Insets.xl),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 560, maxHeight: MediaQuery.sizeOf(context).height * 0.86),
        child: Padding(padding: const EdgeInsets.only(top: Insets.xl), child: builder(context)),
      ),
    ),
  );
}
