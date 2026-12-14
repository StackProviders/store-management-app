import 'dart:convert';

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'feedback.dart';

/// "Discard changes?" when leaving a form with unsaved edits (docs/UI_UX.md §5.5).
///
/// A form calls [rememberPristine] once its initial values are in place
/// (after loading an existing record), wraps its Scaffold in [guardPop], and
/// calls [markSaved] right before popping after a successful save. Changes are
/// detected by comparing [formFingerprint] — usually the request body the form
/// would send — so every field counts without wiring listeners.
mixin UnsavedChangesGuard<T extends StatefulWidget> on State<T> {
  String? _pristine;
  bool _saved = false;
  bool _allowPop = false;

  /// What the form would save right now (any JSON-encodable value).
  Object? formFingerprint();

  /// Records the current values as "unchanged". A screen that stays open
  /// after saving calls it again, and from then on tracks new changes.
  void rememberPristine() {
    _pristine = _encode();
    _saved = false;
  }

  /// The next pop leaves without asking.
  void markSaved() => _saved = true;

  bool get hasUnsavedChanges => !_saved && _pristine != null && _encode() != _pristine;

  String _encode() {
    try {
      return jsonEncode(formFingerprint());
    } catch (_) {
      return '';
    }
  }

  Widget guardPop({required Widget child}) {
    return PopScope<Object?>(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (hasUnsavedChanges) {
          final discard = await confirmAction(
            context,
            title: context.l10n.discardChangesTitle,
            message: context.l10n.discardChangesMessage,
            confirmLabel: context.l10n.discard,
            destructive: true,
          );
          if (!discard || !mounted) return;
        }
        setState(() => _allowPop = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.of(context).pop(result);
        });
      },
      child: child,
    );
  }
}
