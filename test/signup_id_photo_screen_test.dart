import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scholar_wallet/screens/admin/registration_review_screen.dart';
import 'package:scholar_wallet/screens/signup_id_photo_screen.dart';
import 'package:scholar_wallet/theme/app_theme.dart';

void main() {
  testWidgets('ID photo step shows the fifth-step progress and required title',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SignupIdPhotoScreen(onUsePhoto: (_) async => null),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Step 4 of 5 - Photo of your ID'), findsOneWidget);
    expect(find.text('Take a photo of your ID'), findsOneWidget);
    for (var index = 1; index <= 5; index++) {
      expect(
        find.byKey(Key('signup-progress-segment-$index')),
        findsOneWidget,
      );
    }
    expect(find.text('Take photo of ID'), findsOneWidget);
    expect(find.text('Use this photo'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Use this photo is the only forward action and keeps retry photo',
      (tester) async {
    var submitCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SignupIdPhotoScreen(
          initialPhoto: File('missing-id-photo-preview.jpg'),
          onUsePhoto: (_) async {
            submitCount++;
            return 'Try again.';
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Photo ready'), findsOneWidget);
    expect(find.text('Check your photo'), findsOneWidget);
    expect(find.text('Use this photo'), findsOneWidget);
    expect(find.text('Retake'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
    expect(find.text('Create Account'), findsNothing);
    expect(find.text('Take photo of ID'), findsNothing);

    await tester.tap(find.text('Use this photo'));
    await tester.pumpAndSettle();

    expect(submitCount, 1);
    expect(find.text('Try again.'), findsOneWidget);
    expect(find.text('Photo ready'), findsOneWidget);
    expect(find.text('Use this photo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin review shows the legacy no-ID state', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: RegistrationIdPhotoSection(
            path: null,
            signedUrl: null,
            onOpen: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ID PHOTO'), findsOneWidget);
    expect(find.text('No ID uploaded'), findsOneWidget);
  });
}
