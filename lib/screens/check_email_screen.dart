import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

class CheckEmailScreen extends StatefulWidget {
  final String email;

  const CheckEmailScreen({
    super.key,
    required this.email,
  });

  @override
  State<CheckEmailScreen> createState() => _CheckEmailScreenState();
}

class _CheckEmailScreenState extends State<CheckEmailScreen> {
  static const _cooldownDuration = 30;
  Timer? _timer;
  int _secondsRemaining = _cooldownDuration;
  bool _resending = false;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown({bool reset = false}) {
    _timer?.cancel();
    if (reset) {
      setState(() => _secondsRemaining = _cooldownDuration);
    } else {
      _secondsRemaining = _cooldownDuration;
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      final next = _secondsRemaining - 1;
      setState(() => _secondsRemaining = next);
      if (next == 0) {
        timer.cancel();
        if (identical(_timer, timer)) _timer = null;
      }
    });
  }

  Future<void> _resend() async {
    if (_secondsRemaining > 0 || _resending) return;
    setState(() => _resending = true);
    final auth = context.read<AppState>().auth;

    try {
      await auth.sendPasswordReset(widget.email);
      if (!mounted) return;
      _startCooldown(reset: true);
      showMsg(context, 'Password reset email sent.');
    } catch (error) {
      if (mounted) {
        showMsg(context, auth.friendlyError(error), error: true);
      }
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  String get _countdownLabel {
    final minutes = (_secondsRemaining ~/ 60).toString();
    final seconds = (_secondsRemaining % 60).toString().padLeft(2, '0');
    return 'Resend in $minutes:$seconds';
  }

  Widget _message(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'We sent a reset link to',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colors.textBody,
            fontSize: 14,
            height: 1.55,
          ),
        ),
        Text(
          widget.email,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colors.receiptTextPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Cannot find it? Check your spam folder. The link expires after a short time.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colors.receiptTextSecondary,
            fontSize: 13,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  void _backToLogin() {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Widget _resendAction(BuildContext context) {
    final colors = context.colors;
    final canResend = _secondsRemaining == 0 && !_resending;
    final announcement = _secondsRemaining == _cooldownDuration
        ? 'Resend in 0:30.'
        : _secondsRemaining == 0
            ? 'Resend link is available.'
            : null;

    return Semantics(
      liveRegion: announcement != null,
      label: announcement,
      child: Semantics(
        button: true,
        enabled: canResend,
        label: 'Resend link',
        hint: canResend ? null : 'Available when the countdown ends.',
        onTap: canResend ? _resend : null,
        child: ExcludeSemantics(
          child: Theme(
            data: Theme.of(context).copyWith(
              outlinedButtonTheme: OutlinedButtonThemeData(
                style: OutlinedButton.styleFrom(
                  backgroundColor: colors.surface,
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            child: SecondaryButton(
              label: _secondsRemaining == 0 ? 'Resend link' : _countdownLabel,
              onPressed: canResend ? _resend : null,
              foregroundColor: canResend ? colors.brand : colors.textBody,
              borderColor: colors.receiptSecondaryBorder,
              loading: _resending,
              minHeight: 52,
              borderRadius: 18,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: colors.canvas,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: colors.canvas,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: colors.canvas,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(24, 126, 24, 24),
                  child: ContentWidth(
                    maxWidth: 560,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            color: colors.receiptBrandBg,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.mail_outline,
                            color: colors.brand,
                            size: 40,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          'Check your email',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colors.receiptTextPrimary,
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _message(context),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                child: ContentWidth(
                  maxWidth: 560,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Theme(
                        data: Theme.of(context).copyWith(
                          elevatedButtonTheme: ElevatedButtonThemeData(
                            style: ElevatedButton.styleFrom(
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        child: PrimaryButton(
                          label: 'Back to sign in',
                          onPressed: _backToLogin,
                          backgroundColor: colors.brand,
                          minHeight: 56,
                          borderRadius: 18,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _resendAction(context),
                    ],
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
