import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/screens/admin/issue_payout_screen.dart';
import 'package:scholar_wallet/screens/admin/program_payout_qr_screen.dart';
import 'package:scholar_wallet/services/qr_service.dart';
import 'package:scholar_wallet/services/scholarship_catalog_service.dart';
import 'package:scholar_wallet/services/wallet_service.dart';
import 'package:scholar_wallet/theme/app_theme.dart';
import 'package:scholar_wallet/widgets/widgets.dart';

void main() {
  testWidgets('info banners wrap long copy without truncating by default',
      (tester) async {
    final message = List.filled(30, 'Allowance is waiting for scan').join(' ');

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 280,
              child: InfoBanner(icon: Icons.info_outline, message: message),
            ),
          ),
        ),
      ),
    );

    final banner = tester.widget<InfoBanner>(find.byType(InfoBanner));
    expect(banner.maxLines, isNull);
    expect(banner.overflow, TextOverflow.clip);
    expect(tester.getSize(find.byType(InfoBanner)).height, greaterThan(80));
  });

  testWidgets('info snackbars wrap long allowance notices without truncating',
      (tester) async {
    final message = 'You have 1 Allowance(s) waiting: PHP 2,000.00. '
        '${List.filled(20, 'Scan the QR from the admin to receive it.').join(' ')}';

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showAppSnackBar(
                context,
                message,
                type: AppSnackBarType.info,
              ),
              child: const Text('Show notice'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Show notice'));
    await tester.pumpAndSettle();

    final notice = tester.widget<Text>(find.text(message));
    expect(notice.maxLines, isNull);
    expect(notice.overflow, isNull);
    expect(tester.getSize(find.byType(SnackBar)).height, greaterThan(56));
  });

  test('event QR reuses the established claim v1 payload envelope', () {
    final claim = AllowanceClaim(
      id: 'batch-1',
      batchId: 'batch-1',
      batchTitle: 'Semester payout',
      scholarId: '',
      scholarName: 'STEM Scholars',
      amount: 5000,
      token: 'event-token',
    );

    final payload = jsonDecode(claim.qrPayload) as Map<String, dynamic>;

    expect(payload, {
      't': 'scholar_wallet_claim_v1',
      'tok': 'event-token',
      'cid': 'batch-1',
      'sid': '',
      'amt': 5000,
    });
    expect(ClaimQrPayload.tryParse(claim.qrPayload)?.isProgramEvent, isTrue);
  });

  testWidgets('program picker lists and selects a catalog program',
      (tester) async {
    const program = ScholarshipCatalogItem(
      id: 1,
      name: 'STEM Scholars',
      isActive: true,
    );
    const budget = ScholarshipProgramBudget(
      programName: 'STEM Scholars',
      programBudget: 100000,
      budgetUsed: 40000,
      budgetRemaining: 60000,
    );
    ScholarshipCatalogItem? selected;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ProgramPayoutPicker(
            programs: const [program],
            selectedProgram: selected,
            allowanceAmount: 1500,
            budget: budget,
            onChanged: (value) => selected = value,
          ),
        ),
      ),
    );

    expect(find.text('PROGRAM'), findsOneWidget);
    expect(find.text('PER SCHOLAR'), findsOneWidget);
    expect(find.text('PHP 1,500.00'), findsOneWidget);
    expect(find.text('BUDGET LEFT'), findsOneWidget);
    expect(find.text('PHP 60,000.00'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('program-payout-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('STEM Scholars').last);
    await tester.pumpAndSettle();

    expect(selected, same(program));
  });

  testWidgets('program roster displays names and selected count',
      (tester) async {
    const roster = [
      ProgramRosterScholar(
        id: 'scholar-1',
        fullName: 'Alex Scholar',
        scholarshipName: 'STEM Scholars',
      ),
      ProgramRosterScholar(
        id: 'scholar-2',
        fullName: 'Jamie Scholar',
        scholarshipName: 'STEM Scholars',
      ),
    ];

    final toggledIds = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ProgramRosterChecklist(
            roster: roster,
            selectedIds: const {'scholar-1', 'scholar-2'},
            loading: false,
            hasProgram: true,
            amountPerScholar: 1500,
            onToggle: toggledIds.add,
          ),
        ),
      ),
    );

    expect(find.text('Alex Scholar'), findsOneWidget);
    expect(find.text('Jamie Scholar'), findsOneWidget);
    expect(find.text('2 of 2 selected'), findsOneWidget);
    expect(find.text('PHP 1,500.00'), findsNWidgets(2));
    expect(find.byType(InkWell), findsNWidgets(2));
    await tester.tap(find.text('Alex Scholar'));
    expect(toggledIds, ['scholar-1']);
  });

  testWidgets('program picker uses neutral tiles when values are not set',
      (tester) async {
    const program = ScholarshipCatalogItem(
      id: 2,
      name: 'Arts Scholars',
      isActive: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ProgramPayoutPicker(
            programs: const [program],
            selectedProgram: program,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('PER SCHOLAR'), findsOneWidget);
    expect(find.text('Not set'), findsOneWidget);
    expect(find.text('BUDGET'), findsOneWidget);
    expect(find.text('No budget'), findsOneWidget);
  });

  testWidgets('over-budget warning disables issue action', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ProgramPayoutIssueAction(
            canIssue: false,
            overBudget: true,
            insufficientFunds: false,
            loading: false,
            onPressed: () {},
          ),
        ),
      ),
    );

    expect(
      find.text("This payout is over the program's remaining budget."),
      findsOneWidget,
    );
    expect(find.text('Issue payout and show QR'), findsOneWidget);
    final button = tester.widget<PrimaryButton>(
      find.byKey(const ValueKey('issue-program-payout')),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('payout check banner uses the success styling and copy',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: IssuePayoutFundStatusBanner(
            enoughFunds: true,
            shortfall: 0,
          ),
        ),
      ),
    );

    expect(
      find.text('Enough budget and funds for this payout.'),
      findsOneWidget,
    );
    final banner = tester.widget<InfoBanner>(find.byType(InfoBanner));
    expect(banner.backgroundColor, const Color(0xFFE3F6EC));
    expect(banner.textColor, const Color(0xFF0F6B45));
    expect(banner.borderRadius, 16);
  });

  testWidgets('payout confirmation shows amount details and busy action',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final confirmCompleter = Completer<bool>();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (routeContext) => ProgramPayoutConfirmationView(
                    programName: 'STEM Scholars',
                    selectedCount: 30,
                    amountPerScholar: 1500,
                    total: 45000,
                    programBudgetLeft: 15000,
                    fundAfter: 100000,
                    onBack: () => Navigator.pop(routeContext),
                    onConfirm: () => confirmCompleter.future,
                  ),
                ),
              ),
              child: const Text('Open confirmation'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open confirmation'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm payout'), findsOneWidget);
    expect(find.text('TOTAL TO RESERVE'), findsOneWidget);
    expect(find.text('45,000.00'), findsOneWidget);
    expect(find.text('30 scholars x PHP 1,500.00'), findsOneWidget);
    expect(find.text('Program'), findsOneWidget);
    expect(find.text('STEM Scholars'), findsOneWidget);
    expect(find.text('Program budget left'), findsOneWidget);
    expect(find.text('PHP 15,000.00'), findsOneWidget);
    expect(find.text('Bank fund after'), findsOneWidget);
    expect(find.text('PHP 100,000.00'), findsOneWidget);
    expect(find.text('Confirm and create QR'), findsOneWidget);
    expect(find.text('Back to edit'), findsOneWidget);

    await tester.tap(find.text('Confirm and create QR'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    confirmCompleter.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('Open confirmation'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('payout confirmation omits unavailable detail rows',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProgramPayoutConfirmationView(
          programName: 'Arts Scholars',
          selectedCount: 1,
          amountPerScholar: 2000,
          total: 2000,
          programBudgetLeft: null,
          fundAfter: null,
          onBack: () {},
          onConfirm: () async => true,
        ),
      ),
    );

    expect(find.text('Arts Scholars'), findsOneWidget);
    expect(find.text('Program budget left'), findsNothing);
    expect(find.text('Bank fund after'), findsNothing);
  });

  testWidgets('program event QR is not rendered for a scholar', (tester) async {
    final state = _ScholarAppState();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ProgramPayoutQrScreen(
            batchId: 'batch-1',
            programName: 'STEM Scholars',
            title: 'Semester payout',
            amountPerScholar: 5000,
            recipientNames: ['Alex Scholar'],
            eventToken: 'secret-event-token',
          ),
        ),
      ),
    );

    expect(find.text('This page is available to admins only.'), findsOneWidget);
    expect(find.byType(ClaimQrPanel), findsNothing);
    expect(find.text('secret-event-token'), findsNothing);
  });

  testWidgets('admin payout QR shows real QR and refreshed recipient statuses',
      (tester) async {
    final wallet = _PayoutQrWallet([
      AllowanceClaim(
        id: 'claim-1',
        batchId: 'batch-1',
        batchTitle: 'Semester payout',
        scholarId: 'scholar-1',
        scholarName: 'Alex Scholar',
        amount: 1500,
        token: 'private-claim-token',
        status: ClaimStatus.received,
      ),
      AllowanceClaim(
        id: 'claim-2',
        batchId: 'batch-1',
        batchTitle: 'Semester payout',
        scholarId: 'scholar-2',
        scholarName: 'Jamie Scholar',
        amount: 1500,
        token: 'another-private-token',
      ),
    ]);
    final state = _AdminAppState(wallet);
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ProgramPayoutQrScreen(
            batchId: 'batch-1',
            programName: 'STEM Scholars',
            title: 'Semester payout',
            amountPerScholar: 1500,
            recipientNames: ['Alex Scholar', 'Jamie Scholar'],
            eventToken: 'secret-event-token',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(wallet.requestedBatchIds, ['batch-1']);
    expect(find.text('Payout QR'), findsOneWidget);
    expect(find.text('STEM Scholars'), findsOneWidget);
    expect(
      find.text('PHP 1,500.00 per scholar - 2 recipients'),
      findsOneWidget,
    );
    expect(find.text('Show this QR at the office'), findsOneWidget);
    expect(find.textContaining('Sample picture'), findsNothing);
    expect(find.text('1 of 2 received'), findsOneWidget);
    expect(find.text('Alex Scholar'), findsOneWidget);
    expect(find.text('Jamie Scholar'), findsOneWidget);
    expect(find.text('Received'), findsOneWidget);
    expect(find.text('Waiting for scan'), findsOneWidget);
    expect(find.text('secret-event-token'), findsNothing);
    expect(find.text('private-claim-token'), findsNothing);
    expect(find.text('another-private-token'), findsNothing);
    expect(find.byType(ClaimQrPanel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _ScholarAppState extends ChangeNotifier implements AppState {
  @override
  final WalletService wallet = _UnusedWalletService();

  @override
  AppUser? user = AppUser(
    id: 'scholar-1',
    fullName: 'Alex Scholar',
    email: 'alex@example.test',
    role: UserRole.scholar,
    verificationStatus: VerificationStatus.approved,
    isActive: true,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedWalletService implements WalletService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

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

class _PayoutQrWallet implements WalletService {
  _PayoutQrWallet(this.claims);

  final List<AllowanceClaim> claims;
  final List<String> requestedBatchIds = [];

  @override
  Future<List<AllowanceClaim>> getClaimsForBatch(String batchId) async {
    requestedBatchIds.add(batchId);
    return claims;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
