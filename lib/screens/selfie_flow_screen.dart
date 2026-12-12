import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../widgets/app_icons.dart';
import '../widgets/signup_progress.dart';
import '../widgets/widgets.dart';
import '../services/selfie_service.dart';

String selfieFriendlyErrorMessage(Object error) {
  if (error is PlatformException) {
    final code = error.code.toLowerCase();
    if (code.contains('camera') &&
        (code.contains('denied') || code.contains('permission'))) {
      return 'Camera permission is needed to take your selfie. You can allow it in Settings.';
    }
  }

  final details = error.toString().toUpperCase();
  if (details.contains('SELFIE_ALREADY_SUBMITTED')) {
    return 'Your selfie was already submitted.';
  }
  if (details.contains('SCHOLAR_NOT_ELIGIBLE')) {
    return "This account can't submit a selfie right now.";
  }
  if (details.contains('BAD_PATH') || details.contains('FILE_MISSING')) {
    return "The upload didn't finish. Please try again.";
  }
  if (details.contains('SELFIE_REQUIRED')) {
    return 'A selfie is required before approval.';
  }
  if (details.contains('NO_SELFIE_YET')) {
    return 'This scholar has not submitted a selfie yet.';
  }
  return 'Something went wrong. Please try again.';
}

class SelfieIntroScreen extends StatefulWidget {
  final Future<void> Function() onSubmitted;

  const SelfieIntroScreen({super.key, required this.onSubmitted});

  @override
  State<SelfieIntroScreen> createState() => _SelfieIntroScreenState();
}

class _SelfieIntroScreenState extends State<SelfieIntroScreen> {
  final _service = SelfieService();
  bool _openingCamera = false;

  Future<void> _takeSelfie() async {
    setState(() => _openingCamera = true);
    try {
      final photo = await _service.pick();
      if (!mounted || photo == null) return;
      final submitted = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => SelfieReviewScreen(photo: File(photo.path)),
        ),
      );
      if (submitted != true || !mounted) return;
      try {
        await widget.onSubmitted();
      } catch (_) {
        if (mounted) {
          showMsg(context, 'Something went wrong. Please try again.',
              error: true);
        }
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        showMsg(context, selfieFriendlyErrorMessage(error), error: true);
      }
    } finally {
      if (mounted) setState(() => _openingCamera = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: _SelfieWizardAppBar(onBack: () => Navigator.pop(context)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              children: [
                const SignupProgress(step: 5, label: 'Take a selfie'),
                const SizedBox(height: 26),
                Column(
                  children: [
                    Text(
                      'Take a clear selfie',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'This becomes your profile picture and helps the '
                      'administrator verify you.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.textBody,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const _SelfieGuideCard(),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border.all(color: colors.border),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Text(
                    'Face the camera in good light.\n'
                    'No sunglasses, mask or hat.\n'
                    'Only you in the photo.',
                    style: TextStyle(
                      color: colors.textBody,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.warningBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'You can take this only once. To retake it later, ask the administrator.',
                    style: TextStyle(
                      color: colors.warningText,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              child: PrimaryButton(
                label: 'Take selfie',
                minHeight: 56,
                borderRadius: 18,
                fontSize: 16,
                loading: _openingCamera,
                onPressed: _openingCamera ? null : _takeSelfie,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SelfieReviewScreen extends StatefulWidget {
  final File photo;

  const SelfieReviewScreen({super.key, required this.photo});

  @override
  State<SelfieReviewScreen> createState() => _SelfieReviewScreenState();
}

class _SelfieReviewScreenState extends State<SelfieReviewScreen> {
  final _service = SelfieService();
  late File _photo = widget.photo;
  bool _submitting = false;
  bool _retaking = false;

  Future<void> _retake() async {
    setState(() => _retaking = true);
    try {
      final photo = await _service.pick();
      if (mounted && photo != null) {
        setState(() => _photo = File(photo.path));
      }
    } catch (error) {
      if (mounted) {
        showMsg(context, selfieFriendlyErrorMessage(error), error: true);
      }
    } finally {
      if (mounted) setState(() => _retaking = false);
    }
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      await _service.upload(_photo);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        showMsg(context, selfieFriendlyErrorMessage(error), error: true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: _SelfieWizardAppBar(onBack: () => Navigator.pop(context)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const SignupProgress(step: 5, label: 'Take a selfie'),
            const SizedBox(height: 28),
            Text(
              'Review your selfie',
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 30,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Check that your face is clear and fully visible.',
              style: TextStyle(
                color: colors.textBody,
                fontSize: 14,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            CustomPaint(
              foregroundPainter: _DashedCirclePainter(colors.brand),
              child: Container(
                width: 240,
                height: 240,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: colors.brandTint,
                  shape: BoxShape.circle,
                ),
                child: ClipOval(
                  child: Image.file(
                    _photo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Center(
                      child: Icon(
                        AppIcons.user,
                        color: colors.brand,
                        size: 96,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppCard(
              radius: 20,
              padding: const EdgeInsets.all(14),
              backgroundColor: colors.warningBg,
              borderColor: colors.warningBorder,
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colors.avatarTint,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      AppIcons.warning,
                      color: colors.warningText,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Used to verify your registration and shown as your profile picture. Only you and an administrator can see it. You can submit your selfie once. If it is not clear, retake it now.',
                      style: TextStyle(
                        color: colors.goldTintText,
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: 'Submit selfie',
              icon: AppIcons.check,
              minHeight: 56,
              borderRadius: 18,
              shadow: true,
              loading: _submitting,
              onPressed: _submitting || _retaking ? null : _submit,
            ),
            const SizedBox(height: 10),
            SecondaryButton(
              label: 'Retake',
              icon: Icons.camera_alt_outlined,
              foregroundColor: colors.brand,
              iconColor: colors.brand,
              minHeight: 52,
              borderRadius: 18,
              loading: _retaking,
              onPressed: _submitting || _retaking ? null : _retake,
            ),
          ],
        ),
      ),
    );
  }
}

class SelfiePlaceholder extends StatelessWidget {
  const SelfiePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: colors.brandTint,
        border: Border.all(color: colors.brand.withValues(alpha: .4), width: 2),
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: Alignment.center,
      child: Icon(
        AppIcons.user,
        color: colors.brand.withValues(alpha: .5),
        size: 38,
      ),
    );
  }
}

class SelfieFullScreenViewer extends StatelessWidget {
  final String signedUrl;

  const SelfieFullScreenViewer({super.key, required this.signedUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.mediaViewerBackground,
      appBar: AppBar(
        backgroundColor: AppColors.mediaViewerBackground,
        foregroundColor: AppColors.mediaViewerControls,
        leading: IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(AppIcons.close),
        ),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: .8,
          maxScale: 4,
          child: Image.network(
            signedUrl,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Text(
              'Could not load this selfie.',
              style: TextStyle(color: AppColors.mediaViewerControls),
            ),
          ),
        ),
      ),
    );
  }
}

class _SelfieWizardAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  final VoidCallback onBack;

  const _SelfieWizardAppBar({required this.onBack});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AppBar(
      backgroundColor: colors.background,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      leadingWidth: 70,
      leading: Padding(
        padding: const EdgeInsets.only(left: 20),
        child: IconButton(
          onPressed: onBack,
          tooltip: 'Back',
          style: IconButton.styleFrom(
            fixedSize: const Size.square(44),
            padding: EdgeInsets.zero,
            backgroundColor: colors.surface,
            side: BorderSide(color: colors.border),
            shape: const CircleBorder(),
          ),
          icon: Icon(AppIcons.back, color: colors.textPrimary),
        ),
      ),
      title: Text(
        'Create account',
        style: TextStyle(
          color: colors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      actions: const [SizedBox(width: 70)],
    );
  }
}

class _SelfieGuideCard extends StatelessWidget {
  const _SelfieGuideCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: CustomPaint(
        foregroundPainter: _DashedCirclePainter(colors.brand),
        child: Container(
          key: const Key('selfie_oval'),
          width: 240,
          height: 240,
          decoration: BoxDecoration(
            color: colors.brandTint,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const KeyedSubtree(
            key: Key('selfie_shoulders'),
            child: KeyedSubtree(
              key: Key('selfie_head'),
              child: Icon(
                AppIcons.user,
                size: 96,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  final Color color;

  const _DashedCirclePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final path = Path()..addOval(Offset.zero & size);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = (distance + 10).clamp(0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + 6;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color;
}
