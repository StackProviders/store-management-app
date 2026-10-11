import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../app/theme.dart';
import '../../core/config/env.dart';
import '../../core/providers.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';

/// Sign in: email one-time code (primary) or Google. Accounts are created on
/// first sign-in, same as the web.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _sending = false;
  bool _google = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notice = ref.read(sessionProvider).notice;
      if (notice != null && mounted) showInfo(context, notice);
    });
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      await ref.read(sessionProvider.notifier).sendOtp(_email.text);
      if (mounted) unawaited(context.push('/otp?email=${Uri.encodeComponent(_email.text.trim().toLowerCase())}'));
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _google = true);
    try {
      final google = GoogleSignIn.instance;
      await google.initialize(serverClientId: Env.googleServerClientId);
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) throw Exception('Google did not return an ID token');
      await ref.read(sessionProvider.notifier).signInWithGoogleIdToken(idToken);
    } on GoogleSignInException catch (error) {
      if (error.code != GoogleSignInExceptionCode.canceled && mounted) showError(context, error.description ?? context.l10n.errorGeneric);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _google = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Insets.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: context.colors.primary, borderRadius: BorderRadius.circular(16)),
                        child: Icon(Icons.storefront_rounded, color: context.colors.onPrimary, size: 32),
                      ),
                    ),
                    const SizedBox(height: Insets.xl),
                    Text(l10n.welcomeTitle, style: context.text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, height: 1.15)),
                    const SizedBox(height: Insets.sm),
                    Text(
                      l10n.welcomeSubtitle,
                      style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                    const SizedBox(height: Insets.xxl),
                    AppTextField(
                      controller: _email,
                      label: l10n.email,
                      hint: 'you@example.com',
                      prefixIcon: Icons.mail_outline_rounded,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      textCapitalization: TextCapitalization.none,
                      validator: (value) => requiredText(value, l10n.enterYourEmail) ?? (optionalEmail(value) == null ? null : l10n.invalidEmail),
                    ),
                    const SizedBox(height: Insets.lg),
                    FilledButton(
                      onPressed: _sending ? null : _sendCode,
                      child: _sending
                          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                          : Text(l10n.sendSignInCode),
                    ),
                    if (Env.googleSignInEnabled) ...[
                      const SizedBox(height: Insets.lg),
                      Row(children: [
                        const Expanded(child: Divider()),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: Insets.md),
                          child: Text(l10n.or, style: context.text.bodySmall),
                        ),
                        const Expanded(child: Divider()),
                      ]),
                      const SizedBox(height: Insets.lg),
                      OutlinedButton.icon(
                        onPressed: _google ? null : _signInWithGoogle,
                        icon: _google
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.g_mobiledata_rounded, size: 30),
                        label: Text(l10n.continueWithGoogle),
                      ),
                    ],
                    const SizedBox(height: Insets.xl),
                    Text(
                      l10n.termsNote,
                      textAlign: TextAlign.center,
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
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
