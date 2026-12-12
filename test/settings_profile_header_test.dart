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
import 'package:scholar_wallet/screens/settings_screen.dart';
import 'package:scholar_wallet/theme/app_theme.dart';
import 'package:scholar_wallet/widgets/widgets.dart';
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

  testWidgets('scholar identity card fits long details at narrow size',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const fullName =
        'Alexandra Watanabe Scholar Candidate with an Extremely Long Profile Name';
    const email =
        'alexandra.watanabe.scholar.candidate.with.a.long.address@example.edu';
    final state = AppState()
      ..user = AppUser(
        id: 'student-1',
        fullName: fullName,
        email: email,
        scholarshipName: 'Pantawid University Program',
        verificationStatus: VerificationStatus.approved,
        isActive: true,
      );
    addTearDown(state.dispose);

    await tester.pumpWidget(_profileApp(state));
    await tester.pump();

    expect(find.byType(ProfileIdentityCard), findsOneWidget);
    expect(find.text(fullName), findsOneWidget);
    expect(find.text(email), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);
    expect(find.text('Pantawid University Program'), findsOneWidget);
    expect(find.byKey(const ValueKey('profile_hero_avatar')), findsOneWidget);
    expect(tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).size, 88);
    expect(find.text('AN'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin identity card fits long details at narrow size',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const fullName = 'Alexandra Watanabe Administrator With A Very Long Name';
    const email =
        'alexandra.watanabe.administrator.with.a.long.address@example.edu';
    final state = AppState()
      ..user = AppUser(
        id: 'admin-1',
        fullName: fullName,
        email: email,
        role: UserRole.admin,
        isActive: true,
      );
    addTearDown(state.dispose);

    await tester.pumpWidget(_profileApp(state));
    await tester.pump();

    expect(find.byType(ProfileIdentityCard), findsOneWidget);
    expect(find.text(fullName), findsOneWidget);
    expect(find.text(email), findsOneWidget);
    expect(find.text('Administrator'), findsOneWidget);
    expect(find.byKey(const ValueKey('profile_hero_avatar')), findsOneWidget);
    expect(tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).size, 88);
    expect(find.text('A'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Widget _profileApp(AppState state) => ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.3),
          ),
          child: child!,
        ),
        home: const SettingsScreen(),
      ),
    );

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
