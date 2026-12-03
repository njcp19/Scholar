import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icons.dart';
import '../widgets/widgets.dart';

/// Displays the database amount before the device biometric prompt.
/// This confirms allowance receipt only. Getting cash is the separate Cash Out feature.
class PayoutConfirmationScreen extends StatelessWidget {
  final AllowanceClaim claim;

  const PayoutConfirmationScreen({super.key, required this.claim});

  Widget _topBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
      child: SizedBox(
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 44),
              child: Text(
                'Confirm payout',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Material(
                color: context.colors.surface,
                shape: CircleBorder(
                  side: BorderSide(color: context.colors.border),
                ),
                child: IconButton(
                  onPressed: () => Navigator.maybePop(context),
                  tooltip: 'Back',
                  constraints:
                      const BoxConstraints.tightFor(width: 44, height: 44),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    AppIcons.back,
                    color: context.colors.textPrimary,
                    size: 20,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _amountCard(
    BuildContext context,
    String amount,
    String? scholarshipName,
  ) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.balanceHeroStart, colors.balanceHeroEnd],
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        children: [
          const Text(
            'YOU WILL RECEIVE',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.goldHeroText,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: .96,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Semantics(
                container: true,
                label: 'Amount to receive, PHP $amount',
                excludeSemantics: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    const Text(
                      'PHP',
                      style: TextStyle(
                        color: AppColors.goldHeroText,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      amount,
                      style: const TextStyle(
                        color: AppColors.goldHeroText,
                        fontSize: 38,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (scholarshipName != null && scholarshipName.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              scholarshipName,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.goldHeroText,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailsCard(BuildContext context) {
    return AppCard(
      radius: 22,
      shadow: false,
      backgroundColor: context.colors.surface,
      borderColor: context.colors.border,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          _PayoutDetailRow(label: 'Payout', value: claim.batchTitle),
          Divider(height: 1, thickness: 1, color: context.colors.divider),
          const _PayoutDetailRow(
            label: 'Scanned from',
            value: "Administrator's QR",
          ),
        ],
      ),
    );
  }

  Widget _pinnedActions(BuildContext context) {
    return Positioned(
      left: 20,
      right: 20,
      bottom: 0,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.colors.primary,
                    foregroundColor: context.colors.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Confirm with biometrics',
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
                  onPressed: () => Navigator.pop(context, false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.colors.secondaryButtonText,
                    backgroundColor: context.colors.surface,
                    side: BorderSide(color: context.colors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: context.colors.secondaryButtonText,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final scholarshipName =
        context.watch<AppState?>()?.user?.scholarshipName.trim();

    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                _topBar(context),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 180),
                    children: [
                      _amountCard(
                        context,
                        fmtPhp(claim.amount),
                        scholarshipName,
                      ),
                      const SizedBox(height: 14),
                      _detailsCard(context),
                      const SizedBox(height: 36),
                      Center(
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            color: context.colors.brandTint,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            AppIcons.fingerprint,
                            color: context.colors.brand,
                            size: 52,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Text(
                          'Use your fingerprint or face to confirm that you are the one receiving this allowance.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: context.colors.textSecondary,
                            fontSize: 14,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _pinnedActions(context),
          ],
        ),
      ),
    );
  }
}

class _PayoutDetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _PayoutDetailRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.colors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
