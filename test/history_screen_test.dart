import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/screens/history_screen.dart';
import 'package:scholar_wallet/services/wallet_service.dart';
import 'package:scholar_wallet/theme/app_theme.dart';

void main() {
  testWidgets('transaction filters show only the selected type',
      (tester) async {
    final wallet = _HistoryWallet(_sampleTransactions());
    final state = _HistoryAppState(wallet);
    addTearDown(state.dispose);

    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();

    expect(wallet.requestedLimit, 200);
    expect(find.text('Allowance received'), findsNWidgets(2));
    expect(find.text('Withdraw Allowance'), findsNWidgets(2));
    expect(find.text('LOADED RECEIVED'), findsOneWidget);
    expect(find.text('LOADED WITHDRAWN'), findsOneWidget);
    expect(find.text('+ PHP 3,000.00'), findsOneWidget);
    expect(find.text('- PHP 1,500.00'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Received'));
    await tester.pumpAndSettle();
    expect(find.text('Allowance received'), findsNWidgets(2));
    expect(find.text('Withdraw Allowance'), findsNothing);
    expect(find.text('PAYOUTS LOADED'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Withdraw'));
    await tester.pumpAndSettle();
    expect(find.text('Allowance received'), findsNothing);
    expect(find.text('Withdraw Allowance'), findsNWidgets(2));
    expect(find.text('WITHDRAWALS LOADED'), findsOneWidget);
  });

  testWidgets('transactions are grouped under their creation month',
      (tester) async {
    final state = _HistoryAppState(_HistoryWallet(_sampleTransactions()));
    addTearDown(state.dispose);

    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();

    final novemberY = tester.getTopLeft(find.text('NOVEMBER 2026')).dy;
    final octoberY = tester.getTopLeft(find.text('OCTOBER 2026')).dy;
    final receivedRows = find.text('Allowance received');
    final novemberReceivedY = tester.getTopLeft(receivedRows.first).dy;
    final octoberReceivedY = tester.getTopLeft(receivedRows.last).dy;

    expect(novemberY, lessThan(novemberReceivedY));
    expect(novemberReceivedY, lessThan(octoberY));
    expect(octoberY, lessThan(octoberReceivedY));
  });

  testWidgets('transaction amounts use the correct signs and colors',
      (tester) async {
    final state = _HistoryAppState(_HistoryWallet(_sampleTransactions()));
    addTearDown(state.dispose);

    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();

    final receivedAmount = tester.widget<Text>(
      find.text('+ PHP 1,500.00').first,
    );
    expect(receivedAmount.style?.color, const Color(0xFF0F7B4F));

    final withdrawAmount = tester.widget<Text>(
      find.text('- PHP 500.00').first,
    );
    expect(withdrawAmount.style?.color, const Color(0xFF1B2433));
    expect(find.text('Completed'), findsNWidgets(6));
    expect(find.text('Test Scholar'), findsNothing);
  });

  testWidgets('empty state copy changes for each transaction filter',
      (tester) async {
    final state = _HistoryAppState(_HistoryWallet(const []));
    addTearDown(state.dispose);

    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();
    expect(find.text('No transactions yet'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Received'));
    await tester.pumpAndSettle();
    expect(find.text('No allowance received yet'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Withdraw'));
    await tester.pumpAndSettle();
    expect(find.text('No withdrawals yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Widget _app(_HistoryAppState state) {
  return ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(
      theme: AppTheme.light,
      home: const HistoryScreen(),
    ),
  );
}

List<WalletTransaction> _sampleTransactions() => [
      _transaction(
        id: 'nov-credit',
        type: TxType.credit,
        amount: 1500,
        date: DateTime(2026, 11, 30),
      ),
      _transaction(
        id: 'nov-debit',
        type: TxType.debit,
        amount: -500,
        date: DateTime(2026, 11, 25),
      ),
      _transaction(
        id: 'oct-credit',
        type: TxType.credit,
        amount: 1500,
        date: DateTime(2026, 10, 30),
      ),
      _transaction(
        id: 'oct-debit',
        type: TxType.debit,
        amount: -1000,
        date: DateTime(2026, 10, 20),
      ),
    ];

WalletTransaction _transaction({
  required String id,
  required TxType type,
  required double amount,
  required DateTime date,
}) =>
    WalletTransaction(
      id: id,
      title: type == TxType.credit ? 'Allowance - 2026' : 'Cash-out to GCash',
      subtitle: type == TxType.credit
          ? 'Allowance receipt confirmed'
          : 'Simulated transfer (demo, no real money)',
      amount: amount,
      type: type,
      status: TxStatus.completed,
      createdAt: date,
    );

class _HistoryAppState extends ChangeNotifier implements AppState {
  _HistoryAppState(this.wallet) {
    user = AppUser(
      id: 'test-scholar',
      fullName: 'Test Scholar',
      email: 'scholar@example.test',
      scholarshipName: 'Pantawid University Program',
    );
  }

  @override
  final WalletService wallet;

  @override
  AppUser? user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _HistoryWallet implements WalletService {
  _HistoryWallet(this.transactions);

  final List<WalletTransaction> transactions;
  int? requestedLimit;

  @override
  Future<List<WalletTransaction>> getTransactions(
    String scholarId, {
    int limit = 50,
  }) async {
    requestedLimit = limit;
    return List<WalletTransaction>.of(transactions);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
