import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/screens/admin/payout_event_detail_screen.dart';
import 'package:scholar_wallet/screens/payout_events_screen.dart';
import 'package:scholar_wallet/services/wallet_service.dart';
import 'package:scholar_wallet/theme/app_theme.dart';
import 'package:scholar_wallet/widgets/widgets.dart';

void main() {
  testWidgets('admin payout events shows one card per disbursement',
      (tester) async {
    final wallet = _PayoutEventsWallet(
      events: [
        _event('batch-1', 'Fall allowance'),
        _event('batch-2', 'Spring allowance'),
      ],
    );
    final state = _AdminAppState(wallet);
    addTearDown(state.dispose);

    await tester.pumpWidget(_app(state, const PayoutEventsScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(AppCard), findsNWidgets(2));
    expect(find.text('Fall allowance'), findsOneWidget);
    expect(find.text('Spring allowance'), findsOneWidget);
    expect(find.text('Payout events'), findsOneWidget);
    expect(find.text('Issue payout'), findsOneWidget);
  });

  testWidgets('event detail shows Cancel only for waiting claims',
      (tester) async {
    final wallet = _PayoutEventsWallet(
      claims: [
        _claim('claim-1', 'batch-1', 'Alex Scholar', ClaimStatus.received),
        _claim('claim-2', 'batch-1', 'Jamie Scholar', ClaimStatus.issued),
      ],
    );
    final state = _AdminAppState(wallet);
    addTearDown(state.dispose);

    await tester.pumpWidget(
      _app(
        state,
        PayoutEventDetailScreen(event: _summary()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Alex Scholar'), findsOneWidget);
    expect(find.text('Jamie Scholar'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Waiting for scan'), findsOneWidget);
    expect(find.text('Received'), findsWidgets);
  });

  testWidgets('event QR token is never rendered as text', (tester) async {
    final wallet = _PayoutEventsWallet(
      claims: [
        _claim('claim-1', 'batch-1', 'Alex Scholar', ClaimStatus.issued),
      ],
      eventToken: 'secret-event-token',
    );
    final state = _AdminAppState(wallet);
    addTearDown(state.dispose);

    await tester.pumpWidget(
      _app(
        state,
        PayoutEventDetailScreen(event: _summary(recipientCount: 1)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show event QR'));
    await tester.pumpAndSettle();

    expect(wallet.requestedTokenBatchIds, ['batch-1']);
    expect(find.text('secret-event-token'), findsNothing);
    expect(find.text('Show this QR at the office'), findsOneWidget);
  });
}

Widget _app(AppState state, Widget home) {
  return ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(
      theme: AppTheme.light,
      home: home,
    ),
  );
}

Map<String, dynamic> _event(String id, String title) => {
      'id': id,
      'program_name': 'STEM Scholars',
      'title': title,
      'distribution_date': '2026-09-01',
      'amount_per_scholar': 1500,
      'recipient_count': 2,
      'created_at': '2026-09-01T10:00:00Z',
    };

PayoutEventSummary _summary({int recipientCount = 2}) => PayoutEventSummary(
      batchId: 'batch-1',
      programName: 'STEM Scholars',
      title: 'Fall allowance',
      distributionDate: DateTime(2026, 9, 1),
      amountPerScholar: 1500,
      recipientCount: recipientCount,
    );

AllowanceClaim _claim(
  String id,
  String batchId,
  String scholarName,
  ClaimStatus status,
) =>
    AllowanceClaim(
      id: id,
      batchId: batchId,
      batchTitle: 'Fall allowance',
      scholarId: 'scholar-$id',
      scholarName: scholarName,
      amount: 1500,
      token: 'private-$id',
      status: status,
    );

class _AdminAppState extends ChangeNotifier implements AppState {
  _AdminAppState(this.wallet);

  @override
  final WalletService wallet;

  @override
  AppUser? user = AppUser(
    id: 'admin-1',
    fullName: 'Admin User',
    email: 'admin@example.test',
    role: UserRole.admin,
    verificationStatus: VerificationStatus.approved,
    isActive: true,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PayoutEventsWallet implements WalletService {
  _PayoutEventsWallet({
    this.events = const [],
    this.claims = const [],
    this.eventToken = 'secret-event-token',
  });

  final List<Map<String, dynamic>> events;
  final List<AllowanceClaim> claims;
  final String eventToken;
  final List<String> requestedTokenBatchIds = [];

  @override
  Future<List<Map<String, dynamic>>> getDisbursements() async => events;

  @override
  Future<List<AllowanceClaim>> getAllClaims({int limit = 200}) async => claims;

  @override
  Future<List<AllowanceClaim>> getClaimsForBatch(String batchId) async =>
      claims.where((claim) => claim.batchId == batchId).toList();

  @override
  Future<String> getPayoutEventToken(String batchId) async {
    requestedTokenBatchIds.add(batchId);
    return eventToken;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
