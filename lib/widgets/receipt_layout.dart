import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../theme/app_theme.dart';
import 'app_icons.dart';
import 'widgets.dart';

class ReceiptDetailRow {
  final String label;
  final String? value;
  final String? statusLabel;
  final Color? statusColor;
  final Color? statusBackgroundColor;

  const ReceiptDetailRow({
    required this.label,
    this.value,
    this.statusLabel,
    this.statusColor,
    this.statusBackgroundColor,
  });

  bool get isVisible =>
      (value?.trim().isNotEmpty ?? false) ||
      (statusLabel?.trim().isNotEmpty ?? false);

  String get shareValue =>
      statusLabel?.trim().isNotEmpty == true ? statusLabel! : value!;
}

class ReceiptHeroCard extends StatelessWidget {
  final String heading;
  final double amount;
  final String? dateLabel;
  final Widget? leading;
  final Widget? supportingContent;

  const ReceiptHeroCard({
    super.key,
    required this.heading,
    required this.amount,
    this.dateLabel,
    this.leading,
    this.supportingContent,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final mutedHeroText = colors.onHeader.withValues(alpha: .84);
    return AppCard(
      radius: 28,
      shadow: true,
      clipBehavior: Clip.hardEdge,
      borderColor: Colors.transparent,
      borderWidth: 0,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [colors.header, colors.receiptHeroEnd],
      ),
      child: Stack(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              leading ??
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: colors.onHeader.withValues(alpha: .18),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: colors.success,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        AppIcons.check,
                        color: colors.onHeader,
                        size: 28,
                      ),
                    ),
                  ),
              const SizedBox(height: 10),
              Text(
                heading,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: mutedHeroText,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              HeroAmountText(
                prefix: 'PHP ',
                amount: fmtPhp(amount),
                color: colors.onHeader,
                alignment: Alignment.center,
                letterSpacing: -1,
              ),
              if (dateLabel != null) ...[
                const SizedBox(height: 8),
                Text(
                  dateLabel!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: mutedHeroText,
                    fontSize: 12.5,
                  ),
                ),
              ],
              if (supportingContent != null) ...[
                const SizedBox(height: 12),
                supportingContent!,
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class ReceiptLayout extends StatelessWidget {
  final String heading;
  final String caption;
  final bool allocationReceipt;
  final double amount;
  final List<ReceiptDetailRow> rows;
  final String? note;
  final String footer;
  final String shareSubject;

  const ReceiptLayout({
    super.key,
    required this.heading,
    required this.caption,
    required this.allocationReceipt,
    required this.amount,
    required this.rows,
    this.note,
    required this.footer,
    this.shareSubject = 'Scholar Wallet receipt',
  });

  List<ReceiptDetailRow> get _visibleRows =>
      rows.where((row) => row.isVisible).toList(growable: false);

  String get _shareText => [
        heading,
        'PHP ${fmtPhp(amount)}',
        for (final row in _visibleRows) '${row.label}: ${row.shareValue}',
        if (note != null) note!,
        footer,
      ].join('\n');

  Future<void> _share(BuildContext context) async {
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          text: _shareText,
          subject: shareSubject,
        ),
      );
      if (result.status == ShareResultStatus.unavailable && context.mounted) {
        showMsg(context, 'Could not share the receipt on this device.',
            error: true);
      }
    } catch (_) {
      if (context.mounted) {
        showMsg(context, 'Could not share the receipt. Please try again.',
            error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ReceiptScaffold(
      title: heading,
      subtitle: caption,
      amount: amount,
      amountColor: allocationReceipt
          ? colors.receiptSuccessText
          : colors.receiptTextPrimary,
      rows: [
        for (final row in _visibleRows)
          ReceiptRow(
            label: row.label,
            value: row.shareValue,
            valueColor: row.statusLabel?.trim().isNotEmpty == true
                ? row.statusColor
                : null,
          ),
      ],
      footnote: footer,
      circleColor:
          allocationReceipt ? colors.receiptSuccessBg : colors.receiptBrandBg,
      iconColor: allocationReceipt ? colors.receiptSuccessText : colors.primary,
      icon: allocationReceipt ? AppIcons.check : Icons.arrow_upward_rounded,
      onClose: () {
        Navigator.maybePop(context);
      },
      onDone: () {
        Navigator.pop(context);
      },
      onShare: () {
        _share(context);
      },
    );
  }
}
