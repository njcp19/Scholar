import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart'
    show setupFirebaseCoreMocks;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/screens/login_screen.dart';
import 'package:scholar_wallet/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://localhost:54321',
      publishableKey: 'test-publishable-key',
    );
  });

  testWidgets('login fits 360x640 and 390x844 without overflow',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);

    tester.view.physicalSize = const Size(360, 640);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppState(),
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.3),
            ),
            child: child!,
          ),
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expectResponsiveLoginRow(tester);

    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expectResponsiveLoginRow(tester);

    expect(find.text('Scan to claim'), findsOneWidget);
    expect(find.text('Biometric safe'), findsOneWidget);
    expect(find.text('Track payouts'), findsOneWidget);

    final forgotText = tester.widget<Text>(find.text('Forgot password?'));
    expect(forgotText.style?.fontSize, 14);
    expect(forgotText.style?.fontWeight, FontWeight.w600);
    expect(forgotText.style?.color, AppTheme.primaryBlue);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('login renders the required sign-in content without PHP',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppState(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('EMAIL'), findsOneWidget);
    expect(find.text('PASSWORD'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);
    expect(find.text('Sign up as a scholar'), findsOneWidget);
    final visibleText = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data ?? text.textSpan?.toPlainText() ?? '')
        .join(' ');
    expect(visibleText, isNot(contains('PHP')));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

void expectResponsiveLoginRow(WidgetTester tester) {
  final passwordLabelRect = tester.getRect(find.text('PASSWORD'));
  final forgotRect = tester.getRect(find.text('Forgot password?'));
  final subtitleRect = tester.getRect(
      find.text('Sign in to see your allowance and scan your payout.'));
  final cardTop = tester.getTopLeft(find.text('EMAIL')).dy - 22;
  expect(forgotRect.top, greaterThan(passwordLabelRect.bottom));
  expect(subtitleRect.bottom, lessThanOrEqualTo(cardTop));
  expect(
    forgotRect.right,
    lessThanOrEqualTo(tester.view.physicalSize.width - 20),
  );
}
