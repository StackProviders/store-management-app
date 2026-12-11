import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import 'phone_prompts.dart';

// Password sign-in (round ত): the password page after a number or email that
// has one, "forgot password", and setting one after a code sign-in or from
// the account page.

/// At least 8 characters, as the server and the website ask.
String? _newPasswordError(String? value) => (value ?? '').length < 8 ? currentL10n.passwordMin8 : null;

/// [authErrorText], with the new-password rule the server may send back.
String _passwordErrorText(Object error) =>
    ApiException.from(error).fieldError('newPassword') != null ? currentL10n.passwordMin8 : authErrorText(error);

/// A password with a show/hide eye.
class PasswordField extends StatefulWidget {
  const PasswordField({super.key, required this.controller, required this.label, this.validator, this.autofocus = false, this.onSubmitted});

  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final bool autofocus;
  final VoidCallback? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return LabeledField(
      label: widget.label,
      child: TextFormField(
        controller: widget.controller,
        validator: widget.validator,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        obscureText: _hidden,
        autofocus: widget.autofocus,
        enableSuggestions: false,
        autocorrect: false,
        autofillHints: const [AutofillHints.password],
        inputFormatters: [LengthLimitingTextInputFormatter(128)],
        textInputAction: widget.onSubmitted == null ? TextInputAction.next : TextInputAction.done,
        onFieldSubmitted: widget.onSubmitted == null ? null : (_) => widget.onSubmitted!(),
        decoration: InputDecoration(
          prefixIcon: const Icon(AppIcons.password),
          suffixIcon: IconButton(
            tooltip: _hidden ? l10n.showPassword : l10n.hidePassword,
            icon: Icon(_hidden ? AppIcons.visible : AppIcons.hidden),
            onPressed: () => setState(() => _hidden = !_hidden),
          ),
        ),
      ),
    );
  }
}

/// The shared look of these pages: an icon, a title, a line under it, then the form.
class _PasswordPage extends StatelessWidget {
  const _PasswordPage({required this.icon, required this.title, required this.body, required this.form, required this.children, this.appBar = true});

  final IconData icon;
  final String title;
  final Widget body;
  final GlobalKey<FormState> form;
  final List<Widget> children;
  final bool appBar;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: appBar ? AppBar() : null,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(Insets.xl),
                child: AutofillGroup(
                  child: Form(
                    key: form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(alignment: Alignment.centerLeft, child: FadeSlideIn(child: IconTile(icon, size: 64, radius: 22))),
                        const SizedBox(height: Insets.xl),
                        Text(title, style: context.text.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: Insets.sm),
                        DefaultTextStyle.merge(style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant), child: body),
                        const SizedBox(height: Insets.xl),
                        ...children,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// "My Store কোড পাঠানো হয়েছে 01712345678-এ" style line: the text, then who in bold.
Widget _toWho(BuildContext context, {String? phone, String? email}) => Text.rich(TextSpan(children: [
      TextSpan(text: phone != null ? context.l10n.codeSentToNumber : context.l10n.codeSentTo),
      TextSpan(text: phone ?? email, style: const TextStyle(fontWeight: FontWeight.w700)),
    ]));

/// After a number or email that has a password (round ত৫).
class PasswordSignInScreen extends ConsumerStatefulWidget {
  const PasswordSignInScreen({super.key, this.phone, this.email});

  final String? phone;
  final String? email;

  @override
  ConsumerState<PasswordSignInScreen> createState() => _PasswordSignInScreenState();
}

class _PasswordSignInScreenState extends ConsumerState<PasswordSignInScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  String get _query => widget.phone != null ? 'phone=${widget.phone}' : 'email=${Uri.encodeComponent(widget.email ?? '')}';

  Future<void> _run(Future<void> Function() task) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await task();
    } catch (error) {
      if (!mounted) return;
      unawaited(HapticFeedback.heavyImpact());
      setState(() => _error = _passwordErrorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn() async {
    if (!_form.currentState!.validate()) return;
    // The router moves on to Home, the store picker or the name.
    await _run(() => ref.read(sessionProvider.notifier).signInWithPassword(phone: widget.phone, email: widget.email, password: _password.text));
  }

  Future<void> _useCode() => _run(() async {
        final session = ref.read(sessionProvider.notifier);
        if (widget.phone != null) {
          await session.sendPhoneCode(widget.phone!);
        } else {
          await session.sendOtp(widget.email!);
        }
        if (mounted) context.pushReplacement('/otp?$_query');
      });

  Future<void> _forgot() => _run(() async {
        await ref.read(sessionProvider.notifier).sendPasswordReset(phone: widget.phone, email: widget.email);
        if (mounted) unawaited(context.push('/password-reset?$_query'));
      });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _PasswordPage(
      icon: AppIcons.lockKey,
      title: l10n.enterPasswordTitle,
      body: Text(widget.phone ?? widget.email ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
      form: _form,
      children: [
        PasswordField(
          key: const ValueKey('password-field'),
          controller: _password,
          label: l10n.passwordLabel,
          autofocus: true,
          validator: (value) => (value ?? '').isEmpty ? l10n.enterPasswordTitle : null,
          onSubmitted: _signIn,
        ),
        if (_error != null) ...[
          const SizedBox(height: Insets.md),
          Text(_error!, style: TextStyle(color: context.colors.error)),
        ],
        const SizedBox(height: Insets.lg),
        GradientButton(onPressed: _busy ? null : _signIn, loading: _busy, icon: AppIcons.arrowForward, label: l10n.signInButton),
        const SizedBox(height: Insets.md),
        TextButton(onPressed: _busy ? null : _useCode, child: Text(l10n.useCodeInstead)),
        TextButton(onPressed: _busy ? null : _forgot, child: Text(l10n.forgotPassword)),
      ],
    );
  }
}

/// "Forgot password": the code just sent, and a new password (round ত৮).
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, this.phone, this.email});

  final String? phone;
  final String? email;

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(sessionProvider.notifier)
          .resetPassword(phone: widget.phone, email: widget.email, code: _code.text, newPassword: _password.text);
    } catch (error) {
      if (mounted) showInfo(context, _passwordErrorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      await ref.read(sessionProvider.notifier).sendPasswordReset(phone: widget.phone, email: widget.email);
      if (mounted) showSuccess(context, context.l10n.newCodeSent);
    } catch (error) {
      if (mounted) showInfo(context, authErrorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _PasswordPage(
      icon: widget.phone != null ? AppIcons.sms : AppIcons.mailRead,
      title: l10n.resetPasswordTitle,
      body: _toWho(context, phone: widget.phone, email: widget.email),
      form: _form,
      children: [
        AppTextField(
          key: const ValueKey('reset-code'),
          controller: _code,
          label: l10n.resetCodeLabel,
          prefixIcon: AppIcons.lockKey,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          validator: (value) => (value ?? '').trim().length == 6 ? null : l10n.enterSixDigitCode,
        ),
        const SizedBox(height: Insets.md),
        PasswordField(
          key: const ValueKey('reset-password'),
          controller: _password,
          label: l10n.newPasswordLabel,
          validator: _newPasswordError,
          onSubmitted: _save,
        ),
        const SizedBox(height: Insets.lg),
        GradientButton(onPressed: _busy ? null : _save, loading: _busy, icon: AppIcons.lockKey, label: l10n.resetAndSignIn),
        const SizedBox(height: Insets.md),
        TextButton(onPressed: _busy ? null : _resend, child: Text(l10n.resendCode)),
      ],
    );
  }
}

/// Set a password: offered after each code sign-in until there is one
/// ("পরে করব" skips it, round ত৬), and opened from the account page, where
/// an account that has one changes it with the current one.
class SetPasswordScreen extends ConsumerStatefulWidget {
  const SetPasswordScreen({super.key, this.fromAccount = false});

  final bool fromAccount;

  @override
  ConsumerState<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends ConsumerState<SetPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  late final bool _changing = ref.read(sessionProvider).user?.hasPassword ?? false;

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(sessionProvider.notifier).savePassword(_password.text, current: _changing ? _current.text : null);
      if (!mounted) return;
      showSuccess(context, _changing ? context.l10n.passwordChanged : context.l10n.passwordSaved);
      // From the account page it goes back; after sign-in the router moves on.
      if (widget.fromAccount) context.pop();
    } catch (error) {
      if (mounted) showInfo(context, _passwordErrorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _PasswordPage(
      appBar: widget.fromAccount,
      icon: AppIcons.password,
      title: _changing ? l10n.changePasswordTitle : l10n.setPasswordTitle,
      body: Text(_changing ? l10n.changePasswordBody : l10n.setPasswordBody),
      form: _form,
      children: [
        if (_changing) ...[
          PasswordField(
            key: const ValueKey('current-password'),
            controller: _current,
            label: l10n.currentPasswordLabel,
            autofocus: true,
            validator: (value) => (value ?? '').isEmpty ? l10n.enterCurrentPassword : null,
          ),
          const SizedBox(height: Insets.md),
        ],
        PasswordField(
          key: const ValueKey('new-password'),
          controller: _password,
          label: l10n.newPasswordLabel,
          autofocus: !_changing,
          validator: _newPasswordError,
          onSubmitted: _save,
        ),
        const SizedBox(height: Insets.lg),
        GradientButton(onPressed: _busy ? null : _save, loading: _busy, icon: AppIcons.lockKey, label: l10n.save),
        if (!widget.fromAccount) ...[
          const SizedBox(height: Insets.md),
          TextButton(onPressed: _busy ? null : ref.read(sessionProvider.notifier).skipPasswordPrompt, child: Text(l10n.setPasswordLater)),
        ],
      ],
    );
  }
}
