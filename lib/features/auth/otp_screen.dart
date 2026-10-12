import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';

/// 6-digit code entry with paste/autofill support and a resend timer.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key, required this.email});
  final String email;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  bool _verifying = false;
  int _resendIn = 45;
  Timer? _timer;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _resendIn = 45);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _resendIn = (_resendIn - 1).clamp(0, 999));
      if (_resendIn == 0) timer.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (code.length < 6) {
      setState(() => _error = context.l10n.enterSixDigitCode);
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).verifyOtp(widget.email, code);
      // The router redirects to the store picker or Home.
    } catch (error) {
      if (!mounted) return;
      unawaited(HapticFeedback.heavyImpact());
      setState(() => _error = errorMessage(error));
      _code.clear();
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    try {
      await ref.read(sessionProvider.notifier).sendOtp(widget.email);
      _startTimer();
      if (mounted) showSuccess(context, context.l10n.newCodeSent);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final digits = _code.text.padRight(6).split('');
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Insets.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(alignment: Alignment.centerLeft, child: FadeSlideIn(child: IconTile(AppIcons.mailRead, size: 64, radius: 22))),
              const SizedBox(height: Insets.xl),
              Text(l10n.checkYourEmail, style: context.text.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: Insets.sm),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: l10n.codeSentTo),
                  TextSpan(text: widget.email, style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
                style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
              ),
              const SizedBox(height: Insets.xxl),
              // One hidden field drives six boxes (paste + SMS/email autofill work).
              Stack(
                children: [
                  Opacity(
                    opacity: 0,
                    child: TextField(
                      controller: _code,
                      focusNode: _focus,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                      onChanged: (value) {
                        setState(() => _error = null);
                        if (value.length == 6) _verify();
                      },
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _focus.requestFocus(),
                    child: _ShakeOnError(
                      error: _error,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (var i = 0; i < 6; i++)
                            Flexible(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                curve: Curves.easeOut,
                                width: 52,
                                height: 62,
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: digits[i].trim().isNotEmpty ? context.colors.primaryContainer.withValues(alpha: 0.6) : context.palette.card,
                                  borderRadius: BorderRadius.circular(Radii.md),
                                  border: Border.all(
                                    width: i == _code.text.length ? 2 : 1,
                                    color: _error != null
                                        ? context.colors.error
                                        : i == _code.text.length
                                            ? context.colors.primary
                                            : context.palette.hairline,
                                  ),
                                  boxShadow: i == _code.text.length && _error == null
                                      ? [BoxShadow(color: context.colors.primary.withValues(alpha: 0.18), blurRadius: 12)]
                                      : null,
                                ),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 150),
                                  transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                                  child: Text(
                                    digits[i].trim(),
                                    key: ValueKey('$i${digits[i]}'),
                                    style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: Insets.md),
                Text(_error!, style: TextStyle(color: context.colors.error)),
              ],
              const SizedBox(height: Insets.xl),
              GradientButton(
                onPressed: _verifying ? null : _verify,
                loading: _verifying,
                icon: AppIcons.lockKey,
                label: l10n.verifyAndSignIn,
              ),
              const SizedBox(height: Insets.md),
              TextButton(
                onPressed: _resendIn > 0 ? null : _resend,
                child: Text(_resendIn > 0 ? l10n.resendCodeIn(_resendIn) : l10n.resendCode),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shakes its child sideways each time a new [error] appears.
class _ShakeOnError extends StatelessWidget {
  const _ShakeOnError({required this.error, required this.child});
  final String? error;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (error == null || context.reduceMotion) return child;
    return child.animate(key: ValueKey(error)).shakeX(duration: 420.ms, hz: 5, amount: 6);
  }
}
