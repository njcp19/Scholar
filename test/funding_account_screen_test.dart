import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/screens/admin/funding_account_screen.dart';
import 'package:scholar_wallet/services/wallet_service.dart';
import 'package:scholar_wallet/theme/app_theme.dart';
import 'package:scholar_wallet/widgets/widgets.dart';
import 'helpers/card_layering_test_utils.dart';

class _FundingWallet implements WalletService {
  @override
  Future<FundingAccount?> getFundingAccount() async => FundingAccount(
        bankName: 'Sample Bank',
        accountName: 'Scholar Fund',
        last4: '1234',
        linkedAt: DateTime(2026, 8, 15),
      );

  @override
  Future<FundSummary> getFundSummary() async => const FundSummary(
        available: 1234567.89,
        reserved: 2000,
        disbursed: 3000,
      );

  @override
  Future<List<FundEntry>> getFundActivity({int limit = 30}) async => [
        FundEntry(
          id: 1,
          kind: FundEntryKind.topup,
          amount: 5000,
          note: 'Simulated top-up',
          createdAt: DateTime(2026, 8, 15),
        ),
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FundingAppState extends ChangeNotifier implements AppState {
  @override
  final WalletService wallet = _FundingWallet();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('allocation sheet fits a long action label at compact scale',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _FundingAppState();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.3),
            ),
            child: child!,
          ),
          home: const FundingAccountScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Allocate Funds is a simulation. No real money moves.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Allocate Funds'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '25000');
    await tester.pumpAndSettle();

    final actionLabel = find.text('Allocate PHP 25,000.00');
    expect(actionLabel, findsOneWidget);
    expect(tester.getRect(actionLabel).bottom, lessThan(640));
    expect(find.text('AMOUNT (PHP)'), findsOneWidget);
    expect(find.text('From funding account'), findsOneWidget);
    expect(find.text('Sample Bank - 1234'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('Available fund now'), findsOneWidget);
    expect(find.text('Available fund after'), findsOneWidget);
    expect(find.text('Sample Bank'), findsWidgets);
    expect(find.text('Scholar Fund - 1234'), findsOneWidget);
    expect(find.textContaining('real bank'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fund summary clips shapes and fits a large amount',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _FundingAppState();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.3),
            ),
            child: child!,
          ),
          home: const FundingAccountScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('AVAILABLE FUND'), findsOneWidget);
    final amount = find.bySemanticsLabel('PHP 1,234,567.89');
    expect(amount, findsOneWidget);
    expect(find.text('RESERVED'), findsOneWidget);
    expect(find.text('PAID OUT'), findsOneWidget);
    expect(find.text('Sample Bank'), findsOneWidget);
    expect(find.text('Scholar Fund - 1234'), findsOneWidget);
    expect(find.text('Manage'), findsOneWidget);
    expect(find.text('ACTIVITY'), findsOneWidget);
    expect(find.text('Funds allocated'), findsOneWidget);
    expect(find.text('Allocate Funds'), findsOneWidget);

    final label = find.text('AVAILABLE FUND');
    final summaryCard = find
        .ancestor(
          of: label,
          matching: find.byType(AppCard),
        )
        .first;
    final labelLeft = tester.getTopLeft(label).dx;
    expect(
      labelLeft - tester.getRect(summaryCard).left,
      closeTo(22, 1),
    );
    expect(tester.getTopLeft(amount).dx, closeTo(labelLeft, 1));

    expectNoForegroundPaint(tester, summaryCard);
    expect(tester.widget<AppCard>(summaryCard).radius, 28);

    await tester.scrollUntilVisible(find.text('ACTIVITY'), 300);
    await tester.pumpAndSettle();
    expect(find.text('Allocate Funds'), findsOneWidget);
    expect(find.textContaining('Funds allocated'), findsOneWidget);
    expect(find.textContaining('Simulated top-up'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
