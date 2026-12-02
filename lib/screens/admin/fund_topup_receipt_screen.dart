import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../widgets/receipt_layout.dart';
import '../../widgets/widgets.dart';

class FundTopUpReceiptData {
  final double amount;
  final String fundingAccountLast4;
  final DateTime dateTime;
  final String? entryNumber;
  final double? newAvailableFund;

  const FundTopUpReceiptData({
    required this.amount,
    required this.fundingAccountLast4,
    required this.dateTime,
    this.entryNumber,
    this.newAvailableFund,
  });
}

class FundTopUpReceiptScreen extends StatelessWidget {
  final FundTopUpReceiptData data;

  const FundTopUpReceiptScreen({
    super.key,
    required this.data,
  });

  String? get _entryNumber {
    final value = data.entryNumber?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  @override
  Widget build(BuildContext context) {
    return ReceiptLayout(
      heading: 'Funds allocated',
      caption: 'Simulation - no real money moved',
      allocationReceipt: true,
      amount: data.amount,
      shareSubject: 'Allocate Funds receipt',
      rows: [
        ReceiptDetailRow(
          label: 'Funding account',
          value: '•••• ${data.fundingAccountLast4}',
        ),
        if (data.newAvailableFund != null)
          ReceiptDetailRow(
            label: 'Available fund after',
            value: 'PHP ${fmtPhp(data.newAvailableFund!)}',
          ),
        ReceiptDetailRow(
          label: 'Date and time',
          value: DateFormat('MMM d, yyyy · h:mm a')
              .format(data.dateTime.toLocal()),
        ),
        if (_entryNumber != null)
          ReceiptDetailRow(
            label: 'Reference',
            value: '#$_entryNumber',
          ),
      ],
      footer: 'This receipt confirms the funds were added to the payout fund.',
    );
  }
}
