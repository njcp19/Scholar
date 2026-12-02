import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/screens/signup_screen.dart';
import 'package:scholar_wallet/services/auth_service.dart';
import 'package:scholar_wallet/services/scholarship_catalog_service.dart';
import 'package:scholar_wallet/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Postgrest-like details are replaced with a generic friendly message',
      () {
    final message = friendlySignUpError(
      Exception(
        'PostgrestException: column "suffix" in schema "public" does not exist',
      ),
    );

    expect(
      message,
      'We could not create your account. Please try again. '
      'If this keeps happening, contact the office.',
    );
    expect(message, isNot(contains('Exception')));
    expect(message, isNot(contains('column')));
    expect(message, isNot(contains('schema')));
  });

  testWidgets('server errors stay in the banner and do not invalidate Suffix',
      (tester) async {
    tester.view.physicalSize = const Size(360, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final appState = _SignupAppState(
      _FailingAuthService(
        Exception(
          'PostgrestException: column "suffix" in schema "public" does not exist',
        ),
      ),
    );
    addTearDown(appState.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: appState,
        child: MaterialApp(
          theme: AppTheme.light,
          home: SignupScreen(
            catalogService: _EmptyCatalogService(),
            idPhotoPicker: () async => XFile('/missing-id-photo.jpg'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openSecurityStep(tester);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take photo of ID'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use this photo'));
    await tester.pumpAndSettle();

    const genericMessage =
        'We could not create your account. Please try again. '
        'If this keeps happening, contact the office.';
    expect(find.text(genericMessage), findsOneWidget);
    expect(find.textContaining('PostgrestException'), findsNothing);
    expect(find.textContaining('column'), findsNothing);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    final suffixField = find.byType(TextField).at(3);
    expect(
      tester.widget<TextField>(suffixField).decoration?.errorText,
      isNull,
    );

    await tester.enterText(suffixField, 'Jr.');
    await tester.pumpAndSettle();
    expect(find.text(genericMessage), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _openSecurityStep(WidgetTester tester) async {
  Finder field(int index) => find.byType(TextField).at(index);

  await tester.enterText(field(0), 'Juan');
  await tester.enterText(field(1), 'Dela Cruz');
  await tester.enterText(field(2), '');
  await tester.enterText(field(3), '');
  await tester.ensureVisible(field(4));
  await tester.tap(field(4));
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();

  await tester.enterText(field(5), 'student@example.edu');
  await tester.enterText(field(6), 'password123');
  await tester.ensureVisible(find.text('SCHOLARSHIP'));
  await tester.tap(find.byKey(const ValueKey('scholarship-picker-field')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).last, 'Test scholarship');
  await tester.tap(find.text('Continue'));
  await tester.pumpAndSettle();

  await tester.enterText(field(0), '20243771');
  await tester.enterText(field(1), 'Example University');
  await tester.enterText(field(2), 'Computer Science');
  await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
  await tester.tap(find.byType(DropdownButtonFormField<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.text('1st Year College').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Continue'));
  await tester.pumpAndSettle();

  await tester.enterText(field(0), 'student@example.edu');
  await tester.enterText(field(1), 'password123');
  await tester.tap(find.byType(Checkbox));
  await tester.pumpAndSettle();
}

class _SignupAppState extends ChangeNotifier implements AppState {
  _SignupAppState(this._auth);

  final AuthService _auth;

  @override
  AuthService get auth => _auth;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FailingAuthService implements AuthService {
  _FailingAuthService(this.error);

  final Object error;

  @override
  bool get hasPendingUploadedIdPhoto => false;

  @override
  String friendlyError(Object error) => error.toString();

  @override
  Future<AppUser> signUp({
    required String fullName,
    required String email,
    required String password,
    String? lastName,
    String? firstName,
    String? middleName,
    String? suffix,
    DateTime? birthdate,
    required String studentNumber,
    required String university,
    required String program,
    required String yearLevel,
    required bool declaredScholar,
    required String scholarshipName,
    required File idPhoto,
  }) async {
    throw error;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _EmptyCatalogService implements ScholarshipCatalogService {
  @override
  Future<List<ScholarshipProgramBudget>> getProgramBudgets() async => const [];

  @override
  Future<void> setProgramBudget({
    required String program,
    required double? budget,
  }) async {}

  @override
  Future<List<ScholarshipCatalogItem>> list({
    required bool includeInactive,
  }) async =>
      const [];

  @override
  Future<void> add({required String name}) async {}

  @override
  Future<void> rename({required int id, required String name}) async {}

  @override
  Future<void> setActive({required int id, required bool active}) async {}

  @override
  Future<void> setDetails({
    required int id,
    String? description,
    double? allowanceAmount,
    String? payoutFrequency,
    int? supportFromYear,
    int? supportToYear,
    int? slots,
  }) async {}
}
