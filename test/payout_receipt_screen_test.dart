import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/screens/payout_receipt_screen.dart';
import 'package:scholar_wallet/theme/app_theme.dart';

class _TestAppState extends ChangeNotifier implements AppState {
  _TestAppState(this.user);

  @override
  AppUser? user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('received payout uses the allowance receipt layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _TestAppState(
      AppUser(
        id: 'scholar-1',
        fullName: 'Alex Scholar',
        email: 'alex@example.edu',
      ),
    );
    addTearDown(state.dispose);
    final claim = AllowanceClaim(
      id: 'payout-1',
      batchId: 'batch-1',
      batchTitle: 'Allowance',
      scholarId: 'scholar-1',
      scholarName: 'Alex Scholar',
      amount: 6000,
      token: 'token',
      status: ClaimStatus.received,
    );

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: theme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.3),
              ),
              child: child!,
            ),
            home: PayoutReceiptScreen(claim: claim),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Receipt'), findsOneWidget);
      expect(find.text('Allowance received'), findsOneWidget);
      expect(find.text('It is now in your wallet balance.'), findsOneWidget);
      expect(find.text('AMOUNT'), findsOneWidget);
      expect(find.bySemanticsLabel('PHP 6,000.00'), findsOneWidget);
      expect(find.text('Received'), findsOneWidget);
      expect(find.text('Payout'), findsOneWidget);
      expect(find.text('Allowance'), findsOneWidget);
      expect(find.text('Confirmed with'), findsOneWidget);
      expect(find.text('Biometrics'), findsOneWidget);
      expect(find.text('Reference'), findsOneWidget);
      expect(find.text('payout-1'), findsOneWidget);
      expect(find.text('Date and time'), findsNothing);
      expect(find.text('Student ID'), findsNothing);
      expect(find.text('Scholar'), findsNothing);
      expect(find.text('Program'), findsNothing);
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Save receipt'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Done closes the receipt route', (tester) async {
    final state = _TestAppState(
      AppUser(
        id: 'scholar-1',
        fullName: 'Alex Scholar',
        email: 'alex@example.edu',
      ),
    );
    addTearDown(state.dispose);
    final claim = AllowanceClaim(
      id: 'payout-1',
      batchId: 'batch-1',
      batchTitle: 'Allowance',
      scholarId: 'scholar-1',
      scholarName: 'Alex Scholar',
      amount: 6000,
      token: 'token',
      status: ClaimStatus.received,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PayoutReceiptScreen(claim: claim),
                  ),
                ),
                child: const Text('Open payout'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open payout'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Open payout'), findsOneWidget);

    await tester.tap(find.text('Open payout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('Open payout'), findsOneWidget);
    expect(find.text('Receipt'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('receipt includes available program and claimed date',
      (tester) async {
    final state = _TestAppState(
      AppUser(
        id: 'scholar-1',
        fullName: 'Alex Scholar',
        email: 'alex@example.edu',
        program: 'Pantawid University Program',
      ),
    );
    addTearDown(state.dispose);
    final claim = AllowanceClaim(
      id: 'payout-1',
      batchId: 'batch-1',
      batchTitle: 'Allowance - 2026',
      scholarId: 'scholar-1',
      scholarName: 'Alex Scholar',
      amount: 1500,
      token: 'token',
      status: ClaimStatus.received,
      claimedAt: DateTime(2026, 11, 20, 9, 15),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: PayoutReceiptScreen(claim: claim),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Pantawid University Program'), findsOneWidget);
    expect(find.text('Allowance - 2026'), findsOneWidget);
    expect(find.text('Date and time'), findsOneWidget);
    expect(find.textContaining('Nov 20, 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
