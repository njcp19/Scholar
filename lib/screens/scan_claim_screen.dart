import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../services/qr_service.dart';
import '../services/wallet_service.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import '../widgets/app_icons.dart';
import '../widgets/shell_tab_controller.dart';
import 'fingerprint_screen.dart';
import 'not_on_payout_list_screen.dart';
import 'payout_confirmation_screen.dart';
import 'payout_received_screen.dart';

const _notOnPayoutListMessage =
    'You are not on this payout list. Please check with the office.';

/// Scholar: scan the QR code the ADMIN issued for this payout.
///
/// Flow: camera detects QR -> look up the claim -> confirm with fingerprint ->
/// server-side single-use redemption -> balance credited.
class ScanClaimScreen extends StatefulWidget {
  final ShellTabController? shellController;

  const ScanClaimScreen({super.key, this.shellController});

  @override
  State<ScanClaimScreen> createState() => _ScanClaimScreenState();
}

Future<AllowanceClaim> loadScannedPayoutPreview({
  required WalletService wallet,
  required String token,
  required String scholarId,
  String? eventBatchId,
}) async {
  final preview = eventBatchId == null
      ? await wallet.previewClaim(token)
      : await wallet.previewProgramPayout(
          batchId: eventBatchId,
          scholarId: scholarId,
        );
  if (preview == null) {
    throw WalletException(eventBatchId == null
        ? 'This is not a valid payout QR.'
        : _notOnPayoutListMessage);
  }
  return preview;
}

class _ScanClaimScreenState extends State<ScanClaimScreen>
    with SingleTickerProviderStateMixin {
  late final MobileScannerController _controller;
  late final AnimationController _scanLine;
  bool _handling = false;
  bool _cameraError = false;
  bool _cameraReady = false;
  bool _reduceMotion = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      formats: const [BarcodeFormat.qrCode],
    )..addListener(_onControllerChanged);
    _scanLine = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion || _handling) {
      _scanLine.stop();
    } else if (!_scanLine.isAnimating) {
      _scanLine.repeat(reverse: true);
    }
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final scannerState = _controller.value;
    final cameraError = _cameraError || scannerState.error != null;
    final cameraReady = scannerState.isInitialized;
    if (cameraError != _cameraError || cameraReady != _cameraReady) {
      setState(() {
        _cameraError = cameraError;
        _cameraReady = cameraReady;
      });
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    _scanLine.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handling) return;
    final raw = capture.barcodes
        .map((b) => b.rawValue)
        .firstWhere((v) => v != null && v.isNotEmpty, orElse: () => null);
    if (raw == null) return;
    final payload = ClaimQrPayload.tryParse(raw);
    if (payload == null) {
      setState(() =>
          _message = 'Not a payout QR. Scan a payout QR or enter its code.');
      return;
    }
    await _handleToken(
      payload.token,
      eventBatchId: payload.isProgramEvent ? payload.claimId : null,
    );
  }

  Future<void> _handleToken(String token, {String? eventBatchId}) async {
    if (_handling) return;
    _scanLine.stop();
    setState(() {
      _handling = true;
      _message = null;
    });
    var leaving = false;
    final state = context.read<AppState>();
    try {
      // Pause camera detections while another route, dialog or OS prompt is open.
      try {
        await _controller.stop();
      } catch (_) {}
      await state.refreshProfile();
      if (!mounted) return;
      if (state.user?.canReceiveAllowance != true) {
        throw WalletException(
            'Only active, admin-verified scholars can receive allowance.');
      }
      final preview = await loadScannedPayoutPreview(
        wallet: state.wallet,
        token: token,
        scholarId: state.user!.id,
        eventBatchId: eventBatchId,
      );
      if (!mounted) return;
      if (preview.scholarId != state.user!.id) {
        throw WalletException(
            'This payout QR does not belong to your account.');
      }
      if (!preview.isPending) {
        throw WalletException(preview.isReceived
            ? 'You already received this allowance.'
            : 'This payout was cancelled.');
      }
      // Amount is reviewed BEFORE either biometric setup or confirmation.
      final confirmed = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => PayoutConfirmationScreen(claim: preview),
          ));
      if (!mounted || confirmed != true) return;
      if (!state.fingerprintRegistered) {
        await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (_) => const FingerprintScreen(required: true),
            ));
        if (!mounted || !state.fingerprintRegistered) return;
      }
      final verified = await state.verifyFingerprint(
          'Confirm allowance receipt: PHP ${fmtPhp(preview.amount)}');
      if (!mounted) return;
      if (!verified) {
        throw WalletException(
            'We could not match your fingerprint. Nothing was added to your wallet. Try again.');
      }
      final receivedAmount = eventBatchId == null
          ? await state.wallet.claimAllowance(
              token: token,
              scholarId: state.user!.id,
            )
          : await state.wallet.claimProgramPayout(
              eventToken: token,
              scholarId: state.user!.id,
            );
      // Receipt already succeeded: a refresh failure must not imply it failed.
      try {
        await state.refreshBalance();
      } catch (_) {
        // Receipt already succeeded; show the receipt screen even if refresh fails.
      }
      if (!mounted) return;
      leaving = true;
      await Navigator.pushReplacement<bool, bool>(
        context,
        MaterialPageRoute<bool>(
          builder: (_) => PayoutReceivedScreen(
            claim: preview,
            receivedAmount: receivedAmount,
            shellController: widget.shellController,
          ),
        ),
        result: true,
      );
    } on WalletException catch (error) {
      if (mounted &&
          eventBatchId != null &&
          error.message == _notOnPayoutListMessage) {
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (_) => NotOnPayoutListScreen(
              shellController: widget.shellController,
            ),
          ),
        );
      } else if (mounted) {
        showMsg(context, error.message, error: true);
      }
    } catch (_) {
      if (mounted) {
        showMsg(context,
            'Could not finish. Refresh My Payouts to check receipt status before trying again.',
            error: true);
      }
    } finally {
      if (mounted && !leaving) {
        setState(() => _handling = false);
        if (!_reduceMotion) _scanLine.repeat(reverse: true);
        if (!_cameraError) {
          try {
            await _controller.start();
          } catch (_) {}
        }
      }
    }
  }

  Future<void> _manualEntry() async {
    final controller = TextEditingController();
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AppBottomSheet(
        title: 'Enter payout code',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              controller: controller,
              hintText: 'Paste the code printed under the QR',
              keyboardType: TextInputType.text,
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Continue',
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              minHeight: 56,
              borderRadius: 18,
            ),
          ],
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    controller.dispose();
    if (!mounted || code == null || code.isEmpty) return;
    final parsed = ClaimQrPayload.tryParse(code);
    if (parsed == null) {
      showMsg(context, 'Invalid payout code. Check the code and try again.',
          error: true);
      return;
    }
    await _handleToken(
      parsed.token,
      eventBatchId: parsed.isProgramEvent ? parsed.claimId : null,
    );
  }

  Future<void> _toggleTorch() async {
    try {
      await _controller.toggleTorch();
    } catch (_) {
      if (mounted) {
        showMsg(context, 'Could not change the camera light.', error: true);
      }
    }
  }

  Future<void> _openBiometricSetup() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const FingerprintScreen()),
    );
  }

  Widget _scanFrame(BuildContext context, double frameSize) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: SizedBox.square(
        dimension: frameSize,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.scannerFrameStart,
                    AppColors.scannerFrameEnd,
                  ],
                ),
              ),
            ),
            if (!_cameraError)
              MobileScanner(
                controller: _controller,
                onDetect: _onDetect,
                errorBuilder: (context, error, child) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && !_cameraError) {
                      setState(() => _cameraError = true);
                    }
                  });
                  return const SizedBox.shrink();
                },
              ),
            const ColoredBox(color: AppColors.scannerFrameOverlay),
            if (!_reduceMotion)
              AnimatedBuilder(
                animation: _scanLine,
                builder: (context, child) => Positioned(
                  top: 28 + (frameSize - 56) * _scanLine.value,
                  left: 28,
                  right: 28,
                  child: child!,
                ),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.scannerGoldLine,
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                  child: SizedBox(height: 3),
                ),
              )
            else
              Positioned(
                top: frameSize / 2,
                left: 28,
                right: 28,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.scannerGoldLine,
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                  child: SizedBox(height: 3),
                ),
              ),
            const IgnorePointer(
              child: CustomPaint(
                painter: _ScanFramePainter(
                  color: AppColors.scannerGold,
                ),
              ),
            ),
            if (_handling)
              const ColoredBox(
                color: AppColors.scannerLoadingOverlay,
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.scannerGold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final torchAvailable =
        _cameraReady && _controller.value.torchState != TorchState.unavailable;
    final torchIsOn = _controller.value.torchState == TorchState.on;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.scannerBackground,
        body: SafeArea(
          child: ContentWidth(
            child: Stack(
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                      child: SizedBox(
                        height: 44,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 44),
                              child: Text(
                                'Scan QR',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.scannerText,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _RoundScanBarButton(
                                tooltip: 'Back',
                                icon: AppIcons.back,
                                onPressed: () => Navigator.maybePop(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final frameSize = (constraints.maxWidth - 40)
                              .clamp(0.0, 280.0)
                              .toDouble();
                          return SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 28, 20, 340),
                            child: Column(
                              children: [
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 8),
                                  child: Text(
                                    "Point your camera at the administrator's "
                                    'QR code',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppColors.scannerText,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 8),
                                  child: Text(
                                    'Your allowance is added after you confirm '
                                    'with your fingerprint.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppColors.scannerMutedText,
                                      fontSize: 14,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 30),
                                Center(
                                  child: _scanFrame(context, frameSize),
                                ),
                                const SizedBox(height: 44),
                                const Text(
                                  'Hold steady. It scans automatically.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.scannerMutedText,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 76),
                                IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(
                                        child: _scanStepCard(
                                          'STEP 1',
                                          'Go to the office',
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: _scanStepCard(
                                          'STEP 2',
                                          'Scan the QR',
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: _scanStepCard(
                                          'STEP 3',
                                          'Confirm with biometrics',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_cameraError) ...[
                                  const SizedBox(height: 20),
                                  const InfoBanner(
                                    icon: AppIcons.cameraOff,
                                    message:
                                        'Camera is not available on this device. Enter your payout code below.',
                                    backgroundColor:
                                        AppColors.scannerErrorBackground,
                                    iconColor: AppColors.scannerErrorText,
                                    textColor: AppColors.scannerErrorText,
                                    maxLines: 4,
                                  ),
                                ],
                                if (_message != null) ...[
                                  const SizedBox(height: 12),
                                  InfoBanner(
                                    icon: AppIcons.error,
                                    message: _message!,
                                    backgroundColor:
                                        AppColors.scannerErrorBackground,
                                    iconColor: AppColors.scannerErrorText,
                                    textColor: AppColors.scannerErrorText,
                                    maxLines: 4,
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 28,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ScanQrActionCard(
                        fingerprintRegistered: state.fingerprintRegistered,
                        onBiometricTap: _openBiometricSetup,
                        onManualPressed: _handling ? null : _manualEntry,
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: OutlinedButton(
                          onPressed: torchAvailable ? _toggleTorch : null,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.scannerText,
                            side: BorderSide(
                              color:
                                  AppColors.scannerText.withValues(alpha: .3),
                            ),
                            backgroundColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                torchIsOn
                                    ? AppIcons.flashlight
                                    : AppIcons.flashlightOff,
                                size: 20,
                                color: AppColors.scannerText,
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    torchIsOn
                                        ? 'Turn off flashlight'
                                        : 'Turn on flashlight',
                                    maxLines: 1,
                                    softWrap: false,
                                    style: const TextStyle(
                                      color: AppColors.scannerText,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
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
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _scanStepCard(String label, String instruction) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.scannerText.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.scannerText.withValues(alpha: .16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.scannerGold,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: .72,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            instruction,
            style: const TextStyle(
              color: AppColors.scannerText,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class ScanQrActionCard extends StatefulWidget {
  final bool fingerprintRegistered;
  final VoidCallback onBiometricTap;
  final VoidCallback? onManualPressed;

  const ScanQrActionCard({
    super.key,
    required this.fingerprintRegistered,
    required this.onBiometricTap,
    required this.onManualPressed,
  });

  @override
  State<ScanQrActionCard> createState() => _ScanQrActionCardState();
}

class _ScanQrActionCardState extends State<ScanQrActionCard> {
  bool _expanded = false;

  Widget _actionButton(
    BuildContext context, {
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    required bool primary,
  }) {
    final colors = context.colors;
    final foreground = primary ? colors.onHeader : colors.textPrimary;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
    );
    final content = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: primary ? 24 : 18, color: foreground),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );

    return SizedBox(
      height: 48,
      width: double.infinity,
      child: primary
          ? ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.scannerText.withValues(alpha: .1),
                foregroundColor: foreground,
                minimumSize: const Size.fromHeight(48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                elevation: 0,
                shape: shape.copyWith(
                  side: BorderSide(
                    color: AppColors.scannerText.withValues(alpha: .3),
                  ),
                ),
              ),
              child: content,
            )
          : OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                foregroundColor: foreground,
                side: BorderSide(color: colors.border),
                minimumSize: const Size.fromHeight(48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: shape,
              ),
              child: content,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final manualButton = _actionButton(
      context,
      label: 'Enter code',
      icon: AppIcons.keyboard,
      onPressed: widget.onManualPressed,
      primary: true,
    );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.scannerText.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.scannerText.withValues(alpha: .16),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const Icon(
                    AppIcons.keyboard,
                    color: AppColors.scannerGold,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Enter code',
                      style: TextStyle(
                        color: AppColors.scannerText,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    color: AppColors.scannerText,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            Divider(
              height: 1,
              color: AppColors.scannerText.withValues(alpha: .16),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Tooltip(
                    message: widget.fingerprintRegistered
                        ? 'Device biometrics settings'
                        : 'Set up device biometrics',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: widget.onBiometricTap,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.scannerGoldWash,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              AppIcons.fingerprint,
                              color: AppColors.scannerGold,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Device biometrics confirm the payout',
                                  style: TextStyle(
                                    color: AppColors.scannerText,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SizedBox(height: 3),
                                Text(
                                  "You'll be asked right after scanning",
                                  style: TextStyle(
                                    color: AppColors.scannerMutedText,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  manualButton,
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RoundScanBarButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  const _RoundScanBarButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.scannerText.withValues(alpha: .1),
        shape: CircleBorder(
          side: BorderSide(
            color: AppColors.scannerText.withValues(alpha: .25),
          ),
        ),
        child: IconButton(
          onPressed: onPressed,
          constraints: const BoxConstraints.tightFor(width: 44, height: 44),
          padding: EdgeInsets.zero,
          color: AppColors.scannerText,
          icon: Icon(icon, size: 22),
        ),
      ),
    );
  }
}

class _ScanFramePainter extends CustomPainter {
  final Color color;

  const _ScanFramePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    const arm = 56.0;
    const radius = 28.0;
    const inset = 2.5;
    final width = size.width - inset * 2;
    final height = size.height - inset * 2;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.save();
    canvas.translate(inset, inset);
    final segments = <Path>[
      Path()
        ..moveTo(0, arm)
        ..lineTo(0, radius)
        ..quadraticBezierTo(0, 0, radius, 0)
        ..lineTo(arm, 0),
      Path()
        ..moveTo(width - arm, 0)
        ..lineTo(width - radius, 0)
        ..quadraticBezierTo(width, 0, width, radius)
        ..lineTo(width, arm),
      Path()
        ..moveTo(0, height - arm)
        ..lineTo(0, height - radius)
        ..quadraticBezierTo(
          0,
          height,
          radius,
          height,
        )
        ..lineTo(arm, height),
      Path()
        ..moveTo(width - arm, height)
        ..lineTo(width - radius, height)
        ..quadraticBezierTo(
          width,
          height,
          width,
          height - radius,
        )
        ..lineTo(width, height - arm),
    ];
    for (final segment in segments) {
      canvas.drawPath(segment, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ScanFramePainter oldDelegate) =>
      oldDelegate.color != color;
}
