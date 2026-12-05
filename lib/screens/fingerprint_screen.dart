import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icons.dart';
import '../widgets/widgets.dart';

/// Binds the signed-in account to biometrics already enrolled by the device.
class FingerprintScreen extends StatefulWidget {
  /// When true the screen is a hard gate for a protected action.
  final bool required;

  const FingerprintScreen({super.key, this.required = false});

  @override
  State<FingerprintScreen> createState() => _FingerprintScreenState();
}

class _FingerprintScreenState extends State<FingerprintScreen> {
  bool _busy = false;
  bool _supported = true;
  bool _probing = true;
  bool _showingSetupGuidance = false;
  List<String> _available = const [];

  static const _goldStart = Color(0xFFEFC45F);
  static const _goldEnd = Color(0xFFDDA33B);
  static const _goldText = Color(0xFF2B1D00);
  static const _greenStart = Color(0xFF0F7B4F);
  static const _greenEnd = Color(0xFF13A06A);
  static const _blue = Color(0xFF1E5AA8);
  static const _muted = Color(0xFF5B6678);
  static const _bodyText = Color(0xFF4A5568);
  static const _border = Color(0xFFE3E8EF);

  @override
  void initState() {
    super.initState();
    _probe();
  }

  Future<void> _probe() async {
    final state = context.read<AppState>();
    final supported = await state.biometric.deviceSupportsBiometrics();
    final enrolled = await state.biometric.enrolledBiometrics();
    if (!mounted) return;
    setState(() {
      _supported = supported;
      _available = enrolled.map((type) => _label(type.name)).toSet().toList();
      _probing = false;
    });
  }

  String _label(String raw) {
    if (raw.contains('finger')) return 'Fingerprint';
    return 'Device biometrics';
  }

  String _displayRegistrationError(String error) {
    if (error == 'Sign in again to register your fingerprint.') {
      return 'Sign in again to set up device biometrics.';
    }
    if (error ==
        'Fingerprint registration cancelled or failed. Add a fingerprint in '
            'your phone settings, then try again.') {
      return 'Device biometrics setup was cancelled or failed. Enable '
          'biometrics in your phone settings, then try again.';
    }
    return error;
  }

  Future<void> _register() async {
    setState(() => _busy = true);
    final state = context.read<AppState>();
    final error = await state.registerFingerprint();
    if (!mounted) return;
    setState(() => _busy = false);
    if (error == null) {
      showMsg(context, 'Device biometrics enabled successfully.');
      if (widget.required && Navigator.of(context).canPop()) {
        Navigator.pop(context, true);
      }
    } else {
      showMsg(context, _displayRegistrationError(error), error: true);
      _probe();
    }
  }

  Future<void> _remove() async {
    final isAdmin = context.read<AppState>().user?.role == UserRole.admin;
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x80121F33),
      builder: (context) => _RemoveBiometricsDialog(
        message: isAdmin
            ? 'You will need to set it up again before you can confirm payouts.'
            : 'You will need to set it up again before you can receive an allowance.',
      ),
    );
    if (ok != true || !mounted) return;
    await context.read<AppState>().removeFingerprint();
    if (mounted) showMsg(context, 'Device biometrics removed.');
  }

  Widget _roundBackButton() {
    return Padding(
      padding: const EdgeInsets.only(left: 20),
      child: Material(
        color: context.colors.surface,
        shape: CircleBorder(
          side: BorderSide(color: context.colors.borderSoft),
        ),
        child: IconButton(
          onPressed: () => Navigator.maybePop(context),
          tooltip: 'Back',
          constraints: const BoxConstraints.tightFor(width: 44, height: 44),
          padding: EdgeInsets.zero,
          icon: Icon(AppIcons.back, color: context.colors.textPrimary),
        ),
      ),
    );
  }

  Widget _hero({required bool registered, required DateTime? enrolledAt}) {
    final message = registered
        ? enrolledAt == null
            ? 'Enabled on this device'
            : 'Enabled ${DateFormat('MMM d, yyyy - h:mm a').format(enrolledAt.toLocal())}'
        : context.read<AppState>().user?.role == UserRole.admin
            ? 'Needed to confirm payouts and cancellations.'
            : 'Needed to confirm each allowance you receive.';

    final titleColor = registered ? Colors.white : _goldText;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: registered
              ? const [_greenStart, _greenEnd]
              : const [_goldStart, _goldEnd],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: registered ? .25 : .45),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                registered ? AppIcons.check : AppIcons.fingerprint,
                color: registered ? _greenStart : _goldText,
                size: 30,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            registered
                ? 'Device biometrics enabled'
                : 'Set up device biometrics',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: titleColor,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: registered ? Colors.white : _goldText,
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepsCard({required bool registered, required bool isAdmin}) {
    final stepTwoTitle = isAdmin ? 'Issue or cancel a payout' : 'Scan the QR';
    final stepTwoBody = isAdmin
        ? 'Biometrics are asked before each action.'
        : 'Open Scan QR on Home when the office is paying out.';
    const steps = [
      (
        title: 'Turn on biometrics on your phone',
        subtitle:
            'Use a fingerprint that is already saved in your phone settings.',
      ),
      (
        title: '',
        subtitle: '',
      ),
      (
        title: 'Confirm with biometrics',
        subtitle: 'Your phone checks it. We never see or store it.',
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(22),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      child: Column(
        children: [
          for (var index = 0; index < steps.length; index++) ...[
            if (index > 0) const Divider(height: 1, color: Color(0xFFEEF1F6)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: index == 0 && !registered
                          ? _blue
                          : const Color(0xFFE8F0FB),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${index + 1}',
                      style: TextStyle(
                        color: index == 0 && !registered ? Colors.white : _blue,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          index == 1 ? stepTwoTitle : steps[index].title,
                          style: const TextStyle(
                            color: Color(0xFF202B3C),
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          index == 1 ? stepTwoBody : steps[index].subtitle,
                          style: const TextStyle(
                            color: _bodyText,
                            fontSize: 13,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _supportRow() {
    final hasBiometrics = !_probing && _supported && _available.isNotEmpty;
    final label = _available.contains('Fingerprint')
        ? 'Fingerprint'
        : 'Device biometrics';
    final background =
        hasBiometrics ? const Color(0xFFE3F6EC) : const Color(0xFFFFF1D0);
    final foreground =
        hasBiometrics ? const Color(0xFF0F6B45) : const Color(0xFF7A4E00);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Supported on this phone',
              style: TextStyle(color: _muted, fontSize: 13),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: foreground,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  hasBiometrics ? label : 'Not set up on this phone',
                  style: TextStyle(
                    color: foreground,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _privacyNote() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFE8F0FB),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(AppIcons.lock, color: Color(0xFF174A8C), size: 18),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Scholar Wallet never captures or stores your biometric data. Your phone does the check.',
              softWrap: true,
              style: TextStyle(
                color: Color(0xFF174A8C),
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSetupGuidance() {
    setState(() => _showingSetupGuidance = true);
  }

  Widget _bottomActions({required bool registered, required bool canRegister}) {
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!registered)
              SizedBox(
                height: 56,
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _busy || _probing
                      ? null
                      : canRegister
                          ? _register
                          : _showSetupGuidance,
                  icon: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(AppIcons.fingerprint, size: 22),
                  label: const Text('Set up now'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _blue,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: _blue,
                    disabledForegroundColor: Colors.white,
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                    shape: buttonShape,
                  ),
                ),
              )
            else
              SizedBox(
                height: 52,
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: canRegister && !_busy ? _register : null,
                  icon: const Icon(AppIcons.fingerprint, size: 20),
                  label: const Text('Enable again'),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: _blue,
                    side: const BorderSide(color: Color(0xFFC9D3E3)),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    shape: buttonShape,
                  ),
                ),
              ),
            if (registered) ...[
              const SizedBox(height: 6),
              SizedBox(
                height: 44,
                width: double.infinity,
                child: TextButton(
                  onPressed: _busy ? null : _remove,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFA32117),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Remove device biometrics'),
                ),
              ),
            ] else if (!widget.required) ...[
              const SizedBox(height: 6),
              SizedBox(
                height: 44,
                width: double.infinity,
                child: TextButton(
                  onPressed: _busy ? null : () => Navigator.maybePop(context),
                  style: TextButton.styleFrom(
                    foregroundColor: _muted,
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Not now'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _noEnrolledBiometricsScreen() {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 130, 24, 24),
          child: Column(
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: context.colors.warningBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  AppIcons.fingerprint,
                  color: context.colors.warningText,
                  size: 42,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Set up biometrics',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Add a fingerprint in your phone settings. You need it to confirm and receive your allowance.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.colors.textBody,
                  fontSize: 14,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 24),
              AppCard(
                radius: 24,
                shadow: false,
                backgroundColor: context.colors.surface,
                borderColor: context.colors.border,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'HOW TO SET UP',
                      style: TextStyle(
                        color: context.colors.receiptTextSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.96,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final step in [
                      '1. Open your phone Settings',
                      '2. Go to Security or Biometrics',
                      '3. Add a fingerprint',
                      '4. Come back and scan again',
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          step,
                          style: TextStyle(
                            color: context.colors.textPrimary,
                            fontSize: 14,
                            height: 1.7,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 28),
          child: SizedBox(
            height: 52,
            child: OutlinedButton(
              onPressed: () => Navigator.popUntil(
                context,
                (route) => route.isFirst,
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: context.colors.brand,
                backgroundColor: context.colors.surface,
                side: BorderSide(color: context.colors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                'Back to Home',
                style: TextStyle(
                  color: context.colors.brand,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showingSetupGuidance) return _noEnrolledBiometricsScreen();

    final state = context.watch<AppState>();
    final registered = state.fingerprintRegistered;
    final enrolledAt = state.fingerprintEnrolledAt;
    final isAdmin = state.user?.role == UserRole.admin;
    final canRegister = _supported && _available.isNotEmpty;

    return Scaffold(
      backgroundColor: context.colors.background,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        leadingWidth: 64,
        leading: _roundBackButton(),
        centerTitle: true,
        title: const Text(
          'Device biometrics',
          style: TextStyle(
            color: Color(0xFF202B3C),
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        backgroundColor: context.colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: ScrollConfiguration(
        behavior: const _FingerprintScrollBehavior(),
        child: ListView(
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          children: [
            _hero(registered: registered, enrolledAt: enrolledAt),
            const SizedBox(height: 18),
            const Text(
              'HOW IT WORKS',
              style: TextStyle(
                color: _muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.96,
              ),
            ),
            const SizedBox(height: 8),
            _stepsCard(registered: registered, isAdmin: isAdmin),
            const SizedBox(height: 10),
            _supportRow(),
            const SizedBox(height: 10),
            _privacyNote(),
          ],
        ),
      ),
      bottomNavigationBar: _bottomActions(
        registered: registered,
        canRegister: canRegister,
      ),
    );
  }
}

class _FingerprintScrollBehavior extends MaterialScrollBehavior {
  const _FingerprintScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}

class _RemoveBiometricsDialog extends StatelessWidget {
  const _RemoveBiometricsDialog({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return ConfirmationDialogShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: Color(0xFFFDE8E6),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              AppIcons.warning,
              color: Color(0xFFA32117),
              size: 26,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Remove device biometrics?',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF202B3C),
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF4A5568),
              fontSize: 14,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1E5AA8),
                      side: const BorderSide(color: Color(0xFFC9D3E3)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFB42318),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('Remove'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
