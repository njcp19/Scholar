import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/screens/payout_received_screen.dart';
import 'package:scholar_wallet/theme/app_theme.dart';

void main() {
  testWidgets('success receipt uses the allowance receipt layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final claim = AllowanceClaim(
      id: 'payout-1',
      batchId: 'batch-1',
      batchTitle: 'Allowance',
      scholarId: 'scholar-1',
      scholarName: 'Alex Scholar',
      amount: 6000,
      token: 'token',
      status: ClaimStatus.received,
      claimedAt: DateTime(2026, 11, 20, 9, 15),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.3),
          ),
          child: child!,
        ),
        home: PayoutReceivedScreen(
          claim: claim,
          receivedAmount: 6000,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Receipt'), findsOneWidget);
    expect(find.text('Allowance received'), findsOneWidget);
    expect(find.text('It is now in your wallet balance.'), findsOneWidget);
    expect(find.text('AMOUNT'), findsOneWidget);
    expect(find.text('Received'), findsOneWidget);
    expect(find.text('Payout'), findsOneWidget);
    expect(find.text('Date and time'), findsOneWidget);
    expect(find.text('Confirmed with'), findsOneWidget);
    expect(find.text('Biometrics'), findsOneWidget);
    expect(find.text('Reference'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('View transactions'), findsOneWidget);
    expect(find.bySemanticsLabel('PHP 6,000.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
