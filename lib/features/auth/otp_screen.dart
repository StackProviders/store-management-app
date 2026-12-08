import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';
import 'phone_prompts.dart';

const _codeLength = 6;
final _codeRun = RegExp(r'(?<!\d)\d{6}(?!\d)');
final _nonDigit = RegExp(r'\D');
final _banglaDigit = RegExp('[০-৯]');

/// Bangla keyboards type ০-৯; the code is checked as ASCII digits.
String _asciiDigits(String text) => text.replaceAllMapped(_banglaDigit, (m) => '${m[0]!.codeUnitAt(0) - 0x09E6}');

/// The sign-in code inside pasted text ("Your code is 482913 …"), or null.
/// A lone 6-digit run wins; otherwise the text must be nothing but the code
/// with separators ("482 913", "482-913").
String? extractOtp(String text) {
  final ascii = _asciiDigits(text);
  final run = _codeRun.firstMatch(ascii);
  if (run != null) return run[0];
  final digits = ascii.replaceAll(_nonDigit, '');
  return digits.length == _codeLength ? digits : null;
}

/// Keeps the field to the code's digits. A paste or autofill (several
/// characters at once) is replaced by the code found in it, so pasting a whole
/// email sentence still fills the boxes.
class OtpInputFormatter extends TextInputFormatter {
  const OtpInputFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = _asciiDigits(newValue.text).replaceAll(_nonDigit, '');
    if (newValue.text.length - oldValue.text.length > 1) digits = extractOtp(newValue.text) ?? digits;
    if (digits.length > _codeLength) digits = digits.substring(0, _codeLength);
    return TextEditingValue(text: digits, selection: TextSelection.collapsed(offset: digits.length));
  }
}

/// 6-digit code entry with paste/autofill support and a resend timer.
///
/// Signs in with a code sent to [email] or, by SMS, to [phone] (plan step 3).
/// With [addingPhone] it saves [phone] as the signed-in account's login
/// number instead, and pops `true`. With [deletingAccount] the code sent to
/// [phone] deletes the account (one made from a number has no mailbox for the
/// usual confirmation link), and the app signs out.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key, this.email = '', this.phone = '', this.addingPhone = false, this.deletingAccount = false});
  final String email;
  final String phone;
  final bool addingPhone;
  final bool deletingAccount;

  bool get bySms => phone.isNotEmpty;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> with WidgetsBindingObserver {
  final _code = TextEditingController();
  final _focus = FocusNode();
  bool _verifying = false;
  int _resendIn = 45;
  Timer? _timer;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _focus.addListener(_onFocusChanged);
    _startTimer();
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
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
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Back from the mail app (code copied): bring the keyboard straight back.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && !_verifying && _code.text.length < _codeLength) _showKeyboard();
  }

  /// Focuses the field and opens the keyboard. `requestFocus` alone does
  /// nothing when the field is already focused but the keyboard was dismissed
  /// (back button, app switch) — why tapping the boxes used to do nothing.
  void _showKeyboard() {
    if (_focus.hasFocus) {
      unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.show'));
    } else {
      _focus.requestFocus();
    }
  }

  void _onChanged(String value) {
    setState(() => _error = null);
    if (value.length == _codeLength) _verify();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final code = extractOtp(data?.text ?? '');
    if (code == null) {
      showInfo(context, context.l10n.noCodeOnClipboard);
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    _code.value = TextEditingValue(text: code, selection: const TextSelection.collapsed(offset: _codeLength));
    _onChanged(code);
  }

  Future<void> _verify() async {
    if (_verifying) return;
    final code = _code.text.trim();
    if (code.length < _codeLength) {
      setState(() => _error = context.l10n.enterSixDigitCode);
      _showKeyboard();
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      final session = ref.read(sessionProvider.notifier);
      if (widget.addingPhone) {
        await session.verifyAddPhone(widget.phone, code);
        if (mounted) context.pop(true);
        return;
      }
      if (widget.deletingAccount) {
        // Signs out: the router then shows the welcome screen with the notice.
        await session.confirmAccountDeletion(code, notice: context.l10n.accountDeleted);
        return;
      }
      if (widget.bySms) {
        await session.verifyPhone(widget.phone, code);
      } else {
        await session.verifyOtp(widget.email, code);
      }
      // The router redirects to the name, the store picker or Home.
    } catch (error) {
      if (!mounted) return;
      unawaited(HapticFeedback.heavyImpact());
      setState(() => _error = authErrorText(error));
      _code.clear();
      _showKeyboard();
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    try {
      final session = ref.read(sessionProvider.notifier);
      if (widget.addingPhone) {
        await session.sendAddPhoneCode(widget.phone);
      } else if (widget.deletingAccount) {
        await session.requestAccountDeletion();
      } else if (widget.bySms) {
        await session.sendPhoneCode(widget.phone);
      } else {
        await session.sendOtp(widget.email);
      }
      _startTimer();
      if (mounted) showSuccess(context, context.l10n.newCodeSent);
    } catch (error) {
      if (mounted) showInfo(context, authErrorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final digits = _code.text.padRight(_codeLength).split('');
    final active = _focus.hasFocus ? _code.text.length.clamp(0, _codeLength - 1) : -1;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Insets.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: FadeSlideIn(child: IconTile(widget.bySms ? AppIcons.sms : AppIcons.mailRead, size: 64, radius: 22)),
              ),
              const SizedBox(height: Insets.xl),
              Text(widget.bySms ? l10n.checkYourSms : l10n.checkYourEmail, style: context.text.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: Insets.sm),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: widget.bySms ? l10n.codeSentToNumber : l10n.codeSentTo),
                  TextSpan(text: widget.bySms ? widget.phone : widget.email, style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
                style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
              ),
              const SizedBox(height: Insets.xxl),
              // The six boxes are drawn under a transparent field that takes
              // every touch: a tap always opens the keyboard and a long press
              // offers Paste (paste and email/SMS autofill fill all six).
              Stack(
                children: [
                  IgnorePointer(
                    child: _ShakeOnError(
                      error: _error,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (var i = 0; i < _codeLength; i++)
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
                                    width: i == active ? 2 : 1,
                                    color: _error != null
                                        ? context.colors.error
                                        : i == active
                                            ? context.colors.primary
                                            : context.palette.hairline,
                                  ),
                                  boxShadow: i == active && _error == null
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
                  Positioned.fill(
                    child: TextSelectionTheme(
                      // Text, caret and selection stay invisible; the boxes show the code.
                      data: const TextSelectionThemeData(
                        cursorColor: Colors.transparent,
                        selectionColor: Colors.transparent,
                        selectionHandleColor: Colors.transparent,
                      ),
                      child: TextField(
                        key: const ValueKey('otp-field'),
                        controller: _code,
                        focusNode: _focus,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        inputFormatters: const [OtpInputFormatter()],
                        showCursor: false,
                        enableSuggestions: false,
                        autocorrect: false,
                        style: const TextStyle(color: Colors.transparent, fontSize: 1, height: 1),
                        decoration: const InputDecoration(
                          isCollapsed: true,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          focusedErrorBorder: InputBorder.none,
                          counterText: '',
                        ),
                        onTap: _showKeyboard,
                        onChanged: _onChanged,
                        onSubmitted: (_) => _verify(),
                      ),
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: Insets.md),
                Text(_error!, style: TextStyle(color: context.colors.error)),
              ],
              const SizedBox(height: Insets.sm),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: const ValueKey('otp-paste'),
                  onPressed: _verifying ? null : _paste,
                  icon: const Icon(AppIcons.paste, size: 18),
                  label: Text(l10n.pasteCode),
                ),
              ),
              const SizedBox(height: Insets.md),
              GradientButton(
                onPressed: _verifying ? null : _verify,
                loading: _verifying,
                icon: AppIcons.lockKey,
                label: widget.deletingAccount
                    ? l10n.verifyAndDelete
                    : widget.addingPhone
                        ? l10n.verifyAndSave
                        : l10n.verifyAndSignIn,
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
