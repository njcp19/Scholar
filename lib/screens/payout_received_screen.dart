import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/shell_tab_controller.dart';
import '../widgets/widgets.dart';
import 'history_screen.dart';

class PayoutReceivedScreen extends StatefulWidget {
  final AllowanceClaim claim;
  final double receivedAmount;
  final ShellTabController? shellController;

  const PayoutReceivedScreen({
    super.key,
    required this.claim,
    required this.receivedAmount,
    this.shellController,
  });

  @override
  State<PayoutReceivedScreen> createState() => _PayoutReceivedScreenState();
}

class _PayoutReceivedScreenState extends State<PayoutReceivedScreen> {
  bool _allowPop = false;
  bool _returningHome = false;

  void _backToHome() {
    if (_returningHome || !mounted) return;
    _returningHome = true;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.popUntil(context, (route) => route.isFirst);
        widget.shellController?.select(0);
      }
    });
  }

  void _returnToTransactions() {
    if (_returningHome || !mounted) return;
    _returningHome = true;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.popUntil(context, (route) => route.isFirst);
        widget.shellController?.select(1);
      }
    });
  }

  void _viewTransactions() {
    final controller = widget.shellController;
    if (controller != null) {
      _returnToTransactions();
      return;
    }
    Navigator.pushAndRemoveUntil<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const HistoryScreen()),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppState?>()?.user;
    final program = user?.program?.trim();
    final claimedAt = widget.claim.claimedAt?.toLocal();
    final receivedDate = claimedAt == null
        ? null
        : DateFormat('MMM d, yyyy · h:mm a').format(claimedAt);

    return PopScope<Object?>(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _backToHome();
      },
      child: ReceiptScaffold(
        title: 'Allowance received',
        subtitle: 'It is now in your wallet balance.',
        amount: widget.receivedAmount,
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
          if (widget.claim.batchTitle.trim().isNotEmpty)
            ReceiptRow(label: 'Payout', value: widget.claim.batchTitle.trim()),
          if (receivedDate != null)
            ReceiptRow(label: 'Date and time', value: receivedDate),
          const ReceiptRow(label: 'Confirmed with', value: 'Biometrics'),
          if (widget.claim.id.trim().isNotEmpty)
            ReceiptRow(label: 'Reference', value: widget.claim.id.trim()),
        ],
        footnote:
            'This receipt confirms the allowance was added to your wallet.',
        circleColor: context.colors.receiptSuccessBg,
        iconColor: context.colors.receiptSuccessText,
        onClose: _backToHome,
        onDone: _backToHome,
        secondaryActionLabel: 'View transactions',
        onSecondaryAction: _viewTransactions,
      ),
    );
  }
}
