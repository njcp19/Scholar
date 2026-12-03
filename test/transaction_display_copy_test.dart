import 'package:flutter_test/flutter_test.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/widgets/widgets.dart';

void main() {
  test('transaction copy maps stored labels for display only', () {
    expect(
      displayWalletTransactionTitle('Cash-out to GCash'),
      'Withdraw Allowance to GCash',
    );
    expect(
      displayWalletTransactionDetails('Cash Out to linked account'),
      'Completed',
    );
    expect(
      displayWalletTransactionDetails('Simulated top-up'),
      'Funds allocated',
    );
    expect(
      displayWalletTransactionDetails('Other simulated ledger label'),
      'Completed',
    );
    expect(
      displayWalletTransactionSubtitle(
        WalletTransaction(
          id: 'withdrawal-with-account',
          title: 'Cash-out to Alex Scholar - 9012',
          subtitle: 'Simulated transfer (demo, no real money)',
          amount: -500,
          type: TxType.debit,
          status: TxStatus.completed,
          createdAt: DateTime(2026, 11, 20),
        ),
      ),
      'To Alex Scholar - 9012',
    );
    expect(
      displayWalletTransactionSubtitle(
        WalletTransaction(
          id: 'withdrawal-without-account',
          title: 'Cash-out to GCash',
          subtitle: 'Simulated transfer (demo, no real money)',
          amount: -500,
          type: TxType.debit,
          status: TxStatus.completed,
          createdAt: DateTime(2026, 11, 20),
        ),
      ),
      'Completed',
    );
    expect(
      displayWalletTransactionDetails('Scholarship allowance'),
      'Scholarship allowance',
    );
  });
}
