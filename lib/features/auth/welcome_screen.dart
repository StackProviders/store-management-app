import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../app/theme.dart';
import '../../core/config/env.dart';
import '../../core/device_caps.dart';
import '../../core/providers.dart';
import '../../core/shop_types.dart' show normalizeBdMobile;
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import 'phone_prompts.dart';

/// The app isn't registered with Google for this signing key: no Android
/// OAuth client with this package name + SHA-1 in the web client's Google
/// Cloud project. Credential Manager reports that as a *cancellation*
/// ("[16] Account reauth failed"), which would otherwise look like the user
/// closing the account picker, so nothing at all would happen on tap.
///
/// "[28444] Developer console is not set up correctly" (an *unknown* error)
/// means `GOOGLE_SERVER_CLIENT_ID` isn't the project's **web** client, e.g. the
/// Android client's ID was baked in instead.
@visibleForTesting
bool isGoogleMisconfigured(GoogleSignInException error) {
  if (error.code == GoogleSignInExceptionCode.clientConfigurationError ||
      error.code == GoogleSignInExceptionCode.providerConfigurationError) {
    return true;
  }
  final description = error.description ?? '';
  if (description.contains('[28444]') || description.toLowerCase().contains('developer console')) return true;
  return error.code == GoogleSignInExceptionCode.canceled && (description.contains('[16]') || description.toLowerCase().contains('reauth'));
}

/// The exception as one line for support: the plugin's code and Android's message.
@visibleForTesting
String googleErrorDetails(GoogleSignInException error) =>
    [error.code.name, if (error.description?.trim().isNotEmpty ?? false) error.description!.trim()].join(' · ');

/// Sign in: mobile number with an SMS code (primary, plan step 3) or Google.
/// Email codes stay behind a small link for accounts made before. Accounts are
/// created on first sign-in.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  bool _sending = false;
  bool _google = false;

  /// The email form instead of the number ("ইমেইল দিয়ে ঢুকুন").
  bool _byEmail = false;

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
    _phone.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      final session = ref.read(sessionProvider.notifier);
      final email = _email.text.trim().toLowerCase();
      final phone = _byEmail ? null : normalizeBdMobile(_phone.text)!;
      final query = phone != null ? 'phone=$phone' : 'email=${Uri.encodeComponent(email)}';
      // Round ত৫: an account with a password is asked for it; else a code goes out.
      if (await session.hasPassword(phone: phone, email: phone == null ? email : null)) {
        if (mounted) unawaited(context.push('/password?$query'));
        return;
      }
      if (phone == null) {
        await session.sendOtp(email);
      } else {
        await session.sendPhoneCode(phone);
      }
      if (mounted) unawaited(context.push('/otp?$query'));
    } catch (error) {
      if (mounted) showInfo(context, authErrorText(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// google_sign_in 7 must be initialized exactly once per app run.
  static Future<void>? _googleReady;

  Future<void> _signInWithGoogle() async {
    setState(() => _google = true);
    try {
      final google = GoogleSignIn.instance;
      await (_googleReady ??= google.initialize(serverClientId: Env.googleServerClientId).catchError((Object error) {
        _googleReady = null;
        throw error;
      }));
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) throw Exception('Google did not return an ID token');
      await ref.read(sessionProvider.notifier).signInWithGoogleIdToken(idToken);
    } on GoogleSignInException catch (error) {
      debugPrint('Google sign-in failed: ${error.code.name} ${error.description}');
      if (!mounted) return;
      if (isGoogleMisconfigured(error)) {
        _showGoogleSetupProblem(error);
      } else if (error.code != GoogleSignInExceptionCode.canceled) {
        showError(context, error.description ?? context.l10n.errorGeneric);
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _google = false);
    }
  }

  /// A setup problem stays on screen with Android's exact error, so a
  /// screenshot tells which Google Cloud setting is missing.
  void _showGoogleSetupProblem(GoogleSignInException error) {
    final l10n = context.l10n;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(AppIcons.warning, color: dialogContext.status.danger),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.googleSignInNotConfigured),
            const SizedBox(height: Insets.md),
            Text(l10n.details, style: dialogContext.text.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: Insets.xs),
            SelectableText(
              googleErrorDetails(error),
              style: dialogContext.text.bodySmall?.copyWith(fontFamily: 'monospace', color: dialogContext.colors.onSurfaceVariant),
            ),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(l10n.ok))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final top = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Gradient at the top (white status-bar icons), the sign-in panel at
      // the bottom (icons that read on the canvas).
      value: heroOverlay.copyWith(
        systemNavigationBarIconBrightness: context.isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: [
              // Brand hero.
              HeroCard(
                radius: 0,
                padding: EdgeInsets.fromLTRB(Insets.xl, top + Insets.xxl, Insets.xl, 64),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FadeSlideIn(
                          child: Image.asset('assets/branding/logo.png', width: 76, height: 76, semanticLabel: l10n.appTitle),
                        ),
                        const SizedBox(height: Insets.xl),
                        FadeSlideIn(
                          index: 1,
                          child: Text(
                            l10n.welcomeTitle,
                            style: context.text.headlineLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, height: 1.15),
                          ),
                        ),
                        const SizedBox(height: Insets.sm),
                        FadeSlideIn(
                          index: 2,
                          child: Text(l10n.welcomeSubtitle, style: context.text.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.82))),
                        ),
                        const SizedBox(height: Insets.xl),
                        FadeSlideIn(
                          index: 3,
                          child: Wrap(
                            spacing: Insets.sm,
                            runSpacing: Insets.sm,
                            children: [
                              for (final (icon, label) in [
                                (AppIcons.lightningFilled, l10n.featureFastPos),
                                (AppIcons.cloudOff, l10n.featureOffline),
                                (AppIcons.sync, l10n.featureLive),
                              ])
                                InfoPill(icon: icon, label: label, color: Colors.white, background: Colors.white.withValues(alpha: 0.15)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Sign-in panel overlapping the hero.
              Transform.translate(
                offset: const Offset(0, -32),
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: context.palette.canvas,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                  ),
                  padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.xl, Insets.xl, Insets.xl),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Form(
                        key: _form,
                        child: FadeSlideIn(
                          index: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_byEmail)
                                AppTextField(
                                  controller: _email,
                                  label: l10n.email,
                                  hint: 'you@example.com',
                                  prefixIcon: AppIcons.mail,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.done,
                                  textCapitalization: TextCapitalization.none,
                                  validator: (value) => requiredText(value, l10n.enterYourEmail) ?? (optionalEmail(value) == null ? null : l10n.invalidEmail),
                                )
                              else
                                PhoneNumberField(controller: _phone),
                              const SizedBox(height: Insets.lg),
                              GradientButton(
                                onPressed: _sending ? null : _sendCode,
                                loading: _sending,
                                // An account with a password gets the password page, not an SMS.
                                icon: AppIcons.arrowForward,
                                label: l10n.loginNext,
                              ),
                              if (Env.googleSignInEnabled && DeviceCaps.googleSignIn) ...[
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
                                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: context.palette.card),
                                  onPressed: _google ? null : _signInWithGoogle,
                                  icon: _google
                                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                      : const Icon(AppIcons.google, size: 22),
                                  label: Text(l10n.continueWithGoogle),
                                ),
                              ],
                              const SizedBox(height: Insets.lg),
                              // For accounts made with an email before plan
                              // step 3: kept, but out of the way.
                              Center(
                                child: TextButton(
                                  key: const ValueKey('sign-in-other-way'),
                                  onPressed: _sending ? null : () => setState(() => _byEmail = !_byEmail),
                                  child: Text(_byEmail ? l10n.signInWithMobile : l10n.signInWithEmail),
                                ),
                              ),
                              const SizedBox(height: Insets.sm),
                              Text(
                                l10n.termsNote,
                                textAlign: TextAlign.center,
                                style: context.text.bodySmall?.copyWith(color: context.palette.subtle),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
