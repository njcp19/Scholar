import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_icons.dart';

class DestructiveConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String dismissLabel;
  final String confirmLabel;
  final String semanticsLabel;
  final IconData icon;
  final Key? dismissButtonKey;
  final Key? confirmButtonKey;

  const DestructiveConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.dismissLabel,
    required this.confirmLabel,
    required this.semanticsLabel,
    required this.icon,
    this.dismissButtonKey,
    this.confirmButtonKey,
  });

  static Future<bool?> show(
    BuildContext context, {
    required String title,
    required String message,
    required String dismissLabel,
    required String confirmLabel,
    required String semanticsLabel,
    required IconData icon,
    Key? dismissButtonKey,
    Key? confirmButtonKey,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return showDialog<bool>(
      context: context,
      barrierColor:
          isDark ? context.colors.modalScrim.withValues(alpha: .6) : null,
      builder: (_) => DestructiveConfirmDialog(
        title: title,
        message: message,
        dismissLabel: dismissLabel,
        confirmLabel: confirmLabel,
        semanticsLabel: semanticsLabel,
        icon: icon,
        dismissButtonKey: dismissButtonKey,
        confirmButtonKey: confirmButtonKey,
      ),
    );
  }

  static Future<bool?> showPayoutCancellation(
    BuildContext context, {
    required String title,
    required String message,
    required String semanticsLabel,
    required Future<bool> Function() onConfirm,
    Key? dismissButtonKey,
    Key? confirmButtonKey,
  }) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierColor: isDark
          ? colors.modalScrim.withValues(alpha: .6)
          : AppColors.light.dialogBarrier.withValues(alpha: 140 / 255),
      builder: (_) => _PayoutCancellationDialog(
        title: title,
        message: message,
        semanticsLabel: semanticsLabel,
        onConfirm: onConfirm,
        dismissButtonKey: dismissButtonKey,
        confirmButtonKey: confirmButtonKey,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Semantics(
      container: true,
      label: semanticsLabel,
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: colors.dialogShadow,
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: colors.dangerBg,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      icon,
                      size: 26,
                      color: colors.errorText,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Flexible(
                  fit: FlexFit.loose,
                  child: SingleChildScrollView(
                    child: Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      flex: 8,
                      child: SizedBox(
                        height: 52,
                        child: OutlinedButton(
                          key: dismissButtonKey,
                          onPressed: () => Navigator.pop(context, false),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: colors.receiptSecondaryFill,
                            foregroundColor: colors.primary,
                            side: BorderSide(color: colors.border),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: Text(
                            dismissLabel,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              color: colors.primary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 14,
                      child: SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          key: confirmButtonKey,
                          onPressed: () => Navigator.pop(context, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colors.dangerButtonFill,
                            foregroundColor: colors.dangerActionText,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              confirmLabel,
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                color: colors.dangerActionText,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PayoutCancellationDialog extends StatefulWidget {
  final String title;
  final String message;
  final String semanticsLabel;
  final Future<bool> Function() onConfirm;
  final Key? dismissButtonKey;
  final Key? confirmButtonKey;

  const _PayoutCancellationDialog({
    required this.title,
    required this.message,
    required this.semanticsLabel,
    required this.onConfirm,
    this.dismissButtonKey,
    this.confirmButtonKey,
  });

  @override
  State<_PayoutCancellationDialog> createState() =>
      _PayoutCancellationDialogState();
}

class _PayoutCancellationDialogState extends State<_PayoutCancellationDialog> {
  bool _loading = false;

  Future<void> _confirm() async {
    if (_loading) return;
    setState(() => _loading = true);
    late final bool result;
    try {
      result = await widget.onConfirm();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    if (mounted) Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      container: true,
      label: widget.semanticsLabel,
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 24,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 342,
            maxHeight: MediaQuery.sizeOf(context).height - 48,
          ),
          child: SingleChildScrollView(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: colors.errorBannerBg,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        AppIcons.warning,
                        color: colors.payoutCancelFill,
                        size: 26,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    widget.title,
                    style: TextStyle(
                      color: colors.receiptTextPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.message,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 14,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      key: widget.confirmButtonKey,
                      onPressed: _loading ? null : _confirm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.payoutCancelFill,
                        foregroundColor: colors.dangerActionText,
                        disabledBackgroundColor: colors.payoutCancelFill,
                        disabledForegroundColor: colors.dangerActionText,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _loading
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.dangerActionText,
                              ),
                            )
                          : Text(
                              'Cancel payout',
                              style: TextStyle(
                                color: colors.dangerActionText,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 52,
                    child: OutlinedButton(
                      key: widget.dismissButtonKey,
                      onPressed: _loading
                          ? null
                          : () => Navigator.of(context).pop(false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.primary,
                        backgroundColor: colors.receiptSecondaryFill,
                        side: BorderSide(color: colors.receiptSecondaryBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        'Keep payout',
                        style: TextStyle(
                          color: colors.primary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
