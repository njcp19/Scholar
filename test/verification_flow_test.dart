import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/services/qr_service.dart';
import 'package:scholar_wallet/screens/payout_confirmation_screen.dart';
import 'package:scholar_wallet/screens/verification_screen.dart';
import 'package:scholar_wallet/theme/app_theme.dart';

Map<String, dynamic> profile(
        {String status = 'pending',
        bool active = false,
        String role = 'scholar'}) =>
    {
      'id': 'student-1',
      'full_name': 'Test Scholar',
      'email': 'test@school.edu',
      'verification_status': status,
      'is_active': active,
      'role': role,
      'declared_scholar': true,
      'scholarship_name': 'School Merit Award',
    };

void main() {
  group('registration eligibility', () {
    for (final status in [
      'pending',
      'under_review',
      'needs_info',
      'rejected'
    ]) {
      test(
          '$status cannot receive allowance even if active was incorrectly set',
          () {
        expect(
            AppUser.fromMap(profile(status: status, active: true))
                .canReceiveAllowance,
            false);
      });
    }
    test('approved and active scholar can receive allowance', () {
      expect(
          AppUser.fromMap(profile(status: 'approved', active: true))
              .canReceiveAllowance,
          true);
    });
    test('approved but suspended scholar cannot receive', () {
      expect(AppUser.fromMap(profile(status: 'approved')).canReceiveAllowance,
          false);
    });
    test('admin is not a scholar payout recipient', () {
      expect(
          AppUser.fromMap(
                  profile(status: 'approved', active: true, role: 'admin'))
              .canReceiveAllowance,
          false);
    });
    test('old profile without verification fields fails closed', () {
      expect(
          AppUser.fromMap(
                  {'id': 'old', 'full_name': 'Legacy', 'is_active': true})
              .canReceiveAllowance,
          false);
    });
    test('unknown status fails closed', () {
      expect(
          AppUser.fromMap(profile(status: 'anything', active: true))
              .canReceiveAllowance,
          false);
    });
    test('database status round trips', () {
      for (final status in VerificationStatus.values) {
        expect(verificationStatusFrom(status.databaseValue), status);
      }
    });
    test('scholar declarations stay distinct from verified status', () {
      final user = AppUser.fromMap(profile());
      expect(user.declaredScholar, true);
      expect(user.scholarshipName, 'School Merit Award');
      expect(user.canReceiveAllowance, false);
    });
  });

  group('selfie profile fields', () {
    test('older profile defaults to no selfie and no retake request', () {
      final user = AppUser.fromMap(profile());
      expect(user.selfiePath, isNull);
      expect(user.selfieSubmittedAt, isNull);
      expect(user.selfieRetakeAllowed, isFalse);
    });

    group('ID photo profile fields', () {
      test('older profile defaults to no ID photo', () {
        final user = AppUser.fromMap(profile());
        expect(user.idPhotoPath, isNull);
        expect(user.idPhotoSubmittedAt, isNull);
      });

      test('maps submitted ID photo fields', () {
        final submittedAt = DateTime.parse('2026-11-19T10:30:00Z');
        final user = AppUser.fromMap({
          ...profile(),
          'id_photo_path': 'student-1/id/123.jpg',
          'id_photo_submitted_at': submittedAt.toIso8601String(),
        });

        expect(user.idPhotoPath, 'student-1/id/123.jpg');
        expect(user.idPhotoSubmittedAt, submittedAt);
      });
    });

    test('maps submitted selfie fields', () {
      final submittedAt = DateTime.parse('2026-11-19T10:30:00Z');
      final user = AppUser.fromMap({
        ...profile(),
        'selfie_path': 'student-1/123.jpg',
        'selfie_submitted_at': submittedAt.toIso8601String(),
        'selfie_retake_allowed': true,
      });

      expect(user.selfiePath, 'student-1/123.jpg');
      expect(user.selfieSubmittedAt, submittedAt);
      expect(user.selfieRetakeAllowed, isTrue);
    });
  });

  group('payout QR vs event QR', () {
    const payload = ClaimQrPayload(
        token: '1234567890abcdefghijklmnopqrstuv',
        claimId: '12',
        scholarId: 'student-1',
        amount: 5000);
    test('valid payout payload round trips', () {
      final result = ClaimQrPayload.tryParse(payload.encode());
      expect(result?.token, payload.token);
      expect(result?.claimId, '12');
      expect(result?.amount, 5000);
    });
    test('generated claim QR is understood by scanner', () {
      final c = AllowanceClaim(
          id: '12',
          batchId: 'b',
          batchTitle: 'Allowance',
          scholarId: 'student-1',
          scholarName: 'Scholar',
          amount: 5000,
          token: payload.token);
      expect(ClaimQrPayload.tryParse(c.qrPayload)?.token, payload.token);
    });
    test('attendance and generic event QR rejected', () {
      expect(
          ClaimQrPayload.tryParse(
              '{"t":"event_attendance_v1","tok":"${payload.token}"}'),
          null);
      expect(ClaimQrPayload.tryParse('https://example.org/events/123'), null);
    });
    test('empty token rejected', () {
      expect(
          ClaimQrPayload.tryParse('{"t":"scholar_wallet_claim_v1","tok":""}'),
          null);
    });
    test('invalid JSON and empty input rejected', () {
      for (final text in ['', '  ', '{bad}', '[1,2]', '123']) {
        expect(ClaimQrPayload.tryParse(text), null);
      }
    });
    test('printed 32-character code supported', () {
      expect(ClaimQrPayload.tryParse(payload.token)?.token, payload.token);
    });
  });

  const claim = _ClaimFixture();
  testWidgets(
      'amount, scholarship, payout details and biometric action are visible',
      (tester) async {
    final state = _VerificationFixtureAppState(
      AppUser.fromMap({
        ...profile(),
        'scholarship_name': 'Pantawid University Program',
      }),
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: ChangeNotifierProvider<AppState>.value(
          value: state,
          child: PayoutConfirmationScreen(claim: claim.build()),
        )));
    expect(find.text('Confirm payout'), findsOneWidget);
    expect(find.text('YOU WILL RECEIVE'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Amount to receive, PHP 5,000.00'),
      findsOneWidget,
    );
    expect(find.text('Pantawid University Program'), findsOneWidget);
    expect(find.text('Payout'), findsOneWidget);
    expect(find.text('October Allowance'), findsOneWidget);
    expect(find.text('Scanned from'), findsOneWidget);
    expect(find.text("Administrator's QR"), findsOneWidget);
    expect(find.text('Confirm with biometrics'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('cancel returns false without confirming receipt',
      (tester) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () async {
                      result = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                              builder: (_) => PayoutConfirmationScreen(
                                  claim: claim.build())));
                    },
                    child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result, false);
  });

  testWidgets(
      'continue requests biometrics without claiming payout on amount screen',
      (tester) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () async {
                      result = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                              builder: (_) => PayoutConfirmationScreen(
                                  claim: claim.build())));
                    },
                    child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm with biometrics'));
    await tester.pumpAndSettle();
    expect(result, true);
  });

  testWidgets('payout confirmation fits 320dp at 1.3 text scale',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.3),
          ),
          child: child!,
        ),
        home: PayoutConfirmationScreen(claim: claim.build()),
      ),
    );
    await tester.pump();

    expect(find.text('YOU WILL RECEIVE'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.text('Payout'), findsOneWidget);
    expect(find.text('Scanned from'), findsOneWidget);
    expect(find.text('Confirm with biometrics'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pending verification shows the current review progress',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _VerificationFixtureAppState(
      AppUser.fromMap({
        ...profile(),
        'verification_status': 'pending',
        'selfie_path': 'student-1/selfie.jpg',
        'selfie_retake_allowed': false,
      }),
    );
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const VerificationScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Verification'), findsOneWidget);
    expect(find.text('Pending review'), findsOneWidget);
    expect(find.text('We are reviewing your registration'), findsOneWidget);
    expect(
      find.text(
        'You can use your wallet once the administrator approves it. '
        'We will notify you.',
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(find.text('Decision'), 120);
    expect(find.text('PROGRESS'), findsOneWidget);
    expect(find.text('Registration submitted'), findsOneWidget);
    expect(find.text('Details and selfie received'), findsOneWidget);
    expect(find.text('Administrator review'), findsOneWidget);
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('Decision'), findsOneWidget);
    expect(
      find.text('Approved, or we ask for more information'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(find.text('YOUR SCHOLARSHIP'), 120);
    expect(find.text('School Merit Award'), findsOneWidget);
    expect(find.text('Log out'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.widgetWithText(OutlinedButton, 'Log out')).dy,
      lessThanOrEqualTo(640 - 28),
    );
    expect(find.textContaining('Then: Payout QR'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('verification headers use TabTitle below the safe area',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(top: 32);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);

    final states = [
      ('pending', 'We are reviewing your registration'),
      ('needs_info', 'We need a little more from you'),
      ('rejected', 'Your application was not approved'),
    ];
    double? expectedTitleTop;

    for (final (status, headline) in states) {
      final state = _VerificationFixtureAppState(
        AppUser.fromMap({
          ...profile(status: status),
          'selfie_path': 'student-1/selfie.jpg',
          'selfie_retake_allowed': false,
        }),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const VerificationScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final titleFinder = find.text('Verification');
      expect(titleFinder, findsOneWidget);
      final title = tester.widget<Text>(titleFinder);
      expect(title.style?.fontWeight, FontWeight.w700);
      expect(title.style?.fontSize, 26);

      final mediaPaddingTop =
          MediaQuery.of(tester.element(find.byType(VerificationScreen)))
              .padding
              .top;
      final titleTop = tester.getTopLeft(titleFinder).dy;
      expect(titleTop, greaterThan(mediaPaddingTop));
      expect(titleTop, mediaPaddingTop + 28);
      expectedTitleTop ??= titleTop;
      expect(titleTop, expectedTitleTop);

      final headlineStyle = tester.widget<Text>(find.text(headline)).style;
      expect(headlineStyle?.fontSize, 22);
      expect(headlineStyle?.fontWeight, FontWeight.w700);
      expect(headlineStyle?.height, 1.3);

      await tester.pumpWidget(const SizedBox.shrink());
      state.dispose();
    }

    expect(tester.takeException(), isNull);
  });

  testWidgets('pending verification hides an empty scholarship card',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _VerificationFixtureAppState(
      AppUser.fromMap({
        ...profile(),
        'scholarship_name': '',
        'selfie_path': 'student-1/selfie.jpg',
      }),
    );
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const VerificationScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('YOUR SCHOLARSHIP'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rejected outcome shows its note and available actions',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const note = 'The submitted documents do not confirm your eligibility.';
    final state = _VerificationFixtureAppState(
      AppUser.fromMap({
        ...profile(status: 'rejected'),
        'selfie_path': 'student-1/selfie.jpg',
        'review_notes': note,
      }),
    );
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const VerificationScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Not approved'), findsOneWidget);
    expect(find.text('Your application was not approved'), findsOneWidget);
    expect(
      find.text(
        'The administrator reviewed your details and could not approve them this time.',
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(find.text('NOTE FROM ADMINISTRATOR'), 120);
    expect(find.text(note), findsOneWidget);
    expect(find.text('Contact the office'), findsNothing);
    expect(find.text('Sign out'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('information-required outcome shows the loaded note and action',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const note = 'Please attach a copy of your current enrollment form.';
    final state = _VerificationFixtureAppState(
      AppUser.fromMap({
        ...profile(status: 'needs_info'),
        'selfie_path': 'student-1/selfie.jpg',
        'review_notes': note,
      }),
    );
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const VerificationScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Action needed'), findsOneWidget);
    expect(find.text('We need a little more from you'), findsOneWidget);
    expect(
      find.text('Please update your details and send them again.'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(find.text('WHAT TO FIX'), 120);
    expect(find.text(note), findsOneWidget);
    expect(find.text('Update my details'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('information-required outcome hides an empty admin note',
      (tester) async {
    final state = _VerificationFixtureAppState(
      AppUser.fromMap({
        ...profile(status: 'needs_info'),
        'selfie_path': 'student-1/selfie.jpg',
      }),
    );
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const VerificationScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('WHAT TO FIX'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('needs-info screen and resubmit omit scholarship reference',
      (tester) async {
    final referenceText = find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          (widget.data?.toLowerCase().contains('reference') == true ||
              widget.data?.toLowerCase().contains('award id') == true),
    );
    final state = _VerificationFixtureAppState(
      AppUser.fromMap({
        ...profile(status: 'needs_info'),
        'scholarship_reference': 'AWARD-2026-123',
      }),
    );
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const VerificationScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(referenceText, findsNothing);
    expect(find.text('AWARD-2026-123'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Update requested information'),
      200,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Update requested information'));
    await tester.pumpAndSettle();

    expect(find.text('Update verification details'), findsOneWidget);
    expect(referenceText, findsNothing);
    expect(find.text('AWARD-2026-123'), findsNothing);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('inactive approved scholar sees inactive payout access',
      (tester) async {
    final state = _VerificationFixtureAppState(
      AppUser.fromMap({
        ...profile(status: 'approved'),
        'selfie_path': 'student-1/selfie.jpg',
      }),
    );
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const VerificationScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.textContaining('payout access is currently inactive.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

class _VerificationFixtureAppState extends ChangeNotifier implements AppState {
  _VerificationFixtureAppState(this.user);

  @override
  AppUser? user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ClaimFixture {
  const _ClaimFixture();
  AllowanceClaim build() => AllowanceClaim(
      id: '12',
      batchId: 'batch-1',
      batchTitle: 'October Allowance',
      scholarId: 'student-1',
      scholarName: 'Test Scholar',
      amount: 5000,
      token: '1234567890abcdefghijklmnopqrstuv');
}
