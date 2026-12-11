import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/shop_types.dart' show normalizeBdMobile;
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';

// Login by mobile number (plan step 3, API_CONTRACT 2): the number field, the
// name asked once, and the number asked once of an account without one.

/// What went wrong while signing in or adding a number, in the app's words.
/// The server's own text is English; these are the ones a shopkeeper meets.
String authErrorText(Object error) {
  final api = ApiException.from(error);
  final l10n = currentL10n;
  return switch (api.code) {
    'INVALID_OTP' => l10n.errWrongCode,
    'OTP_EXPIRED' || 'OTP_NOT_FOUND' => l10n.errCodeExpired,
    'TOO_MANY_ATTEMPTS' => l10n.errTooManyTries,
    'SMS_FAILED' => l10n.errSmsFailed,
    'PHONE_IN_USE' => l10n.errPhoneInUse,
    'ALREADY_MEMBER' => l10n.errAlreadyMember,
    'RATE_LIMITED' => l10n.errTryLater,
    'INVALID_PASSWORD' => l10n.errWrongPassword,
    'PASSWORD_LOCKED' => l10n.errPasswordLocked,
    _ when api.fieldError('phone') != null => l10n.invalidMobileNumber,
    _ => api.message,
  };
}

/// A Bangladeshi mobile number, typed in English or Bangla digits.
class PhoneNumberField extends StatelessWidget {
  const PhoneNumberField({super.key, required this.controller, this.autofocus = false});

  final TextEditingController controller;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppTextField(
      key: const ValueKey('phone-field'),
      controller: controller,
      label: l10n.mobileNumber,
      hint: '01XXXXXXXXX',
      prefixIcon: AppIcons.phone,
      autofocus: autofocus,
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.done,
      inputFormatters: [LengthLimitingTextInputFormatter(20)],
      validator: (value) {
        if ((value ?? '').trim().isEmpty) return l10n.enterMobileNumber;
        return normalizeBdMobile(value!) == null ? l10n.invalidMobileNumber : null;
      },
    );
  }
}

/// Asked once, right after the first login by number: the account's name is
/// still the number until then.
class YourNameScreen extends ConsumerStatefulWidget {
  const YourNameScreen({super.key});

  @override
  ConsumerState<YourNameScreen> createState() => _YourNameScreenState();
}

class _YourNameScreenState extends ConsumerState<YourNameScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(sessionProvider.notifier).saveName(_name.text);
      // The router moves on (number, store picker or Home).
    } catch (error) {
      if (mounted) showInfo(context, authErrorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Insets.xl),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(alignment: Alignment.centerLeft, child: FadeSlideIn(child: IconTile(AppIcons.badge, size: 64, radius: 22))),
                    const SizedBox(height: Insets.xl),
                    Text(l10n.yourNameTitle, style: context.text.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: Insets.sm),
                    Text(l10n.yourNameHelp, style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant)),
                    const SizedBox(height: Insets.xl),
                    AppTextField(
                      key: const ValueKey('name-field'),
                      controller: _name,
                      label: l10n.yourName,
                      prefixIcon: AppIcons.badge,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [LengthLimitingTextInputFormatter(100)],
                      validator: (value) => requiredText(value, l10n.enterYourName),
                    ),
                    const SizedBox(height: Insets.lg),
                    GradientButton(
                      onPressed: _saving ? null : _save,
                      loading: _saving,
                      icon: AppIcons.arrowForward,
                      label: l10n.save,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Add or change the login number. Shown once by itself to an account
/// without a number ("পরে" skips it), and from the account page any time.
class AddPhoneScreen extends ConsumerStatefulWidget {
  const AddPhoneScreen({super.key});

  @override
  ConsumerState<AddPhoneScreen> createState() => _AddPhoneScreenState();
}

class _AddPhoneScreenState extends ConsumerState<AddPhoneScreen> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  bool _sending = false;

  /// Opened by itself after sign-in, rather than from the account page.
  late final bool _prompted = ref.read(sessionProvider).askPhone;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    final phone = normalizeBdMobile(_phone.text)!;
    setState(() => _sending = true);
    try {
      await ref.read(sessionProvider.notifier).sendAddPhoneCode(phone);
      if (!mounted) return;
      final saved = await context.push<bool>('/add-phone/code?phone=$phone');
      if (saved != true || !mounted) return;
      showSuccess(context, context.l10n.mobileNumberSaved);
      if (_prompted) {
        context.go('/home');
      } else {
        context.pop(true);
      }
    } catch (error) {
      if (mounted) showInfo(context, authErrorText(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _later() async {
    await ref.read(sessionProvider.notifier).skipPhonePrompt();
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final current = ref.watch(sessionProvider).user?.localPhone;
    return Scaffold(
      appBar: _prompted ? null : AppBar(),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Insets.xl),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(alignment: Alignment.centerLeft, child: FadeSlideIn(child: IconTile(AppIcons.phone, size: 64, radius: 22))),
                    const SizedBox(height: Insets.xl),
                    Text(
                      current == null ? l10n.addMobileTitle : l10n.changeMobileTitle,
                      style: context.text.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: Insets.sm),
                    Text(l10n.addMobileHelp, style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant)),
                    const SizedBox(height: Insets.xl),
                    PhoneNumberField(controller: _phone, autofocus: true),
                    const SizedBox(height: Insets.lg),
                    GradientButton(
                      onPressed: _sending ? null : _send,
                      loading: _sending,
                      icon: AppIcons.sms,
                      label: l10n.sendSmsCode,
                    ),
                    if (_prompted) ...[
                      const SizedBox(height: Insets.sm),
                      TextButton(
                        key: const ValueKey('phone-later'),
                        onPressed: _sending ? null : _later,
                        child: Text(l10n.later),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
