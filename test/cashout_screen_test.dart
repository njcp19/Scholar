import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/screens/cashout_screen.dart';
import 'package:scholar_wallet/services/wallet_service.dart';
import 'package:scholar_wallet/theme/app_theme.dart';

class _CashoutWallet implements WalletService {
  @override
  Future<List<LinkedAccount>> getLinkedAccounts(String scholarId) async => [
        LinkedAccount(
          id: 1,
          provider: PayoutProvider.maya,
          bankName: '',
          accountName: 'Alex Scholar',
          accountNumber: '123456789012',
        ),
      ];

  @override
  Future<List<Withdrawal>> getMyWithdrawals(
    String scholarId, {
    int limit = 50,
  }) async =>
      [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CashoutAppState extends ChangeNotifier implements AppState {
  @override
  final WalletService wallet = _CashoutWallet();

  @override
  AppUser? user = AppUser(
    id: 'cashout-test-scholar',
    fullName: 'Alex Scholar',
    email: 'scholar@example.test',
    verificationStatus: VerificationStatus.approved,
    isActive: true,
  );

  @override
  double balance = 1234567.89;

  @override
  Future<void> refreshBalance() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Cash Out layout fits a compact viewport at enlarged text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _CashoutAppState();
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
          home: const CashoutScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Withdraw Allowance'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('real bank'), findsNothing);
    expect(
      find.text('This is a simulation. No real money is sent.'),
      findsOneWidget,
    );
    expect(find.text('AVAILABLE BALANCE'), findsOneWidget);
    expect(find.text('1,234,567.89'), findsOneWidget);
    expect(find.bySemanticsLabel('PHP 1,234,567.89'), findsOneWidget);
    expect(find.text('Alex Scholar - 9012'), findsOneWidget);
    expect(find.text('To linked account'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    final card = find.byType(CashoutBalanceHeroCard);
    final label = find.text('AVAILABLE BALANCE');
    expect(
      (tester.getRect(label).center.dx - tester.getRect(card).center.dx).abs(),
      lessThan(1),
    );

    final amount = tester.widget<Text>(find.text('1,234,567.89'));
    expect(amount.style?.fontSize, 32);

    final fiveHundredChip = find.widgetWithText(OutlinedButton, '500');
    await tester.ensureVisible(fiveHundredChip);
    await tester.tap(fiveHundredChip);
    await tester.pumpAndSettle();
    expect(find.text('Withdraw PHP 500.00'), findsOneWidget);
    final actionButton = find.ancestor(
      of: find.text('Withdraw PHP 500.00'),
      matching: find.byType(ElevatedButton),
    );
    expect(tester.getRect(actionButton).bottom, lessThan(640));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cash Out keeps amount and pinned action above the keyboard',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetViewInsets);

    final state = _CashoutAppState();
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
          home: const CashoutScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final amountField = find.byType(TextField);
    await tester.ensureVisible(amountField);
    await tester.pumpAndSettle();
    final action = find.ancestor(
      of: find.text('Withdraw Allowance'),
      matching: find.byType(ElevatedButton),
    );
    expect(tester.getRect(amountField).bottom, lessThanOrEqualTo(544));
    expect(tester.getRect(action).bottom, lessThanOrEqualTo(544));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Review withdrawal sheet shows amount and account details',
      (tester) async {
    final state = _CashoutAppState();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const CashoutScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, '500'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Withdraw PHP 500.00'));
    await tester.pumpAndSettle();

    expect(find.text('Review withdrawal'), findsOneWidget);
    expect(find.text('YOU ARE WITHDRAWING'), findsOneWidget);
    expect(find.text('PHP'), findsNWidgets(2));
    expect(find.text('500.00'), findsNWidgets(2));
    expect(find.text('To'), findsOneWidget);
    expect(find.text('Maya •••• 9012'), findsOneWidget);
    expect(find.text('Account name'), findsOneWidget);
    expect(find.text('Alex Scholar'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
    expect(find.text('Confirm'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
