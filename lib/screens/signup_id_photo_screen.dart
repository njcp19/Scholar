import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/id_photo_service.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import '../widgets/signup_error_banner.dart';
import '../widgets/signup_progress.dart';

class SignupIdPhotoScreen extends StatefulWidget {
  final Future<String?> Function(File photo) onUsePhoto;
  final bool Function()? canGoBack;
  final bool Function()? canRetake;
  final File? initialPhoto;
  final Future<XFile?> Function()? pickPhoto;

  const SignupIdPhotoScreen({
    super.key,
    required this.onUsePhoto,
    this.canGoBack,
    this.canRetake,
    this.initialPhoto,
    this.pickPhoto,
  });

  @override
  State<SignupIdPhotoScreen> createState() => _SignupIdPhotoScreenState();
}

class _SignupIdPhotoScreenState extends State<SignupIdPhotoScreen> {
  final _service = IdPhotoService();
  late File? _photo = widget.initialPhoto;
  bool _takingPhoto = false;
  bool _submitting = false;
  String? _error;

  bool get _allowBack => widget.canGoBack?.call() ?? true;
  bool get _allowRetake => widget.canRetake?.call() ?? true;

  Future<void> _takePhoto() async {
    setState(() {
      _takingPhoto = true;
      _error = null;
    });
    try {
      final photo = await (widget.pickPhoto ?? _service.pick)();
      if (mounted && photo != null) {
        setState(() => _photo = File(photo.path));
      }
    } catch (error) {
      if (mounted) {
        final details = error.toString().toLowerCase();
        setState(() {
          _error = details.contains('camera') &&
                  (details.contains('denied') || details.contains('permission'))
              ? 'Camera permission is needed to take a photo of your ID. You can allow it in Settings.'
              : 'We could not take the photo. Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _takingPhoto = false);
    }
  }

  Future<void> _usePhoto() async {
    final photo = _photo;
    if (photo == null) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final error = await widget.onUsePhoto(photo);
      if (!mounted) return;
      if (error != null) {
        setState(() => _error = error);
      } else {
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return PopScope(
      canPop: !_submitting && _allowBack,
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(
          backgroundColor: colors.background,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          leadingWidth: 70,
          leading: Padding(
            padding: const EdgeInsets.only(left: 20),
            child: IconButton(
              onPressed: _submitting || !_allowBack
                  ? null
                  : () => Navigator.pop(context, false),
              tooltip: 'Back',
              style: IconButton.styleFrom(
                backgroundColor: colors.surface,
                side: BorderSide(color: colors.border),
                shape: const CircleBorder(),
              ),
              icon: Icon(Icons.arrow_back, color: colors.receiptTextPrimary),
            ),
          ),
          title: Text(
            'Create account',
            style: TextStyle(
              color: colors.receiptTextPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                children: [
                  const SignupProgress(step: 4, label: 'Photo of your ID'),
                  const SizedBox(height: 26),
                  Text(
                    'Take a photo of your ID',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Use a valid ID with your name and photo. The administrator uses it to verify who you are.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.textBody,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _photoFrame(),
                  if (_photo == null) ...[
                    const SizedBox(height: 16),
                    _tipsCard(),
                    const SizedBox(height: 14),
                    _acceptedIds(),
                    const SizedBox(height: 14),
                    Text(
                      'Only the administrator can see your ID. It is never shown to other scholars.',
                      style: TextStyle(
                        color: colors.receiptTextSecondary,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 16),
                    _photoReviewCard(),
                    const SizedBox(height: 12),
                    _warningCard(),
                  ],
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_error != null) ...[
                      SignupErrorBanner(_error!),
                      const SizedBox(height: 12),
                    ],
                    if (_photo == null)
                      PrimaryButton(
                        label: 'Take photo of ID',
                        backgroundColor: colors.brand,
                        foregroundColor: colors.onPrimary,
                        minHeight: 56,
                        borderRadius: 18,
                        fontSize: 16,
                        loading: _takingPhoto,
                        onPressed: _takingPhoto ? null : _takePhoto,
                      )
                    else ...[
                      PrimaryButton(
                        label: 'Use this photo',
                        backgroundColor: colors.brand,
                        foregroundColor: colors.onPrimary,
                        minHeight: 56,
                        borderRadius: 18,
                        fontSize: 16,
                        loading: _submitting,
                        onPressed:
                            _submitting || _takingPhoto ? null : _usePhoto,
                      ),
                      const SizedBox(height: 10),
                      SecondaryButton(
                        label: 'Retake',
                        foregroundColor: colors.brand,
                        borderColor: colors.receiptSecondaryBorder,
                        minHeight: 52,
                        borderRadius: 18,
                        loading: _takingPhoto,
                        onPressed: _submitting || _takingPhoto || !_allowRetake
                            ? null
                            : _takePhoto,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _photoFrame() {
    final colors = context.colors;
    final photo = _photo;
    if (photo != null) {
      return Container(
        height: 200,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: colors.background,
          border: Border.all(color: colors.successText, width: 2),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.file(
              photo,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Center(
                child: Icon(
                  Icons.image_not_supported_outlined,
                  size: 48,
                  color: colors.receiptTextSecondary,
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: colors.receiptSuccessBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Photo ready',
                  style: TextStyle(
                    color: colors.successText,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      height: 200,
      child: CustomPaint(
        foregroundPainter: _DashedFramePainter(colors.brand),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.brandTint,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Stack(
            children: [
              Positioned(
                top: 10,
                left: 10,
                child: _FrameCorner(color: colors.brand, topLeft: true),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: _FrameCorner(color: colors.brand, topRight: true),
              ),
              Positioned(
                bottom: 10,
                left: 10,
                child: _FrameCorner(color: colors.brand, bottomLeft: true),
              ),
              Positioned(
                bottom: 10,
                right: 10,
                child: _FrameCorner(color: colors.brand, bottomRight: true),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.badge_outlined,
                      size: 64,
                      color: colors.brand,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Fit the front of your ID inside the frame',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.brandTintText,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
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

  Widget _tipsCard() {
    final colors = context.colors;
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.border),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Text(
          'Place the ID flat on a dark surface.\n'
          'All four corners and the text must be readable.\n'
          'No glare, blur or fingers over the details.',
          style: TextStyle(
            color: colors.textBody,
            fontSize: 14,
            height: 1.6,
          ),
        ),
      );
  }

  Widget _acceptedIds() {
    final colors = context.colors;
    return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          'School ID',
          'National ID',
          "Driver's license",
          'Passport',
          'Other government ID',
        ].map((label) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(color: colors.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: colors.textBody,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          );
        }).toList(),
      );
  }

  Widget _photoReviewCard() {
    final colors = context.colors;
    return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.border),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Check your photo',
              style: TextStyle(
                color: colors.receiptTextPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Can you read your name and ID number?\n'
              'Are all four corners visible and not blurry?',
              style: TextStyle(
                color: colors.textBody,
                fontSize: 14,
                height: 1.6,
              ),
            ),
          ],
        ),
      );
  }

  Widget _warningCard() {
    final colors = context.colors;
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: colors.warningBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          'If the text is hard to read, retake it. A blurry ID can delay your approval.',
          style: TextStyle(
            color: colors.warningText,
            fontSize: 14,
            height: 1.5,
          ),
        ),
      );
  }
}

class _FrameCorner extends StatelessWidget {
  final Color color;
  final bool topLeft;
  final bool topRight;
  final bool bottomLeft;
  final bool bottomRight;

  const _FrameCorner({
    required this.color,
    this.topLeft = false,
    this.topRight = false,
    this.bottomLeft = false,
    this.bottomRight = false,
  });

  @override
  Widget build(BuildContext context) {
    final side = BorderSide(color: color, width: 4);
    return SizedBox(
      width: 26,
      height: 26,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: topLeft || topRight ? side : BorderSide.none,
            right: topRight || bottomRight ? side : BorderSide.none,
            bottom: bottomLeft || bottomRight ? side : BorderSide.none,
            left: topLeft || bottomLeft ? side : BorderSide.none,
          ),
        ),
      ),
    );
  }
}

class _DashedFramePainter extends CustomPainter {
  final Color color;

  const _DashedFramePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(18),
        ),
      );
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = (distance + 8).clamp(0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + 5;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedFramePainter oldDelegate) => false;
}
