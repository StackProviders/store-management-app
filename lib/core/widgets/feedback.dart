import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../network/api_exception.dart';
import 'app_modal.dart';
import 'premium.dart';

/// One toast style for the whole app: dark floating bar, colored icon badge.
SnackBar _toast(BuildContext context, {required IconData icon, required Color color, required String message, SnackBarAction? action}) {
  return SnackBar(
    action: action,
    content: Row(children: [
      Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.22), shape: BoxShape.circle),
        child: Icon(icon, size: 17, color: color),
      ),
      const SizedBox(width: 12),
      Expanded(child: Text(message, maxLines: 4, overflow: TextOverflow.ellipsis)),
    ]),
  );
}

/// Puts [text] (a serial, an IMEI) on the clipboard and says so.
Future<void> copyText(BuildContext context, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showSuccess(context, context.l10n.copiedValue(text));
}

/// Press and hold [child] to copy [text]. A null [text] leaves [child] as is,
/// so a row that only sometimes has a serial can always be wrapped.
class CopyOnHold extends StatelessWidget {
  const CopyOnHold({super.key, required this.text, required this.child});
  final String? text;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final value = text;
    if (value == null || value.isEmpty) return child;
    // The hint makes TalkBack read "double tap and hold to copy".
    return Semantics(
      onLongPressHint: context.l10n.copy,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onLongPress: () => copyText(context, value), child: child),
    );
  }
}

void showSuccess(BuildContext context, String message) {
  HapticFeedback.lightImpact();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(_toast(context, icon: AppIcons.check, color: AppColors.mint, message: message));
}

void showError(BuildContext context, Object error, {VoidCallback? onRetry}) {
  HapticFeedback.mediumImpact();
  // The store's plan refused it (402, API_CONTRACT 17.2): offer the plans.
  // The screen checks who may change the plan; the link is harmless.
  final planRefusal = error is ApiException && (error.code == 'PLAN_REQUIRED' || error.code == 'PLAN_LIMIT');
  final router = planRefusal ? GoRouter.maybeOf(context) : null;
  // In a sheet or dialog a snackbar sits behind it, unseen: say it on top.
  if (ModalRoute.of(context) is PopupRoute) {
    unawaited(showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        icon: Icon(planRefusal ? AppIcons.lockFilled : AppIcons.warning, color: planRefusal ? AppColors.warningDark : AppColors.dangerDark),
        content: Text(errorMessage(error)),
        actions: [
          if (router != null)
            TextButton(
              onPressed: () {
                Navigator.pop(dialog);
                router.push('/billing');
              },
              child: Text(context.l10n.seePlans),
            )
          else if (onRetry != null)
            TextButton(
              onPressed: () {
                Navigator.pop(dialog);
                onRetry();
              },
              child: Text(context.l10n.retry),
            ),
          TextButton(onPressed: () => Navigator.pop(dialog), child: Text(MaterialLocalizations.of(dialog).okButtonLabel)),
        ],
      ),
    ));
    return;
  }
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(_toast(
      context,
      icon: planRefusal ? AppIcons.lockFilled : AppIcons.warning,
      color: planRefusal ? AppColors.warningDark : AppColors.dangerDark,
      message: errorMessage(error),
      action: router != null
          ? SnackBarAction(label: context.l10n.seePlans, onPressed: () => router.push('/billing'))
          : onRetry == null
              ? null
              : SnackBarAction(label: context.l10n.retry, onPressed: onRetry),
    ));
}

void showInfo(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(_toast(context, icon: AppIcons.info, color: AppColors.infoDark, message: message));
}

/// Bottom-sheet confirmation that states the consequence. Returns true on confirm.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  String? message,
  String? confirmLabel,
  bool destructive = false,
}) async {
  final result = await showAppModal<bool>(
    context: context,
    builder: (context) => SafeArea(
      // A long consequence (or large text) scrolls inside the sheet rather
      // than overflowing it.
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconTile(
                destructive ? AppIcons.warning : AppIcons.info,
                color: destructive ? context.colors.error : context.colors.primary,
                size: 52,
              ),
            ),
            const SizedBox(height: Insets.lg),
            Text(title, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            if (message != null) ...[
              const SizedBox(height: Insets.sm),
              Text(message, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
            ],
            const SizedBox(height: Insets.xl),
            FilledButton(
              style: destructive ? FilledButton.styleFrom(backgroundColor: context.colors.error, foregroundColor: context.colors.onError) : null,
              onPressed: () {
                HapticFeedback.mediumImpact();
                Navigator.pop(context, true);
              },
              child: Text(confirmLabel ?? context.l10n.confirm),
            ),
            const SizedBox(height: Insets.sm),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l10n.cancel),
            ),
          ],
        ),
      ),
    ),
  );
  return result ?? false;
}

/// Runs [action] showing a blocking progress dialog; reports errors via snackbar.
///
/// A `422` with `details.fieldErrors` also goes to [onFieldErrors] (first
/// message per field) so forms can show it under the matching field.
Future<T?> runWithProgress<T>(
  BuildContext context,
  Future<T> Function() action, {
  String? success,
  void Function(Map<String, String> fieldErrors)? onFieldErrors,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  unawaited(showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    builder: (dialogContext) => PopScope(
      canPop: false,
      child: Center(
        child: Container(
          width: 84,
          height: 84,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: dialogContext.palette.card,
            borderRadius: BorderRadius.circular(Radii.xl),
            boxShadow: dialogContext.palette.shadow,
          ),
          child: const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3)),
        ),
      ),
    ),
  ));
  try {
    final result = await action();
    navigator.pop();
    if (success != null && context.mounted) showSuccess(context, success);
    return result;
  } catch (error) {
    navigator.pop();
    final apiError = ApiException.from(error);
    if (onFieldErrors != null && apiError.fieldErrors.isNotEmpty) {
      onFieldErrors({
        for (final entry in apiError.fieldErrors.entries)
          if (entry.value.isNotEmpty) entry.key: entry.value.first,
      });
    }
    if (context.mounted) showError(context, error);
    return null;
  }
}

/// Like [runWithProgress] for actions without a result: returns true on success.
Future<bool> runTask(BuildContext context, Future<void> Function() action, {String? success}) async {
  var ok = false;
  await runWithProgress<void>(context, () async {
    await action();
    ok = true;
  }, success: success);
  return ok;
}

/// Simple single-choice bottom sheet; with [at], where the mouse was
/// right-clicked, a menu there instead.
Future<T?> pickOption<T>(
  BuildContext context, {
  required String title,
  required List<T> options,
  required String Function(T) label,
  T? selected,
  IconData Function(T)? icon,
  /// Rows that remove something: tinted danger so they read apart from the
  /// harmless ones above them.
  bool Function(T)? destructive,
  Offset? at,
}) {
  if (at != null) {
    // The pages' own overlay, where the menu opens: beside the sidebar and
    // under the window bar, not the whole window.
    final page = Navigator.of(context, rootNavigator: true).overlay!.context.findRenderObject()! as RenderBox;
    final spot = page.globalToLocal(at);
    return showMenu<T>(
      context: context,
      useRootNavigator: true,
      position: RelativeRect.fromLTRB(spot.dx, spot.dy, page.size.width - spot.dx, page.size.height - spot.dy),
      constraints: const BoxConstraints(minWidth: 220, maxWidth: 340),
      items: [
        for (final option in options)
          PopupMenuItem(
            value: option,
            height: 42,
            child: Builder(builder: (rowContext) {
              final danger = destructive?.call(option) ?? false;
              return Row(children: [
                if (icon != null) ...[
                  Icon(icon(option), size: 18, color: danger ? rowContext.status.danger : rowContext.palette.muted),
                  const SizedBox(width: Insets.md),
                ],
                Flexible(child: Text(label(option), style: danger ? TextStyle(color: rowContext.status.danger) : null)),
              ]);
            }),
          ),
      ],
    );
  }
  return showAppSheet<T>(
    context,
    title: title,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.md, 0, Insets.md, Insets.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in options)
            Builder(builder: (rowContext) {
              final danger = destructive?.call(option) ?? false;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Material(
                  color: option == selected ? rowContext.colors.primaryContainer.withValues(alpha: 0.6) : Colors.transparent,
                  borderRadius: BorderRadius.circular(Radii.md),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: icon == null ? null : IconTile(icon(option), size: 38, color: danger ? rowContext.status.danger : null),
                    title: Text(
                      label(option),
                      style: rowContext.text.titleSmall?.copyWith(
                        fontWeight: option == selected ? FontWeight.w800 : FontWeight.w600,
                        color: danger ? rowContext.status.danger : null,
                      ),
                    ),
                    trailing: option == selected ? Icon(AppIcons.checkCircleFilled, color: rowContext.colors.primary) : null,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.pop(rowContext, option);
                    },
                  ),
                ),
              );
            }),
        ],
      ),
    ),
  );
}
