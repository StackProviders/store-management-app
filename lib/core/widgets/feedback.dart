import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../network/api_exception.dart';

void showSuccess(BuildContext context, String message) {
  HapticFeedback.lightImpact();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(Icons.check_circle_rounded, color: context.status.success),
        const SizedBox(width: 10),
        Expanded(child: Text(message)),
      ]),
    ));
}

void showError(BuildContext context, Object error, {VoidCallback? onRetry}) {
  HapticFeedback.mediumImpact();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      // On-container colors: the default snackbar text is light and was
      // unreadable on the pale error container.
      content: Row(children: [
        Icon(Icons.error_outline_rounded, color: context.colors.onErrorContainer),
        const SizedBox(width: 10),
        Expanded(child: Text(errorMessage(error), style: TextStyle(color: context.colors.onErrorContainer))),
      ]),
      backgroundColor: context.colors.errorContainer,
      action: onRetry == null
          ? null
          : SnackBarAction(label: context.l10n.retry, textColor: context.colors.onErrorContainer, onPressed: onRetry),
    ));
}

void showInfo(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Bottom-sheet confirmation that states the consequence. Returns true on confirm.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  String? message,
  String? confirmLabel,
  bool destructive = false,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            if (message != null) ...[
              const SizedBox(height: Insets.sm),
              Text(message, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
            ],
            const SizedBox(height: Insets.xl),
            FilledButton(
              style: destructive ? FilledButton.styleFrom(backgroundColor: context.colors.error, foregroundColor: context.colors.onError) : null,
              onPressed: () => Navigator.pop(context, true),
              child: Text(confirmLabel ?? context.l10n.confirm),
            ),
            const SizedBox(height: Insets.sm),
            OutlinedButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.cancel)),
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
    builder: (_) => const PopScope(canPop: false, child: Center(child: CircularProgressIndicator())),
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

/// Simple single-choice bottom sheet.
Future<T?> pickOption<T>(
  BuildContext context, {
  required String title,
  required List<T> options,
  required String Function(T) label,
  T? selected,
  IconData Function(T)? icon,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.sm),
              child: Align(alignment: Alignment.centerLeft, child: Text(title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final option in options)
                    ListTile(
                      leading: icon == null ? null : Icon(icon(option)),
                      title: Text(label(option)),
                      trailing: option == selected ? Icon(Icons.check_rounded, color: context.colors.primary) : null,
                      onTap: () => Navigator.pop(context, option),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
