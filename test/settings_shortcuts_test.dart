import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart'
    show setupFirebaseCoreMocks;
// ignore: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/screens/admin/activity_log_screen.dart';
import 'package:scholar_wallet/screens/admin/funding_account_screen.dart';
import 'package:scholar_wallet/screens/linked_accounts_screen.dart';
import 'package:scholar_wallet/screens/settings_screen.dart';
import 'package:scholar_wallet/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  test('system theme mode clears the saved per-account override', () async {
    SharedPreferences.setMockInitialValues({
      'theme_last_uid': 'theme-user',
      'theme_mode_theme-user': 'dark',
    });
    final state = AppState();
    addTearDown(state.dispose);

    await state.loadThemeMode();
    expect(state.themeMode, ThemeMode.dark);

    await state.setThemeMode(ThemeMode.system);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('theme_mode_theme-user'), isNull);
    expect(state.themeMode, ThemeMode.system);
  });

  testWidgets('scholar Profile opens linked accounts only', (tester) async {
    final state = AppState()
      ..user = AppUser(
        id: 'scholar-1',
        fullName: 'Test Scholar',
        email: 'scholar@example.test',
      );
    addTearDown(state.dispose);

    await _pumpProfile(tester, state);

    expect(find.text('Linked accounts'), findsOneWidget);
    expect(
        find.text('Accounts you withdraw your allowance to'), findsOneWidget);
    expect(find.text('Allowance amount'), findsNothing);
    expect(find.text('Funding account'), findsNothing);
    expect(find.text('Activity log'), findsNothing);

    await _openShortcut<LinkedAccountsScreen>(tester, 'Linked accounts');
  });

  testWidgets('admin Profile opens each admin shortcut only', (tester) async {
    final state = AppState()
      ..user = AppUser(
        id: 'admin-1',
        fullName: 'Test Admin',
        email: 'admin@example.test',
        role: UserRole.admin,
      );
    addTearDown(state.dispose);

    await _pumpProfile(tester, state);

    expect(find.text('Linked accounts'), findsNothing);
    expect(find.text('Allowance amount'), findsNothing);
    expect(find.text('Funding account'), findsOneWidget);
    expect(find.text('Account used to allocate funds'), findsOneWidget);
    expect(find.text('Activity log'), findsOneWidget);
    expect(find.text('Review what happened in the system'), findsOneWidget);

    await _openShortcut<FundingAccountScreen>(tester, 'Funding account');
    await _openShortcut<ActivityLogScreen>(tester, 'Activity log');
  });

  testWidgets('scholar profile uses shared layout and scholar-only content',
      (tester) async {
    _setProfileViewport(tester);
    final state = AppState()
      ..user = AppUser(
        id: 'scholar-profile',
        fullName: 'Test Scholar',
        email: 'scholar@example.test',
        scholarshipName: 'Pantawid University Program',
        verificationStatus: VerificationStatus.approved,
      );
    addTearDown(state.dispose);

    await _pumpProfile(tester, state);

    expect(find.text('Linked accounts'), findsOneWidget);
    expect(find.text('Funding account'), findsNothing);
    expect(find.byType(ProfileIdentityCard), findsOneWidget);

    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();

    expect(
      find.text('To retake your selfie, ask the administrator.'),
      findsNothing,
    );
    expect(find.text('Biometric confirmation'), findsOneWidget);
    expect(find.text('Biometric login'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(
      tester
          .widget<SegmentedButton<ThemeMode>>(
            find.byType(SegmentedButton<ThemeMode>),
          )
          .selected,
      {ThemeMode.system},
    );
    expect(find.text('Change password'), findsNothing);
    expect(find.text('Log out'), findsOneWidget);
  });

  testWidgets('admin profile uses shared layout and admin-only content',
      (tester) async {
    _setProfileViewport(tester);
    final state = AppState()
      ..user = AppUser(
        id: 'admin-profile',
        fullName: 'Test Admin',
        email: 'admin@example.test',
        role: UserRole.admin,
      );
    addTearDown(state.dispose);

    await _pumpProfile(tester, state);

    expect(find.text('Funding account'), findsOneWidget);
    expect(find.text('Scholarship Programs'), findsOneWidget);
    expect(find.byType(ProfileIdentityCard), findsOneWidget);

    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();

    expect(
      find.text('To retake your selfie, ask the administrator.'),
      findsNothing,
    );
    expect(find.text('Linked accounts'), findsNothing);
    expect(find.text('Biometric confirmation'), findsOneWidget);
    expect(find.text('Biometric login'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Change password'), findsNothing);
    expect(find.text('Log out'), findsOneWidget);
  });

  testWidgets('Profile and Linked accounts omit helper lines', (tester) async {
    _setProfileViewport(tester);
    final state = AppState()
      ..user = AppUser(
        id: 'scholar-helper-copy',
        fullName: 'Test Scholar',
        email: 'scholar@example.test',
      );
    addTearDown(state.dispose);

    await _pumpProfile(tester, state);
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(
      find.text('To retake your selfie, ask the administrator.'),
      findsNothing,
    );

    await tester.drag(find.byType(ListView).first, const Offset(0, 500));
    await tester.pumpAndSettle();
    final linkedAccountsShortcut = find.text('Linked accounts');
    await tester.ensureVisible(linkedAccountsShortcut);
    await tester.tap(linkedAccountsShortcut);
    await tester.pumpAndSettle();

    expect(find.byType(LinkedAccountsScreen), findsOneWidget);
    expect(find.text('Accounts you can withdraw to.'), findsNothing);
  });

  testWidgets('confirm password dialog disables Confirm when empty',
      (tester) async {
    _setProfileViewport(tester);
    final state = AppState()
      ..user = AppUser(
        id: 'scholar-password-check',
        fullName: 'Test Scholar',
        email: 'scholar@example.test',
      )
      ..fingerprintRegistered = true;
    addTearDown(state.dispose);

    await _pumpProfile(tester, state);
    final biometricLoginSwitch = find.byType(Switch).first;
    await tester.ensureVisible(biometricLoginSwitch);
    await tester.tap(biometricLoginSwitch);
    await tester.pumpAndSettle();

    final confirmButton = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Confirm'),
    );
    expect(confirmButton.onPressed, isNull);
    expect(find.text('Confirm your password'), findsOneWidget);
  });

  testWidgets('logout dialog has Cancel and Log out without signing out',
      (tester) async {
    _setProfileViewport(tester);
    final state = _LogoutTestAppState()
      ..user = AppUser(
        id: 'scholar-logout-test',
        fullName: 'Test Scholar',
        email: 'scholar@example.test',
      );
    addTearDown(state.dispose);

    await _pumpProfile(tester, state, embedded: true);
    final profileLogout = find.widgetWithText(OutlinedButton, 'Log out');
    await tester.ensureVisible(profileLogout);
    await tester.tap(profileLogout);
    await tester.pumpAndSettle();

    final dialog = find.byType(Dialog);
    expect(
      find.descendant(of: dialog, matching: find.text('Cancel')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('Log out')),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(state.logoutCalls, 0);
    expect(find.text('Log out?'), findsNothing);
  });
}

void _setProfileViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpProfile(
  WidgetTester tester,
  AppState state, {
  bool embedded = false,
}) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        theme: AppTheme.light,
        home: SettingsScreen(embedded: embedded),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openShortcut<T extends Widget>(
  WidgetTester tester,
  String label,
) async {
  final shortcut = find.text(label);
  await tester.drag(find.byType(ListView).first, const Offset(0, -280));
  await tester.pumpAndSettle();
  await tester.ensureVisible(shortcut);
  await tester.tap(shortcut);
  await tester.pumpAndSettle();
  expect(find.byType(T), findsOneWidget);
  Navigator.of(tester.element(find.byType(T))).pop();
  await tester.pumpAndSettle();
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

class _LogoutTestAppState extends AppState {
  int logoutCalls = 0;

  @override
  Future<void> logout() async {
    logoutCalls++;
  }
}
