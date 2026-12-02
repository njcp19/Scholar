import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/receipt_layout.dart';

class CashoutReceiptScreen extends StatelessWidget {
  final Withdrawal withdrawal;

  const CashoutReceiptScreen({
    super.key,
    required this.withdrawal,
  });

  String? get _accountLastFour {
    final account = withdrawal.accountNumber.trim().replaceAll(
          RegExp(r'\s+'),
          '',
        );
    if (account.isEmpty) return null;
    return account.length <= 4
        ? account
        : account.substring(account.length - 4);
  }

  String? get _accountDetails {
    final name = withdrawal.accountName.trim();
    final lastFour = _accountLastFour;
    if (name.isEmpty) return lastFour;
    if (lastFour == null) return name;
    return '$name - $lastFour';
  }

  String get _statusLabel => withdrawal.status == WithdrawalStatus.completed
      ? 'COMPLETED'
      : withdrawal.status.label;

  Color _statusColor(BuildContext context) => switch (withdrawal.status) {
        WithdrawalStatus.completed => context.colors.successText,
        WithdrawalStatus.pending ||
        WithdrawalStatus.processing =>
          context.colors.warningText,
        WithdrawalStatus.failed ||
        WithdrawalStatus.cancelled =>
          context.colors.dangerText,
      };

  @override
  Widget build(BuildContext context) {
    final dateTime = withdrawal.processedAt ?? withdrawal.createdAt;
    return ReceiptLayout(
      heading: withdrawal.status == WithdrawalStatus.completed
          ? 'Withdraw Allowance completed'
          : 'Withdraw Allowance status',
      caption: 'Simulation - no real money was sent',
      allocationReceipt: false,
      amount: withdrawal.amount,
      shareSubject: 'Withdraw Allowance receipt',
      rows: [
        ReceiptDetailRow(
          label: 'To account',
          value: _accountDetails,
        ),
        ReceiptDetailRow(
          label: 'Date and time',
          value: DateFormat('MMM d, yyyy · h:mm a').format(dateTime.toLocal()),
        ),
        if (withdrawal.reference.trim().isNotEmpty)
          ReceiptDetailRow(
            label: 'Reference',
            value: withdrawal.reference,
          ),
        if (withdrawal.status != WithdrawalStatus.completed)
          ReceiptDetailRow(
            label: 'Status',
            statusLabel: _statusLabel,
            statusColor: _statusColor(context),
          ),
      ],
      footer: 'This receipt confirms the withdrawal was completed.',
    );
  }
}
