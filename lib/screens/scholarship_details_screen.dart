import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/scholarship_catalog_service.dart';
import '../theme/app_theme.dart';
import '../utils/scholarship_formatters.dart';
import '../widgets/app_icons.dart';

class ScholarshipDetailsScreen extends StatelessWidget {
  final ScholarshipCatalogItem program;

  const ScholarshipDetailsScreen({
    super.key,
    required this.program,
  });

  String? get _description {
    final description = program.description?.trim();
    return description == null || description.isEmpty ? null : description;
  }

  String get _allowance {
    final amount = program.allowanceAmount;
    if (amount == null || !amount.isFinite) return 'Not set';
    return 'PHP ${NumberFormat('#,##0.00').format(amount)}';
  }

  String? get _allowanceCaption => switch (program.payoutFrequency) {
        'monthly' => 'Paid every month',
        'semester' => 'Paid every semester',
        _ => null,
      };

  String? get _supportValue {
    final fromYear = program.supportFromYear;
    final toYear = program.supportToYear;
    if (fromYear == null || toYear == null) return null;
    return '${ordinalNumber(fromYear)} to ${ordinalNumber(toYear)} year';
  }

  String? get _slotsOpen {
    final limit = program.slots;
    if (limit == null) return null;
    final remaining =
        limit <= 0 ? 0 : (limit - program.slotsTaken).clamp(0, limit).toInt();
    return '$remaining slots open';
  }

  bool get _hasSupport => _supportValue != null || _slotsOpen != null;

  String? get _supportCaption => _supportValue == null ? null : _slotsOpen;

  String get _supportDisplayValue => _supportValue ?? _slotsOpen ?? '';

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final description = _description;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 20),
          child: IconButton(
            onPressed: () => Navigator.maybePop(context),
            style: IconButton.styleFrom(
              fixedSize: const Size(44, 44),
              padding: EdgeInsets.zero,
              backgroundColor: colors.surface,
              foregroundColor: colors.textPrimary,
              shape: const CircleBorder(),
              side: BorderSide(color: colors.border),
            ),
            icon: const Icon(AppIcons.back, size: 20),
          ),
        ),
        title: Text(
          'Scholarship details',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              children: [
                _heroCard(context),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _allowanceTile(context)),
                    if (_hasSupport) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: _infoTile(
                          label: 'SUPPORT',
                          value: _supportDisplayValue,
                          caption: _supportCaption,
                          background: colors.receiptBrandBg,
                          labelColor: colors.scholarshipSupportText,
                          valueColor: colors.brandTintText,
                          captionColor: colors.scholarshipSupportText,
                        ),
                      ),
                    ],
                  ],
                ),
                if (description != null) ...[
                  const SizedBox(height: 12),
                  _aboutCard(context, description),
                ],
                const SizedBox(height: 12),
                Text(
                  'Your registration will be reviewed by the administrator. '
                  'Choosing a program does not guarantee approval.',
                  style: TextStyle(
                    color: colors.navInactive,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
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
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, program.name),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.brand,
                        foregroundColor: colors.onPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: const Text(
                        'Continue with this scholarship',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton(
                      onPressed: () => Navigator.maybePop(context),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: colors.surface,
                        foregroundColor: colors.brand,
                        side: BorderSide(color: colors.receiptSecondaryBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: const Text(
                        'Choose another',
                        style: TextStyle(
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
    );
  }

  Widget _heroCard(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.header, colors.receiptHeroEnd],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'YOU SELECTED',
            style: TextStyle(
              color: colors.onHeader.withValues(alpha: .9),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.08,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            program.name,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.onHeader,
              fontSize: 22,
              height: 1.25,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _allowanceTile(BuildContext context) {
    final colors = context.colors;
    return _infoTile(
      label: 'ALLOWANCE',
      value: _allowance,
      caption: _allowanceCaption,
      background: colors.scholarshipAllowanceBg,
      labelColor: colors.scholarshipAllowanceLabel,
      valueColor: colors.scholarshipAllowanceValue,
      captionColor: colors.scholarshipAllowanceLabel,
    );
  }

  Widget _infoTile({
    required String label,
    required String value,
    required String? caption,
    required Color background,
    required Color labelColor,
    required Color valueColor,
    required Color captionColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              color: labelColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.06,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: valueColor,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (caption != null) ...[
            const SizedBox(height: 2),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: captionColor,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _aboutCard(BuildContext context, String description) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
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
            'ABOUT THIS PROGRAM',
            style: TextStyle(
              color: colors.navInactive,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.08,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: TextStyle(
              color: colors.scholarshipDetailBody,
              fontSize: 14,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}
