import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/screens/admin/claims_monitor_screen.dart';
import 'package:scholar_wallet/screens/admin/manage_scholars_screen.dart';
import 'package:scholar_wallet/screens/claims_screen.dart';
import 'package:scholar_wallet/screens/history_screen.dart';
import 'package:scholar_wallet/screens/settings_screen.dart';
import 'package:scholar_wallet/services/wallet_service.dart';
import 'package:scholar_wallet/theme/app_theme.dart';
import 'package:scholar_wallet/widgets/widgets.dart';

void main() {
  testWidgets('all six screen titles share the Profile TabTitle style',
      (tester) async {
    final state = _TitleAppState(_TitleWallet());
    addTearDown(state.dispose);

    await _pumpScreen(tester, state, const SettingsScreen());
    final profileTitle = _titleText(tester);
    final profileStyle = profileTitle.style;
    expect(profileTitle.data, 'Profile');
    expect(profileTitle.textAlign, TextAlign.start);
    expect(profileStyle?.fontFamily, 'InterTitle');
    expect(profileStyle?.fontSize, 26);
    expect(profileStyle?.fontWeight, FontWeight.w700);
    expect(profileStyle?.height, 1.2);

    final screens = [
      (const HistoryScreen(), 'Transaction history', UserRole.scholar),
      (const ClaimsScreen(), 'My Payouts', UserRole.scholar),
      (const ManageScholarsScreen(), 'Manage Scholars', UserRole.admin),
      (const ClaimsMonitorScreen(), 'Payout Monitor', UserRole.admin),
      (const SettingsScreen(), 'Profile', UserRole.admin),
    ];

    for (final (screen, title, role) in screens) {
      state.user = _user(role);
      await _pumpScreen(tester, state, screen);
      final titleText = _titleText(tester);
      expect(titleText.data, title);
      expect(titleText.textAlign, TextAlign.start);
      expect(titleText.style, profileStyle);
      expect(titleText.style?.fontSize, 26);
      expect(titleText.style?.fontWeight, FontWeight.w700);
    }
  });

  testWidgets('screen titles start at x=20 in a centered Column',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const titles = [
      'Transaction history',
      'My Payouts',
      'Profile',
      'Manage Scholars',
      'Payout Monitor',
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              for (final title in titles)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: TabTitle(title: title),
                ),
            ],
          ),
        ),
      ),
    );

    for (final title in titles) {
      expect(tester.getTopLeft(find.text(title)).dx, 20, reason: title);
    }
  });
}

Future<void> _pumpScreen(
  WidgetTester tester,
  _TitleAppState state,
  Widget screen,
) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        theme: AppTheme.light,
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Text _titleText(WidgetTester tester) {
  final title = find.byType(TabTitle);
  expect(title, findsOneWidget);
  return tester.widget<Text>(
    find.descendant(of: title, matching: find.byType(Text)),
  );
}

AppUser _user(UserRole role) => AppUser(
      id: 'title-test-user',
      fullName: 'Title Test',
      email: 'title@example.test',
      role: role,
      verificationStatus: VerificationStatus.approved,
      isActive: true,
    );

class _TitleAppState extends ChangeNotifier implements AppState {
  _TitleAppState(this._wallet) : user = _user(UserRole.scholar);

  final WalletService _wallet;

  @override
  AppUser? user;

  @override
  WalletService get wallet => _wallet;

  @override
  bool biometricEnabled = false;

  @override
  bool fingerprintRegistered = false;

  @override
  ThemeMode themeMode = ThemeMode.system;

  @override
  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TitleWallet implements WalletService {
  @override
  Future<List<WalletTransaction>> getTransactions(
    String scholarId, {
    int limit = 50,
  }) async =>
      [];

  @override
  Future<List<AllowanceClaim>> getMyClaims(
    String scholarId, {
    int limit = 60,
  }) async =>
      [];

  @override
  Future<List<AllowanceClaim>> getAllClaims({int limit = 200}) async => [];

  @override
  Future<List<Scholar>> getScholars() async => [];

  @override
  Future<List<Map<String, dynamic>>> getDisbursements() async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
