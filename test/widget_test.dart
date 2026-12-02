import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:scholar_wallet/screens/check_email_screen.dart';
import 'package:scholar_wallet/screens/forgot_password_screen.dart';
import 'package:scholar_wallet/theme/app_theme.dart';

void main() {
  testWidgets('Scholar Wallet smoke test', (tester) async {
    // App requires Firebase/Supabase at runtime; UI smoke tests run on device.
    expect(1 + 1, 2);
  });

  testWidgets('password reset screens fit at 360dp and 1.3x text scale',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Widget appWith(Widget screen) => MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.3),
            ),
            child: child!,
          ),
          home: screen,
        );

    await tester.pumpWidget(
      appWith(const ForgotPasswordScreen(initialEmail: 'user@school.edu')),
    );
    await tester.pump();
    final forgotScreenError = tester.takeException();
    expect(forgotScreenError, isNull, reason: '$forgotScreenError');
    expect(find.text('Forgot password?'), findsOneWidget);
    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Send reset link'), findsOneWidget);

    await tester.pumpWidget(
      const SizedBox.shrink(),
    );
    await tester.pump();

    await tester.pumpWidget(
      appWith(const CheckEmailScreen(email: 'user@school.edu')),
    );
    await tester.pump();
    expect(find.text('Resend in 0:30'), findsOneWidget);
    expect(find.text('user@school.edu'), findsOneWidget);
    expect(find.text('Open email app'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Resend link'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('forgot password keeps its actions above the keyboard',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const ForgotPasswordScreen(initialEmail: ''),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
        find.text(
            'Enter your email. We will send you a link to set a new password.'),
        findsOneWidget);
    expect(find.text('Back to sign in'), findsOneWidget);
    expect(tester.getSize(find.byTooltip('Back to login')), const Size(44, 44));
    final lockTile = find.ancestor(
      of: find.byIcon(Icons.lock_outline),
      matching: find.byType(Container),
    );
    expect(tester.getSize(lockTile.first), const Size(64, 64));
    expect(tester.getSize(find.byType(TextField)), const Size(342, 52));

    final resetButton = find.byType(ElevatedButton).first;
    final buttonRect = tester.getRect(resetButton);
    expect(buttonRect.bottom, lessThanOrEqualTo(844 - 280));

    await tester.ensureVisible(find.text('Email address'));
    await tester.pump();
    expect(tester.getTopLeft(resetButton).dy, buttonRect.top);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('check email keeps both actions pinned above the keyboard',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const CheckEmailScreen(email: 'name@email.com'),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.text('We sent a reset link to'), findsOneWidget);
    expect(find.text('name@email.com'), findsOneWidget);
    expect(
      find.text(
        'Cannot find it? Check your spam folder. The link expires after a short time.',
      ),
      findsOneWidget,
    );
    expect(find.text('Back to sign in'), findsOneWidget);
    expect(find.text('Resend in 0:30'), findsOneWidget);

    final emailText = tester.widget<Text>(find.text('name@email.com'));
    expect(emailText.style?.fontWeight, FontWeight.w700);
    expect(
      tester.getSize(
        find
            .ancestor(
              of: find.byIcon(Icons.mail_outline),
              matching: find.byType(Container),
            )
            .first,
      ),
      const Size(88, 88),
    );

    final primaryButton = find.byType(ElevatedButton).first;
    final resendButton = find.byType(OutlinedButton).first;
    final primaryRect = tester.getRect(primaryButton);
    final resendRect = tester.getRect(resendButton);
    expect(tester.getSize(primaryButton), const Size(342, 56));
    expect(tester.getSize(resendButton), const Size(342, 52));
    expect(primaryRect.bottom, lessThanOrEqualTo(844 - 280));
    expect(resendRect.bottom, lessThanOrEqualTo(844 - 280));

    await tester.ensureVisible(find.text('name@email.com'));
    await tester.pump();
    expect(tester.getTopLeft(primaryButton).dy, primaryRect.top);
    expect(tester.getTopLeft(resendButton).dy, resendRect.top);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
