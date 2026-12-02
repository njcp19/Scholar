import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import '../widgets/app_icons.dart';
import 'forgot_password_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final bool _remember = true;
  bool _obscure = true;
  bool _busy = false;
  bool _bioBusy = false;
  bool _bioAvailable = false;
  bool _autoPrompted = false;

  static const _kRememberEmail = 'remember_email';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final state = context.read<AppState>();
    // FR-03 "Remember me": prefill the last used email.
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_kRememberEmail);
      if (saved != null && mounted) setState(() => _email.text = saved);
    } catch (_) {}

    // FR-26: biometric sign-in is offered only when it was enabled before.
    final creds = await state.biometric.savedCredentials();
    final supported = await state.biometric.deviceSupportsBiometrics();
    if (!mounted) return;
    setState(() => _bioAvailable = supported && creds != null);
    if (_bioAvailable && !_autoPrompted) {
      _autoPrompted = true;
      _bioLogin(); // show the biometric prompt right away
    }
  }

  Future<void> _login() async {
    if (_email.text.isEmpty || _password.text.isEmpty) {
      showMsg(context, 'Enter your email and password.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final state = context.read<AppState>();
      state.user =
          await state.auth.signIn(email: _email.text, password: _password.text);
      state.lastLoginPassword = _password.text;
      // FR-03 "Remember me": persist (or clear) the email.
      try {
        final prefs = await SharedPreferences.getInstance();
        if (_remember) {
          await prefs.setString(_kRememberEmail, _email.text.trim());
        } else {
          await prefs.remove(_kRememberEmail);
        }
      } catch (_) {}
      // AuthGate rebuilds automatically via authState stream.
    } catch (e) {
      if (mounted) {
        final message = e is FirebaseAuthException &&
                const {
                  'wrong-password',
                  'invalid-credential',
                  'invalid-login-credentials',
                }.contains(e.code)
            ? 'The password is incorrect. Try again.'
            : context.read<AppState>().auth.friendlyError(e);
        showMsg(context, message, error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// FR-26/FR-27: biometric prompt -> on success sign in with the on-device
  /// credentials; on failure/cancel the user simply uses the form above.
  Future<void> _bioLogin() async {
    final state = context.read<AppState>();
    final creds = await state.biometric.savedCredentials();
    if (!mounted) return;
    if (creds == null) {
      showMsg(context, 'Enable biometric login in Settings after signing in.',
          error: true);
      return;
    }
    setState(() => _bioBusy = true);
    final ok =
        await state.biometric.verify(reason: "Sign in to Scholar Wallet");
    if (!ok) {
      // FR-27 fallback: biometrics unavailable/failed -> password form stays.
      if (mounted) setState(() => _bioBusy = false);
      return;
    }
    try {
      state.user = await state.auth.signIn(email: creds.$1, password: creds.$2);
      state.lastLoginPassword = creds.$2;
    } catch (e) {
      if (mounted) {
        showMsg(
            context,
            'Saved credentials no longer work. '
            'Please sign in with your password.',
            error: true);
        await state.disableBiometric();
        setState(() => _bioAvailable = false);
      }
    } finally {
      if (mounted) setState(() => _bioBusy = false);
    }
  }

  Future<void> _forgot() async {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ForgotPasswordScreen(initialEmail: _email.text),
      ),
    );
  }

  TextStyle _fieldLabelStyle(BuildContext context) => const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: Color(0xFF5B6678),
        letterSpacing: 0.06,
      );

  InputDecoration _fieldDecoration(
    BuildContext context, {
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    final colors = context.colors;
    OutlineInputBorder border(Color color, {double width = 1}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );

    return InputDecoration(
      filled: true,
      fillColor: colors.surface,
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 15, color: Color(0xFF5B6678)),
      prefixIcon: Padding(
        padding: const EdgeInsets.only(left: 14, right: 10),
        child: Icon(icon, size: 18, color: const Color(0xFF8A94A6)),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 42, minHeight: 48),
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: border(const Color(0xFFD5DCE7)),
      enabledBorder: border(const Color(0xFFD5DCE7)),
      focusedBorder: border(colors.brand, width: 1.5),
    );
  }

  Widget _field(BuildContext context, String label, Widget input) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _fieldLabelStyle(context)),
          const SizedBox(height: 6),
          SizedBox(
            height: 52,
            child: input,
          ),
        ],
      );

  Widget _loginCard(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFE3E8EF)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF123F86).withValues(alpha: .10),
            blurRadius: 32,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _field(
            context,
            'EMAIL',
            AppTextField(
              controller: _email,
              maxLines: 1,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              style: TextStyle(fontSize: 15, color: colors.textPrimary),
              decoration: _fieldDecoration(
                context,
                hint: 'name@email.com',
                icon: Icons.mail_outline,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _field(
            context,
            'PASSWORD',
            AppTextField(
              controller: _password,
              obscureText: _obscure,
              maxLines: 1,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _login(),
              style: TextStyle(fontSize: 15, color: colors.textPrimary),
              decoration: _fieldDecoration(
                context,
                hint: 'Password',
                icon: Icons.lock_outline,
                suffix: IconButton(
                  tooltip: _obscure ? 'Show password' : 'Hide password',
                  constraints:
                      const BoxConstraints.tightFor(width: 64, height: 48),
                  padding: EdgeInsets.zero,
                  icon: Text(
                    _obscure ? 'Show' : 'Hide',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.brand,
                    ),
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: _forgot,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Transform.translate(
                      offset: const Offset(0, -4),
                      child: Text(
                        'Forgot password?',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: colors.brand,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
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
              label: 'Sign in',
              onPressed: _busy ? null : _login,
              loading: _busy,
              backgroundColor: colors.brand,
              minHeight: 56,
              borderRadius: 18,
            ),
          ),
          if (_bioAvailable) ...[
            const SizedBox(height: 12),
            SecondaryButton(
              label: 'Sign in with biometrics',
              onPressed: _bioBusy ? null : _bioLogin,
              icon: AppIcons.fingerprint,
              iconColor: colors.brand,
              foregroundColor: colors.brand,
              loading: _bioBusy,
              minHeight: 56,
              borderRadius: 18,
            ),
          ],
        ],
      ),
    );
  }

  Widget _signupPrompt(BuildContext context) {
    final colors = context.colors;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          "Don't have an account? ",
          style: TextStyle(fontSize: 14, color: colors.textBody),
        ),
        InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SignupScreen()),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Align(
              alignment: Alignment.center,
              child: Text(
                'Sign up as a scholar',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: colors.brand,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: colors.header,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: colors.background,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: colors.canvas,
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final topInset = MediaQuery.paddingOf(context).top;
              final media = MediaQuery.of(context);
              final textWidth = constraints.maxWidth - 24 - 150;
              final defaultStyle = DefaultTextStyle.of(context).style;
              double measureHeroText(String text, TextStyle style) {
                final painter = TextPainter(
                  text: TextSpan(
                    text: text,
                    style: defaultStyle.merge(style),
                  ),
                  textDirection: Directionality.of(context),
                  textScaler: media.textScaler,
                )..layout(maxWidth: textWidth);
                return painter.height;
              }

              final headlineHeight = measureHeroText(
                'Welcome back',
                const TextStyle(
                  fontSize: 30,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                ),
              );
              final subtitleHeight = measureHeroText(
                'Sign in to see your allowance and scan your payout.',
                const TextStyle(fontSize: 14, height: 1.5),
              );
              final heroHeight = math.max(
                330.0,
                topInset + 118 + headlineHeight + 8 + subtitleHeight + 40,
              );
              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _LoginHero(height: heroHeight, topInset: topInset),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            20,
                            heroHeight - 40,
                            20,
                            0,
                          ),
                          child: _loginCard(context),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: _LoginFeatureRow(),
                    ),
                    const SizedBox(height: 24),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                      child: _signupPrompt(context),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LoginHero extends StatelessWidget {
  const _LoginHero({required this.height, required this.topInset});

  final double height;
  final double topInset;

  @override
  Widget build(BuildContext context) {
    const heroStart = Color(0xFF1E5AA8);
    const heroEnd = Color(0xFF123F86);
    return SizedBox(
      width: double.infinity,
      height: height,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(44),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [heroStart, heroEnd],
            ),
          ),
          child: Stack(
            children: [
              ExcludeSemantics(
                child: IgnorePointer(
                  child: Stack(
                    children: [
                      Positioned(
                        top: -60,
                        right: -70,
                        child: _heroCircle(240, Colors.white, .07),
                      ),
                      Positioned(
                        left: -60,
                        top: 150,
                        child: _heroCircle(180, Colors.white, .06),
                      ),
                      Positioned(
                        right: 46,
                        top: 200,
                        child: _heroCircle(16, const Color(0xFFEFC45F), .9),
                      ),
                      Positioned(
                        left: 52,
                        top: 86,
                        child: _heroCircle(10, const Color(0xFFEFC45F), .7),
                      ),
                      Positioned(
                        right: 92,
                        top: 70,
                        child: _heroCircle(8, Colors.white, .5),
                      ),
                      Positioned(
                        top: 104,
                        right: 22,
                        child: Transform.rotate(
                          angle: .14,
                          child: Container(
                            width: 132,
                            height: 80,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFFEFC45F),
                                  Color(0xFFDDA33B),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF08172F)
                                      .withValues(alpha: .28),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Stack(
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF2B1D00)
                                            .withValues(alpha: .22),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Container(
                                      width: 78,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF2B1D00)
                                            .withValues(alpha: .3),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                  ],
                                ),
                                Positioned(
                                  right: 0,
                                  bottom: 2,
                                  child: Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2B1D00)
                                          .withValues(alpha: .15),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 24,
                        top: 190,
                        child: Transform.rotate(
                          angle: -.14,
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .16),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.qr_code_2_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: topInset + 40,
                left: 24,
                right: 24,
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'S',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1E5AA8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Scholar Wallet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: topInset + 118,
                left: 24,
                right: 150,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Welcome back',
                      style: TextStyle(
                        fontSize: 30,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Sign in to see your allowance and scan your payout.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: Colors.white.withValues(alpha: .82),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heroCircle(double diameter, Color color, double opacity) => Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          color: color.withValues(alpha: opacity),
          shape: BoxShape.circle,
        ),
      );
}

class _LoginFeature extends StatelessWidget {
  const _LoginFeature({
    required this.label,
    required this.icon,
    required this.tileColor,
    required this.iconColor,
  });

  final String label;
  final IconData icon;
  final Color tileColor;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE3E8EF)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: tileColor,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1A2530),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginFeatureRow extends StatelessWidget {
  const _LoginFeatureRow();

  @override
  Widget build(BuildContext context) => const Row(
        children: [
          Expanded(
            child: _LoginFeature(
              label: 'Scan to claim',
              icon: Icons.qr_code_2_rounded,
              tileColor: Color(0xFFE8F0FB),
              iconColor: Color(0xFF1E5AA8),
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: _LoginFeature(
              label: 'Biometric safe',
              icon: Icons.fingerprint,
              tileColor: Color(0xFFFFF3D6),
              iconColor: Color(0xFF7A4E00),
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: _LoginFeature(
              label: 'Track payouts',
              icon: Icons.account_balance_wallet_outlined,
              tileColor: Color(0xFFE3F6EC),
              iconColor: Color(0xFF0F6B45),
            ),
          ),
        ],
      );
}
