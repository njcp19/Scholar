import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/app_state.dart';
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
      amountColor: const Color(0xFF0F7B4F),
      statusChip: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFE3F6EC),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Text(
          'Received',
          style: TextStyle(
            color: Color(0xFF0F6B45),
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
      circleColor: const Color(0xFFE3F6EC),
      iconColor: const Color(0xFF0F7B4F),
      onClose: () => Navigator.maybePop(context),
      onDone: () => Navigator.maybePop(context),
    );
  }
}
