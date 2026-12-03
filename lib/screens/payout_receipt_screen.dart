import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

class PayoutReceiptScreen extends StatelessWidget {
  final AllowanceClaim claim;

  PayoutReceiptScreen({
    super.key,
    required this.claim,
  }) : assert(claim.status == ClaimStatus.received);

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppState>().user;
    final program = user?.program?.trim();
    final receivedAt = claim.claimedAt?.toLocal();
    final receivedDate = receivedAt == null
        ? null
        : DateFormat('MMM d, yyyy · h:mm a').format(receivedAt);

    return ReceiptScaffold(
      title: 'Allowance received',
      subtitle: 'It is now in your wallet balance.',
      amount: claim.amount,
      amountColor: context.colors.receiptSuccessText,
      statusChip: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: context.colors.receiptSuccessBg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          'Received',
          style: TextStyle(
            color: context.colors.successText,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      rows: [
        if (program != null && program.isNotEmpty)
          ReceiptRow(label: 'Program', value: program),
        if (claim.batchTitle.trim().isNotEmpty)
          ReceiptRow(label: 'Payout', value: claim.batchTitle.trim()),
        if (receivedDate != null)
          ReceiptRow(label: 'Date and time', value: receivedDate),
        const ReceiptRow(label: 'Confirmed with', value: 'Biometrics'),
        if (claim.id.trim().isNotEmpty)
          ReceiptRow(label: 'Reference', value: claim.id.trim()),
      ],
      footnote: 'This receipt confirms the allowance was added to your wallet.',
      circleColor: context.colors.receiptSuccessBg,
      iconColor: context.colors.receiptSuccessText,
      onClose: () => Navigator.maybePop(context),
      onDone: () => Navigator.maybePop(context),
    );
  }
}
