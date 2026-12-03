import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart'
    show setupFirebaseCoreMocks;
// ignore: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/screens/claims_screen.dart';
import 'package:scholar_wallet/screens/cashout_screen.dart';
import 'package:scholar_wallet/screens/home_screen.dart';
import 'package:scholar_wallet/screens/login_screen.dart';
import 'package:scholar_wallet/screens/scan_claim_screen.dart';
import 'package:scholar_wallet/services/wallet_service.dart';
import 'package:scholar_wallet/theme/app_theme.dart';
import 'package:scholar_wallet/widgets/shell_tab_controller.dart';
import 'package:scholar_wallet/widgets/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'helpers/card_layering_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    FirebaseAuthPlatform.instance = _SignedOutAuthPlatform();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://localhost:54321',
      publishableKey: 'test-publishable-key',
    );
  });

  testWidgets('Home fits both viewport sizes without overflow', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);

    await _pumpHome(tester, const Size(360, 640));
    _expectCompactHome(tester);

    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();
    expect(tester.takeException(), isNull);
    _expectCompactHome(tester);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('scholar screens render under a dark theme without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _HomeFixtureAppState(_HomeFixtureWallet());
    addTearDown(state.dispose);

    Future<void> pumpScreen(Widget screen) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: ThemeData.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.3),
              ),
              child: child!,
            ),
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await pumpScreen(const LoginScreen());
    await pumpScreen(const HomeScreen());
    await pumpScreen(const ClaimsScreen());
  });

  testWidgets(
      '360dp Home keeps verified badge and withdrawal label on one line',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _HomeFixtureAppState(
      _HomeFixtureWallet(),
      balance: 1234567.89,
    );
    await tester.pumpWidget(_homeApp(state));
    await tester.pumpAndSettle();

    expect(find.text('No payout waiting'), findsOneWidget);
    expect(find.text('Scan QR'), findsOneWidget);
    final balance = find.text('1,234,567.89');
    final verifiedChip = find.text('Verified scholar');
    expect(balance, findsOneWidget);
    expect(verifiedChip, findsOneWidget);
    expect(
      tester.getRect(verifiedChip).left,
      greaterThan(tester.getRect(balance).right),
    );

    final withdrawButton = find.byKey(
      const ValueKey('home-withdraw-allowance'),
    );
    await tester.ensureVisible(withdrawButton);
    await tester.pumpAndSettle();
    expect(find.text('Withdraw Allowance'), findsOneWidget);
    expect(find.text('Withdraw'), findsNothing);
    expect(find.text('Allowance'), findsNothing);
    expect(find.bySemanticsLabel('Withdraw Allowance'), findsOneWidget);
    final withdrawLabel = tester.widget<Text>(find.text('Withdraw Allowance'));
    expect(withdrawLabel.maxLines, 1);
    expect(withdrawLabel.softWrap, isFalse);
    expect(withdrawLabel.overflow, TextOverflow.clip);
    expect(tester.takeException(), isNull);

    await tester.tap(withdrawButton);
    await tester.pumpAndSettle();
    expect(find.byType(CashoutScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('Home balance card fits a large balance on a narrow screen',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _HomeFixtureAppState(
      _HomeFixtureWallet(),
      balance: 1234567.89,
    );
    await tester.pumpWidget(_homeApp(state));
    await tester.pumpAndSettle();

    final label = find.text('WALLET BALANCE');
    final amount = find.bySemanticsLabel('PHP 1,234,567.89');
    expect(label, findsOneWidget);
    expect(amount, findsOneWidget);
    expect(find.text('Verified scholar'), findsOneWidget);
    final heroCard =
        find.ancestor(of: label, matching: find.byType(AppCard)).first;
    expectNoForegroundPaint(tester, heroCard);
    final labelLeft = tester.getTopLeft(label).dx;
    expect(
      labelLeft - tester.getRect(heroCard).left,
      greaterThanOrEqualTo(18),
    );
    expect(tester.getTopLeft(amount).dx, closeTo(labelLeft, 1));

    final copyButton = find.byKey(const ValueKey('home-balance-copy'));
    expect(copyButton, findsOneWidget);
    expect(tester.getSize(copyButton).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(copyButton).height, greaterThanOrEqualTo(44));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('pending payout card and notification open the scanner',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final payout = AllowanceClaim(
      id: 'waiting-home',
      batchId: 'batch-home',
      batchTitle: 'Private batch title',
      scholarId: 'test-scholar-id',
      scholarName: 'Test Scholar',
      amount: 2500,
      token: 'test-token',
      issuedAt: DateTime.now(),
    );

    for (final fromNotification in [true, false]) {
      final state = _HomeFixtureAppState(
        _HomeFixtureWallet(payouts: [payout]),
      );
      await tester.pumpWidget(_homeApp(state));
      await tester.pumpAndSettle();

      expect(
        find.text(
          "Go to the office and scan the administrator's QR code to receive "
          'your allowance.',
        ),
        findsOneWidget,
      );
      expect(find.text('Private batch title'), findsOneWidget);

      if (fromNotification) {
        await tester.tap(find.byTooltip('Notifications'));
        await tester.pumpAndSettle();
        expect(find.text('TODAY'), findsOneWidget);
        expect(
            find.text(
                'Payout history is in My Payouts. Notifications never contain QR codes.'),
            findsOneWidget);
        expect(find.text('test-token'), findsNothing);
        await tester.tap(
          find.descendant(
            of: find.byType(AppBottomSheet),
            matching: find.text('Allowance ready'),
          ),
        );
      } else {
        await tester.ensureVisible(find.text('Scan QR'));
        await tester.tap(find.text('Scan QR'));
      }

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(ScanClaimScreen), findsOneWidget);
      expect(find.byType(ClaimQrPanel), findsNothing);
      expect(
        find.text("Point your camera at the administrator's QR code"),
        findsOneWidget,
      );
      expect(find.text('Hold steady. It scans automatically.'), findsOneWidget);
      expect(find.text('STEP 1'), findsOneWidget);
      expect(find.text('STEP 2'), findsOneWidget);
      expect(find.text('STEP 3'), findsOneWidget);
      expect(find.text('Turn on flashlight'), findsOneWidget);
      final scanFrame = find
          .ancestor(
            of: find.byType(CustomPaint),
            matching: find.byType(ClipRRect),
          )
          .first;
      expect(tester.getSize(scanFrame), const Size(280, 280));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      state.dispose();
    }
  });

  testWidgets('Recent activity fits a narrow screen at enlarged text',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final transactions = [
      WalletTransaction(
        id: 'old-entry',
        title: 'Old entry',
        subtitle: 'Older transaction',
        amount: 10,
        type: TxType.credit,
        status: TxStatus.completed,
        createdAt: DateTime(2026, 1, 1),
      ),
      WalletTransaction(
        id: 'received-entry',
        title: 'Allowance received',
        subtitle: 'Pantawid University Program',
        amount: 1500,
        type: TxType.credit,
        status: TxStatus.completed,
        createdAt: DateTime(2026, 2, 1),
      ),
      WalletTransaction(
        id: 'withdraw-entry',
        title: 'Withdraw Allowance',
        subtitle: 'Simulated',
        amount: -500,
        type: TxType.debit,
        status: TxStatus.completed,
        createdAt: DateTime(2026, 3, 1),
      ),
      WalletTransaction(
        id: 'latest-entry',
        title: 'Latest transaction',
        subtitle: 'Latest activity',
        amount: 75,
        type: TxType.credit,
        status: TxStatus.pending,
        createdAt: DateTime(2026, 4, 1),
      ),
    ];
    final state = _HomeFixtureAppState(
      _HomeFixtureWallet(transactions: transactions),
    );
    await tester.pumpWidget(_homeApp(state));
    await tester.pumpAndSettle();

    final homeList = find.byType(ListView).first;
    final homeScrollable =
        find.descendant(of: homeList, matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(
      find.text('Latest transaction'),
      200,
      scrollable: homeScrollable,
    );

    expect(find.text('Allowance received'), findsOneWidget);
    expect(find.text('Withdraw Allowance'), findsOneWidget);
    expect(find.text('Latest transaction'), findsOneWidget);
    expect(find.text('Old entry'), findsNothing);
    expect(find.text('+ PHP 1,500.00'), findsOneWidget);
    expect(find.text('- PHP 500.00'), findsOneWidget);
    expect(find.text('Completed'), findsNWidgets(3));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('Scholar Home shows Scan QR with and without a waiting payout',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final emptyState = _HomeFixtureAppState(_HomeFixtureWallet());
    await tester.pumpWidget(_homeApp(emptyState));
    await tester.pumpAndSettle();

    expect(find.text('ALLOWANCE'), findsOneWidget);
    expect(find.text('No payout waiting'), findsOneWidget);
    expect(find.text('Scan QR'), findsOneWidget);
    expect(find.text('ALLOWANCE READY'), findsNothing);
    expect(find.text('PHP 5,000.00'), findsNothing);
    expect(find.byType(MonthlyAllowanceCard), findsNothing);
    final homeList = find.byType(ListView).first;
    final homeScrollable =
        find.descendant(of: homeList, matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(
      find.text('RECENT ACTIVITY'),
      240,
      scrollable: homeScrollable,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('home-recent-activity-empty')),
      240,
      scrollable: homeScrollable,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-recent-activity-empty')),
        matching: find.text('No payouts yet.'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    emptyState.dispose();

    final payout = AllowanceClaim(
      id: 'test-payout-id',
      batchId: 'test-batch-id',
      batchTitle: 'Test payout event',
      scholarId: 'test-scholar-id',
      scholarName: 'Test Scholar',
      amount: 1234.5,
      token: 'test-token',
      issuedAt: DateTime(2026, 11, 18),
    );
    final payoutState = _HomeFixtureAppState(
      _HomeFixtureWallet(payouts: [payout]),
    );
    await tester.pumpWidget(_homeApp(payoutState));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('PHP 1,234.50'), findsOneWidget);
    expect(find.text('ALLOWANCE'), findsNothing);
    expect(find.text('No payout waiting'), findsNothing);
    expect(find.text('ALLOWANCE READY'), findsOneWidget);
    expect(find.text('Scan QR'), findsOneWidget);
    expect(find.text('PHP 5,000.00'), findsNothing);
    expect(find.text('Expected release'), findsNothing);
    expect(find.text('1st Semester AY 2026-2027'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    payoutState.dispose();
  });

  testWidgets(
      'Transactions tab shows history title and keeps selected bottom nav',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _HomeFixtureAppState(_HomeFixtureWallet());
    await tester.pumpWidget(_homeApp(state));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transactions'));
    await tester.pumpAndSettle();

    expect(find.text('Transaction history'), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);
    expect(find.byType(AppBottomNav), findsOneWidget);
    final node = tester.getSemantics(find.bySemanticsLabel('Transactions'));
    expect(
      node.getSemanticsData().flagsCollection.toStrings(),
      contains('isSelected'),
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('Scholar Home hides biometrics and payout events cards',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _HomeFixtureAppState(_HomeFixtureWallet());
    state.fingerprintRegistered = false;
    await tester.pumpWidget(_homeApp(state));
    await tester.pumpAndSettle();

    expect(find.text('Enable device biometrics'), findsNothing);
    expect(find.text('Payout Events'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('Received allowance card fits both viewport sizes',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);

    Widget app() => MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: MonthlyAllowanceCard(
                  title: 'Allowance',
                  amount: 6000,
                  state: AllowanceCardState.received,
                  issuedDate: 'Nov 1, 2026',
                  receivedDate: 'Nov 2, 2026',
                  statusOnRight: true,
                  radius: 22,
                  iconTileSize: 40,
                ),
              ),
            ),
          ),
        );

    for (final size in [const Size(360, 640), const Size(390, 844)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(app());
      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel('PHP 6,000.00'), findsOneWidget);
      expect(find.byType(Divider), findsOneWidget);
      expect(find.text('Received'), findsNWidgets(2));
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Home Monthly Allowance card keeps only requested labels',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);
    final today = DateTime.now();
    final expectedDate = DateTime(today.year, today.month, today.day + 12);

    Widget card() => MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: MonthlyAllowanceCard(
                  title: 'Allowance',
                  amount: 5000,
                  state: AllowanceCardState.notReleased,
                  expectedReleaseDate: expectedDate,
                  academicPeriod: '1st Semester AY 2026-2027',
                  statusOnRight: true,
                ),
              ),
            ),
          ),
        );

    for (final size in [const Size(360, 640), const Size(390, 844)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(card());
      expect(tester.takeException(), isNull);
      expect(find.text('ALLOWANCE'), findsOneWidget);
      expect(find.text('Allowance'), findsNothing);
      expect(find.bySemanticsLabel('PHP 5,000.00'), findsOneWidget);
      expect(find.textContaining('No allowance released yet'), findsOneWidget);
      expect(find.textContaining('Expected release:'), findsOneWidget);
      expect(
        find.text(DateFormat('MMM d, yyyy').format(expectedDate)),
        findsOneWidget,
      );
      expect(find.text('In 12 days'), findsOneWidget);
      expect(find.text('1st Semester AY 2026-2027'), findsOneWidget);
      expect(find.textContaining('Demo'), findsNothing);
      expect(
        tester.widget<AppCard>(find.byType(AppCard)).padding,
        const EdgeInsets.all(16),
      );
      final wraps = tester.widgetList<Wrap>(find.byType(Wrap));
      expect(wraps, hasLength(2));
      for (final wrap in wraps) {
        expect(wrap.spacing, 8);
        expect(wrap.runSpacing, 8);
      }
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('My Payouts fits both viewport sizes without overflow',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);

    for (final size in [const Size(360, 640), const Size(390, 844)]) {
      tester.view.physicalSize = size;
      final state = AppState()
        ..user = AppUser(id: 'test-user', fullName: 'Test Scholar', email: '');
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AppState>(create: (_) => state),
            ChangeNotifierProvider<ShellTabController>(
              create: (_) => ShellTabController(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ClaimsScreen(embedded: true),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('My Payouts'), findsOneWidget);
      expect(find.text('No payouts yet'), findsOneWidget);
      expect(
        find.text(
          'The admin will generate a QR code when the allowance is released.',
        ),
        findsOneWidget,
      );
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'My Payouts shows payout actions and large amounts at narrow scale',
    (tester) async {
      final payouts = _samplePayouts();
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_claimsApp(
        payouts,
        textScale: 1,
      ));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('My Payouts'), findsOneWidget);

      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpWidget(_claimsApp(
        payouts,
        textScale: 1.3,
      ));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final waitingCard = find.byKey(const ValueKey('payout-card-waiting-1'));
      expect(
        find.descendant(
          of: waitingCard,
          matching: find.text('Waiting for scan'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: waitingCard, matching: find.text('Scan QR')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: waitingCard,
          matching: find.text(
            "Go to the office and scan the administrator's QR code to receive this allowance.",
          ),
        ),
        findsOneWidget,
      );

      await tester.drag(find.byType(ListView).first, const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('+ PHP 1,234,567.89'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.bySemanticsLabel('PHP 1,234,567.89'),
        findsOneWidget,
      );
      expect(find.text('Received'), findsWidgets);
      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.text('EARLIER'), findsOneWidget);
      expect(find.text('Pantawid University Program - Aug 15'), findsWidgets);

      final receivedCard = find.byKey(const ValueKey('payout-card-received-1'));
      expect(
        find.descendant(
          of: receivedCard,
          matching: find.text('+ PHP 1,234,567.89'),
        ),
        findsOneWidget,
      );
      final cancelledCard =
          find.byKey(const ValueKey('payout-card-cancelled-1'));
      expect(
        find.descendant(
          of: cancelledCard,
          matching: find.text('Cancelled'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: cancelledCard,
          matching: find.text('PHP 1,500.00'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'My Payouts shows the next payout and private past event rows',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_claimsApp(_samplePayouts(), textScale: 1));
      await tester.pumpAndSettle();

      expect(find.text('My Payouts'), findsOneWidget);
      final waitingCard = find.byKey(const ValueKey('payout-card-waiting-1'));
      expect(
        find.descendant(
          of: waitingCard,
          matching: find.text('Waiting for scan'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: waitingCard, matching: find.text('Aug 15')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: waitingCard, matching: find.text('First payout')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: waitingCard,
          matching: find.text('Pantawid University Program'),
        ),
        findsOneWidget,
      );
      final waitingAmount = tester.widget<Text>(
        find.descendant(
          of: waitingCard,
          matching: find.text('2,500.00'),
        ),
      );
      expect(waitingAmount.style?.fontSize, 26);
      expect(
        find.descendant(
          of: waitingCard,
          matching: find.text('Scan QR'),
        ),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.text('EARLIER'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('EARLIER'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Cancelled'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Received'), findsWidgets);
      expect(find.text('Cancelled'), findsOneWidget);

      final receivedAmount = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('payout-card-received-1')),
          matching: find.text('+ PHP 1,234,567.89'),
        ),
      );
      expect(receivedAmount.style?.color, const Color(0xFF0F7B4F));
      expect(receivedAmount.style?.decoration, TextDecoration.none);

      final cancelledAmount = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('payout-card-cancelled-1')),
          matching: find.text('PHP 1,500.00'),
        ),
      );
      expect(cancelledAmount.style?.color, const Color(0xFF6B7280));
      expect(cancelledAmount.style?.decoration, TextDecoration.lineThrough);
      expect(find.text('Test Scholar'), findsNothing);
      expect(find.textContaining('Recipient'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('My Payouts filters waiting and history without hiding cancelled',
      (tester) async {
    final payouts = _samplePayouts();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_claimsApp(payouts, textScale: 1));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Waiting').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('payout-card-waiting-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('payout-card-received-1')), findsNothing);
    expect(find.byKey(const ValueKey('payout-card-cancelled-1')), findsNothing);

    await tester.tap(find.text('Received').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('payout-card-waiting-1')), findsNothing);
    expect(
      find.byKey(const ValueKey('payout-card-received-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('payout-card-cancelled-1')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

List<AllowanceClaim> _samplePayouts() {
  final date = DateTime(2026, 8, 15, 10);
  return [
    AllowanceClaim(
      id: 'waiting-1',
      batchId: 'batch-1',
      batchTitle: 'First payout',
      scholarId: 'test-scholar-id',
      scholarName: 'Test Scholar',
      amount: 2500,
      token: 'token-1',
      issuedAt: date,
      distributionDate: date,
    ),
    AllowanceClaim(
      id: 'waiting-2',
      batchId: 'batch-2',
      batchTitle: 'Second payout',
      scholarId: 'test-scholar-id',
      scholarName: 'Test Scholar',
      amount: 5000,
      token: 'token-2',
      issuedAt: date,
      distributionDate: date,
    ),
    AllowanceClaim(
      id: 'received-1',
      batchId: 'batch-3',
      batchTitle: 'Third payout',
      scholarId: 'test-scholar-id',
      scholarName: 'Test Scholar',
      amount: 1234567.89,
      token: 'token-3',
      status: ClaimStatus.received,
      issuedAt: date,
      claimedAt: date,
      distributionDate: date,
    ),
    AllowanceClaim(
      id: 'cancelled-1',
      batchId: 'batch-4',
      batchTitle: 'Fourth payout',
      scholarId: 'test-scholar-id',
      scholarName: 'Test Scholar',
      amount: 1500,
      token: 'token-4',
      status: ClaimStatus.voided,
      issuedAt: date,
      distributionDate: date,
    ),
  ];
}

Widget _claimsApp(List<AllowanceClaim> payouts, {required double textScale}) {
  final state = _HomeFixtureAppState(
    _HomeFixtureWallet(payouts: payouts),
    scholarshipName: 'Pantawid University Program',
  );
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AppState>.value(value: state),
      ChangeNotifierProvider<ShellTabController>(
        create: (_) => ShellTabController(),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: const ClaimsScreen(embedded: true),
    ),
  );
}

Future<void> _pumpHome(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => AppState(),
      child: MaterialApp(
        theme: AppTheme.light,
        home: const HomeScreen(),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump();
  expect(tester.takeException(), isNull);
}

Widget _homeApp(AppState state) {
  return ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: const TextScaler.linear(1.3),
        ),
        child: child!,
      ),
      home: const HomeScreen(),
    ),
  );
}

void _expectCompactHome(WidgetTester tester) {
  expect(find.text('WALLET BALANCE'), findsOneWidget);
  expect(find.text('Simulated'), findsNothing);
  final balanceCard = find
      .ancestor(
        of: find.text('WALLET BALANCE'),
        matching: find.byType(AppCard),
      )
      .first;
  expect(
    tester.getSize(balanceCard).height,
    lessThan(210),
  );
}

class _SignedOutAuthPlatform extends FirebaseAuthPlatform {
  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseAuthPlatform setInitialValues({
    PigeonUserDetails? currentUser,
    String? languageCode,
  }) =>
      this;

  @override
  UserPlatform? get currentUser => null;
}

class _HomeFixtureAppState extends AppState {
  _HomeFixtureAppState(
    this._fixtureWallet, {
    double balance = 0,
    String scholarshipName = '',
  }) {
    this.balance = balance;
    user = AppUser(
      id: 'test-scholar-id',
      fullName: 'Test Scholar',
      email: 'scholar@example.test',
      verificationStatus: VerificationStatus.approved,
      isActive: true,
      scholarshipName: scholarshipName,
    );
    fingerprintRegistered = true;
  }

  final WalletService _fixtureWallet;

  @override
  WalletService get wallet => _fixtureWallet;

  @override
  Future<void> refreshProfile() async {}

  @override
  Future<void> refreshBalance() async {}

  @override
  Future<void> loadAllowanceSettings() async {}
}

class _HomeFixtureWallet implements WalletService {
  _HomeFixtureWallet({
    this.payouts = const [],
    this.transactions = const [],
  });

  final List<AllowanceClaim> payouts;
  final List<WalletTransaction> transactions;

  @override
  Future<List<WalletTransaction>> getTransactions(
    String scholarId, {
    int limit = 50,
  }) async =>
      transactions.take(limit).toList();

  @override
  Future<List<AllowanceClaim>> getPendingClaims(String scholarId) async =>
      payouts.where((payout) => payout.isPending).toList();

  @override
  Future<List<AllowanceClaim>> getMyClaims(
    String scholarId, {
    int limit = 60,
  }) async =>
      List.of(payouts);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
