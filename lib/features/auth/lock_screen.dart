import 'dart:async';

import 'package:store_management_app/core/widgets/app_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/digit_input.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';
import '../sales/unsent_screens.dart' show guardSignOut;
import 'app_lock.dart';

/// Shown when the app lock is on and the app was away longer than the timeout.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  String _pin = '';
  String? _error;
  int _attempts = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryDevice());
  }

  Future<void> _tryDevice() async {
    if (!ref.read(appLockProvider).biometricAvailable) return;
    await ref.read(appLockProvider.notifier).unlockWithDevice();
  }

  Future<void> _digit(String digit) async {
    if (_pin.length >= 6) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _pin += digit;
      _error = null;
    });
    if (_pin.length == ref.read(_pinLengthProvider)) {
      final ok = await ref.read(appLockProvider.notifier).unlockWithPin(_pin);
      if (!ok && mounted) {
        unawaited(HapticFeedback.heavyImpact());
        setState(() {
          _attempts++;
          _pin = '';
          _error = context.l10n.wrongPin;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);
    final user = ref.watch(sessionProvider).user;
    final length = ref.watch(_pinLengthProvider);
    final l10n = context.l10n;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: heroOverlay,
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: context.palette.hero),
          child: SafeArea(child: _keypad(context, lock, user, length, l10n)),
        ),
      ),
    );
  }

  Widget _keypad(BuildContext context, AppLockState lock, AppUser? user, int length, AppLocalizations l10n) {
    return Column(
      children: [
        const Spacer(),
        if (user != null)
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: 0.4), width: 2)),
            child: AppAvatar(imageUrl: user.image, label: user.name, size: 72, glass: true),
          )
        else
          const Icon(AppIcons.lockFilled, size: 48, color: Colors.white),
        const SizedBox(height: Insets.lg),
        Text(l10n.appLocked, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: Colors.white)),
        if (user != null) Text(user.contact, style: context.text.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.75))),
        const SizedBox(height: Insets.xl),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                margin: const EdgeInsets.symmetric(horizontal: 9),
                width: i < _pin.length ? 16 : 14,
                height: i < _pin.length ? 16 : 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < _pin.length ? Colors.white : Colors.transparent,
                  border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 1.6),
                ),
              ),
          ],
        ),
        SizedBox(
          height: 32,
          child: _error == null
              ? null
              : Center(child: Text(_error!, style: context.text.labelLarge?.copyWith(color: const Color(0xFFFECACA)))),
        ),
        const Spacer(),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final d in row) _Key(label: d, onTap: () => _digit(d))]),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Key(
              icon: lock.biometricAvailable ? AppIcons.fingerprint : null,
              onTap: lock.biometricAvailable ? _tryDevice : null,
            ),
            _Key(label: '0', onTap: () => _digit('0')),
            _Key(
              icon: AppIcons.backspace,
              onTap: () => setState(() => _pin = _pin.isEmpty ? '' : _pin.substring(0, _pin.length - 1)),
            ),
          ],
        ),
        const SizedBox(height: Insets.lg),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Colors.white.withValues(alpha: 0.85)),
          onPressed: () async {
            final ok = await confirmAction(
              context,
              title: l10n.signOutQuestion,
              message: _attempts >= 3 ? l10n.tooManyPinAttempts : l10n.signInAgainNote,
              confirmLabel: l10n.signOut,
              destructive: true,
            );
            if (!ok || !context.mounted) return;
            // Memos still on the phone go first (plan step 4খ).
            if (!await guardSignOut(context, ref, offerList: false)) return;
            await ref.read(appLockProvider.notifier).reset();
            await ref.read(sessionProvider.notifier).signOut();
          },
          child: Text(l10n.forgotPinSignOut),
        ),
        const SizedBox(height: Insets.md),
      ],
    );
  }
}

/// PIN length is fixed at 4 for now (stored as a salted hash).
final _pinLengthProvider = Provider<int>((ref) => 4);

class _Key extends StatelessWidget {
  const _Key({this.label, this.icon, this.onTap});
  final String? label;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: SizedBox(
        width: 72,
        height: 72,
        child: (label == null && icon == null)
            ? null
            : Material(
                color: label != null ? Colors.white.withValues(alpha: 0.12) : Colors.transparent,
                shape: CircleBorder(side: label != null ? BorderSide(color: Colors.white.withValues(alpha: 0.12)) : BorderSide.none),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap == null
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          onTap!();
                        },
                  child: Center(
                    child: label != null
                        ? Text(label!, style: context.text.headlineMedium?.copyWith(fontWeight: FontWeight.w600, color: Colors.white))
                        : Icon(icon, size: 28, color: Colors.white),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Bottom sheet to choose a 4-digit PIN (twice). Returns the PIN or null.
Future<String?> askNewPin(BuildContext context) async {
  final first = TextEditingController();
  final second = TextEditingController();
  final form = GlobalKey<FormState>();
  return showAppModal<String>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(sheetContext).bottom + Insets.xl),
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(sheetContext.l10n.setAppPin, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: Insets.sm),
            Text(sheetContext.l10n.setAppPinHelp),
            const SizedBox(height: Insets.lg),
            TextFormField(
              controller: first,
              autofocus: true,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              inputFormatters: [DigitsInputFormatter.whole],
              decoration: InputDecoration(labelText: sheetContext.l10n.fourDigitPin, counterText: ''),
              validator: (v) => (v ?? '').length == 4 ? null : sheetContext.l10n.enterFourDigits,
            ),
            const SizedBox(height: Insets.md),
            TextFormField(
              controller: second,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              inputFormatters: [DigitsInputFormatter.whole],
              decoration: InputDecoration(labelText: sheetContext.l10n.repeatPin, counterText: ''),
              validator: (v) => v == first.text ? null : sheetContext.l10n.pinsDontMatch,
            ),
            const SizedBox(height: Insets.xl),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(sheetContext, first.text);
              },
              child: Text(sheetContext.l10n.savePin),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Asks for the app lock before cost prices show again on this device (plan
/// step 4ঙ): the counter phone hides them so nobody behind the counter can
/// switch them back on. With no app lock there is nothing to ask. True when
/// the lock was opened — fingerprint or face where the phone has it, else
/// the app's own PIN.
Future<bool> confirmShowCost(BuildContext context, WidgetRef ref) async {
  final lock = ref.read(appLockProvider);
  if (!lock.enabled) return true;
  final pin = TextEditingController();
  // Back in the box after a wrong PIN: tapping Show took the focus away.
  final focus = FocusNode();
  String? error;
  var busy = false;
  final ok = await showAppModal<bool>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheet) {
        final l10n = sheetContext.l10n;
        Future<void> check() async {
          if (busy) return;
          setSheet(() => busy = true);
          final opened = await ref.read(appLockProvider.notifier).unlockWithPin(pin.text);
          if (!sheetContext.mounted) return;
          if (opened) {
            Navigator.pop(sheetContext, true);
            return;
          }
          pin.clear();
          setSheet(() {
            busy = false;
            error = l10n.wrongPin;
          });
          focus.requestFocus();
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(sheetContext).bottom + Insets.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.showCostTitle, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: Insets.sm),
              Text(l10n.showCostHelp),
              const SizedBox(height: Insets.lg),
              TextField(
                controller: pin,
                focusNode: focus,
                autofocus: true,
                obscureText: true,
                maxLength: 6,
                keyboardType: TextInputType.number,
                inputFormatters: [DigitsInputFormatter.whole],
                decoration: InputDecoration(labelText: l10n.fourDigitPin, counterText: '', errorText: error),
                onSubmitted: (_) => check(),
              ),
              const SizedBox(height: Insets.xl),
              FilledButton(onPressed: busy ? null : check, child: Text(l10n.showCostAction)),
              if (lock.biometricAvailable) ...[
                const SizedBox(height: Insets.sm),
                TextButton.icon(
                  icon: const Icon(AppIcons.fingerprint),
                  label: Text(l10n.useFingerprint),
                  onPressed: () async {
                    final opened = await ref.read(appLockProvider.notifier).unlockWithDevice();
                    if (opened && sheetContext.mounted) Navigator.pop(sheetContext, true);
                  },
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
  // Not disposed here: the sheet's field may still be animating away. The
  // PIN sheet above leaves its controllers to the garbage collector too.
  return ok ?? false;
}
