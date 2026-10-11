import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';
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
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            Icon(Icons.lock_rounded, size: 48, color: context.colors.primary),
            const SizedBox(height: Insets.lg),
            Text(l10n.appLocked, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            if (user != null) Text(user.email, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
            const SizedBox(height: Insets.xl),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < length; i++)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _pin.length ? context.colors.primary : context.colors.outlineVariant,
                    ),
                  ),
              ],
            ),
            SizedBox(height: 28, child: _error == null ? null : Center(child: Text(_error!, style: TextStyle(color: context.colors.error)))),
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
                  icon: lock.biometricAvailable ? Icons.fingerprint_rounded : null,
                  onTap: lock.biometricAvailable ? _tryDevice : null,
                ),
                _Key(label: '0', onTap: () => _digit('0')),
                _Key(
                  icon: Icons.backspace_outlined,
                  onTap: () => setState(() => _pin = _pin.isEmpty ? '' : _pin.substring(0, _pin.length - 1)),
                ),
              ],
            ),
            const SizedBox(height: Insets.lg),
            TextButton(
              onPressed: () async {
                final ok = await confirmAction(
                  context,
                  title: l10n.signOutQuestion,
                  message: _attempts >= 3 ? l10n.tooManyPinAttempts : l10n.signInAgainNote,
                  confirmLabel: l10n.signOut,
                  destructive: true,
                );
                if (!ok) return;
                await ref.read(appLockProvider.notifier).reset();
                await ref.read(sessionProvider.notifier).signOut();
              },
              child: Text(l10n.forgotPinSignOut),
            ),
            const SizedBox(height: Insets.md),
          ],
        ),
      ),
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
      padding: const EdgeInsets.all(8),
      child: SizedBox(
        width: 76,
        height: 64,
        child: (label == null && icon == null)
            ? null
            : TextButton(
                onPressed: onTap,
                style: TextButton.styleFrom(shape: const CircleBorder()),
                child: label != null
                    ? Text(label!, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w500))
                    : Icon(icon, size: 28),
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
  return showModalBottomSheet<String>(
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
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: sheetContext.l10n.fourDigitPin, counterText: ''),
              validator: (v) => (v ?? '').length == 4 ? null : sheetContext.l10n.enterFourDigits,
            ),
            const SizedBox(height: Insets.md),
            TextFormField(
              controller: second,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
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
