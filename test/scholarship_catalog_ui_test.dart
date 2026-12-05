import 'dart:ui' show CheckedState;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scholar_wallet/screens/admin/scholarship_programs_screen.dart';
import 'package:scholar_wallet/screens/scholarship_details_screen.dart';
import 'package:scholar_wallet/screens/signup_screen.dart';
import 'package:scholar_wallet/services/scholarship_catalog_service.dart';
import 'package:scholar_wallet/theme/app_theme.dart';
import 'package:scholar_wallet/widgets/widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('signup picker selects catalog value at narrow scaled size',
      (tester) async {
    _setViewport(tester);
    final service = _FakeScholarshipCatalogService(
      programs: [
        const ScholarshipCatalogItem(
          id: 1,
          name: 'Test-only selectable program',
          isActive: true,
          description: 'Description for test scholarship',
          allowanceAmount: 1250.5,
          payoutFrequency: 'monthly',
          supportFromYear: 1,
          supportToYear: 4,
          slots: 12,
          slotsTaken: 5,
        ),
      ],
    );

    await tester.pumpWidget(_app(SignupScreen(catalogService: service)));
    await tester.ensureVisible(find.text('SCHOLARSHIP'));
    await tester.tap(find.byKey(const ValueKey('scholarship-picker-field')));
    await tester.pumpAndSettle();

    expect(find.text('Choose your scholarship'), findsOneWidget);
    await tester.tap(find.text('Test-only selectable program'));
    await tester.pumpAndSettle();

    expect(find.text('Scholarship details'), findsOneWidget);
    expect(find.text('Description for test scholarship'), findsOneWidget);
    expect(find.text('PHP 1,250.50'), findsOneWidget);
    expect(find.text('Paid every month'), findsOneWidget);
    expect(find.text('1st to 4th year'), findsOneWidget);
    expect(find.text('7 slots open'), findsOneWidget);
    expect(find.text('ABOUT THIS PROGRAM'), findsOneWidget);
    expect(find.text('Continue with this scholarship'), findsOneWidget);
    expect(find.text('Choose another'), findsOneWidget);
    await tester.tap(find.text('Continue with this scholarship'));
    await tester.pumpAndSettle();

    expect(find.text('Choose your scholarship'), findsOneWidget);
    expect(find.text('Pick the one you already belong to.'), findsOneWidget);
    expect(find.text('Test-only selectable program'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('Test-only selectable program'), findsOneWidget);
    expect(service.includeInactiveValues, [false]);
    final selectedField = find.byKey(
      const ValueKey('scholarship-picker-field'),
    );
    final selectedDecoration = tester
        .widget<InputDecorator>(
          find.descendant(
            of: selectedField,
            matching: find.byType(InputDecorator),
          ),
        )
        .decoration;
    final selectedBorder =
        selectedDecoration.enabledBorder! as OutlineInputBorder;
    expect(selectedBorder.borderSide.color, const Color(0xFF1E5AA8));
    expect(selectedBorder.borderSide.width, 1.5);
    final selectedName = tester.widget<Text>(
      find.descendant(
        of: selectedField,
        matching: find.text('Test-only selectable program'),
      ),
    );
    expect(selectedName.style?.fontWeight, FontWeight.w600);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scholarship picker keeps one selected radio after details',
      (tester) async {
    _setViewport(tester);
    final service = _FakeScholarshipCatalogService(
      programs: const [
        ScholarshipCatalogItem(id: 1, name: 'First program', isActive: true),
        ScholarshipCatalogItem(id: 2, name: 'Second program', isActive: true),
      ],
    );
    await tester.pumpWidget(_app(SignupScreen(catalogService: service)));
    await tester.ensureVisible(find.text('SCHOLARSHIP'));
    await tester.tap(find.byKey(const ValueKey('scholarship-picker-field')));
    await tester.pumpAndSettle();

    await _chooseInDetails(tester, 'First program');
    expect(_optionChecked(tester, 1), isTrue);
    expect(_selectedOptionCount(tester), 1);

    await _chooseInDetails(tester, 'Second program');
    expect(_optionChecked(tester, 1), isFalse);
    expect(_optionChecked(tester, 2), isTrue);
    expect(_selectedOptionCount(tester), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unselected Done preserves dismiss-without-selection behavior',
      (tester) async {
    _setViewport(tester);
    final service = _FakeScholarshipCatalogService(
      programs: const [
        ScholarshipCatalogItem(id: 1, name: 'First program', isActive: true),
      ],
    );
    await tester.pumpWidget(_app(SignupScreen(catalogService: service)));
    await tester.ensureVisible(find.text('SCHOLARSHIP'));
    await tester.tap(find.byKey(const ValueKey('scholarship-picker-field')));
    await tester.pumpAndSettle();

    expect(find.text('Select one to continue.'), findsOneWidget);
    final doneButton = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Done'),
    );
    expect(doneButton.onPressed, isNotNull);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('Choose your scholarship'), findsNothing);
    expect(find.text('First program'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scholarship picker fits at 360 by 640 with a long list',
      (tester) async {
    _setViewport(tester);
    final service = _FakeScholarshipCatalogService(
      programs: List<ScholarshipCatalogItem>.generate(
        12,
        (index) => ScholarshipCatalogItem(
          id: index + 1,
          name: 'Scholarship program ${index + 1}',
          isActive: true,
        ),
      ),
    );
    await tester.pumpWidget(_app(SignupScreen(catalogService: service)));
    await tester.ensureVisible(find.text('SCHOLARSHIP'));
    await tester.tap(find.byKey(const ValueKey('scholarship-picker-field')));
    await tester.pumpAndSettle();

    expect(find.text('Choose your scholarship'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(tester.getBottomRight(find.text('Done')).dy, lessThanOrEqualTo(640));
    expect(find.byType(ListView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signup scholarship details hide unavailable program details',
      (tester) async {
    _setViewport(tester);
    await tester.pumpWidget(
      _app(
        const ScholarshipDetailsScreen(
          program: ScholarshipCatalogItem(
            id: 2,
            name: 'Unspecified scholarship',
            isActive: true,
          ),
        ),
      ),
    );

    expect(find.text('Not set'), findsOneWidget);
    expect(find.text('ABOUT THIS PROGRAM'), findsNothing);
    expect(find.text('SUPPORT'), findsNothing);
    expect(find.text('Paid every month'), findsNothing);
    expect(
      find.text(
        'Your registration will be reviewed by the administrator. '
        'Choosing a program does not guarantee approval.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('scholarship details fit in dark theme at enlarged text',
      (tester) async {
    _setViewport(tester);
    await tester.pumpWidget(
      _app(
        const ScholarshipDetailsScreen(
          program: ScholarshipCatalogItem(
            id: 4,
            name: 'Dark-theme scholarship',
            isActive: true,
            description: 'A program description that wraps at larger text.',
            allowanceAmount: 1250.5,
            payoutFrequency: 'monthly',
            supportFromYear: 1,
            supportToYear: 4,
            slots: 12,
            slotsTaken: 5,
          ),
        ),
        theme: ThemeData.dark(),
      ),
    );

    expect(find.text('Scholarship details'), findsOneWidget);
    expect(find.text('Dark-theme scholarship'), findsOneWidget);
    expect(find.text('ABOUT THIS PROGRAM'), findsOneWidget);
    expect(find.text('Continue with this scholarship'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signup scholarship slots never show a negative remainder',
      (tester) async {
    _setViewport(tester);
    await tester.pumpWidget(
      _app(
        const ScholarshipDetailsScreen(
          program: ScholarshipCatalogItem(
            id: 3,
            name: 'Filled scholarship',
            isActive: true,
            slots: 5,
            slotsTaken: 8,
          ),
        ),
      ),
    );

    expect(find.text('0 slots open'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signup falls back to manual entry for empty or unavailable list',
      (tester) async {
    _setViewport(tester);

    for (final service in [
      _FakeScholarshipCatalogService(),
      _FakeScholarshipCatalogService(failList: true),
    ]) {
      await tester.pumpWidget(_app(SignupScreen(catalogService: service)));
      await tester.ensureVisible(find.text('SCHOLARSHIP'));
      await tester.tap(find.byKey(const ValueKey('scholarship-picker-field')));
      await tester.pumpAndSettle();

      expect(find.text('SCHOLARSHIP'), findsOneWidget);
      expect(find.text('Choose your scholarship'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('admin can add, rename, and toggle a program at narrow size',
      (tester) async {
    _setViewport(tester);
    final service = _FakeScholarshipCatalogService();
    await tester.pumpWidget(
      _app(ScholarshipProgramsScreen(catalogService: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('No programs yet'), findsOneWidget);
    expect(find.text('Add a program for students to choose from.'),
        findsOneWidget);
    expect(service.budgetCalls, 1);
    await tester.tap(find.text('Add program'));
    await tester.pumpAndSettle();
    expect(find.text('Use the official name, as students know it.'),
        findsOneWidget);
    expect(find.text('Add program'), findsWidgets);
    expect(find.text('PROGRAM NAME'), findsOneWidget);
    expect(find.text('Program name'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(
      find.text('2 to 80 characters. Each name can be listed once.'),
      findsOneWidget,
    );
    final addNameField = tester.widget<TextField>(find.byType(TextField));
    expect(
      (addNameField.decoration!.focusedBorder! as OutlineInputBorder)
          .borderSide
          .width,
      1.5,
    );
    await tester.enterText(find.byType(TextField), 'Test-only program');
    await tester.tap(find.text('Save program'));
    await tester.pumpAndSettle();

    expect(find.text('Test-only program'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(service.addedNames, ['Test-only program']);

    await tester.tap(find.byTooltip('Rename scholarship'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Renamed test-only program');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Renamed test-only program'), findsOneWidget);
    expect(service.renamedNames, ['Renamed test-only program']);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Inactive'), findsOneWidget);
    expect(service.activeChanges, [false]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('program cards show active details and inactive caption',
      (tester) async {
    _setViewport(tester, width: 390, height: 844);
    final service = _FakeScholarshipCatalogService(
      programs: const [
        ScholarshipCatalogItem(
          id: 1,
          name: 'Pantawid University Program',
          isActive: true,
          allowanceAmount: 1500,
          payoutFrequency: 'monthly',
          supportFromYear: 1,
          supportToYear: 4,
          slots: 50,
          slotsTaken: 30,
        ),
        ScholarshipCatalogItem(
          id: 2,
          name: 'CHED Merit Scholarship',
          isActive: true,
          slots: 40,
          slotsTaken: 12,
        ),
        ScholarshipCatalogItem(
          id: 3,
          name: 'Inactive program',
          isActive: false,
        ),
      ],
      budgets: const [
        ScholarshipProgramBudget(
          programName: 'Pantawid University Program',
          programBudget: 100000,
          budgetUsed: 44500,
          budgetRemaining: 55500,
        ),
      ],
    );
    await tester.pumpWidget(
      _app(ScholarshipProgramsScreen(catalogService: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Scholarship Programs'), findsOneWidget);
    expect(find.text('Active'), findsNWidgets(2));
    expect(find.text('Inactive'), findsOneWidget);
    expect(find.text('ALLOWANCE'), findsNWidgets(2));
    expect(find.text('PHP 1,500.00 / month'), findsOneWidget);
    expect(find.text('BUDGET LEFT'), findsOneWidget);
    expect(find.text('PHP 55,500.00'), findsOneWidget);
    expect(find.text('Not set'), findsOneWidget);
    expect(find.text('BUDGET'), findsOneWidget);
    expect(find.text('No budget'), findsOneWidget);
    expect(find.text('30 of 50 slots - 1st to 4th year'), findsOneWidget);
    expect(
      find.text(
        'Not shown in sign-up. Existing scholars keep their record.',
      ),
      findsOneWidget,
    );
    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
    expect(find.text('Add program'), findsOneWidget);

    await tester.tap(find.text('Pantawid University Program'));
    await tester.pumpAndSettle();
    expect(find.text('Program details'), findsOneWidget);
  });

  testWidgets('program details hides budget progress when no budget is set',
      (tester) async {
    _setViewport(tester, width: 390, height: 844);
    final service = _FakeScholarshipCatalogService(
      programs: const [
        ScholarshipCatalogItem(
          id: 11,
          name: 'No limit program',
          isActive: true,
        ),
      ],
    );
    await tester.pumpWidget(
      _app(ScholarshipProgramsScreen(catalogService: service)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('No limit program'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('BUDGET USE'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('No budget set'), findsWidgets);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin validates and saves program details with the catalog',
      (tester) async {
    _setViewport(tester, height: 800);
    final service = _FakeScholarshipCatalogService(
      programs: [
        const ScholarshipCatalogItem(
          id: 8,
          name: 'Details test program',
          isActive: true,
          allowanceAmount: 1500,
          payoutFrequency: 'monthly',
          supportFromYear: 1,
          supportToYear: 4,
          slots: 12,
          slotsTaken: 2,
        ),
      ],
      budgets: const [
        ScholarshipProgramBudget(
          programName: 'Details test program',
          programBudget: 60000,
          budgetUsed: 4500,
          budgetRemaining: 55500,
        ),
      ],
    );
    await tester.pumpWidget(
      _app(ScholarshipProgramsScreen(catalogService: service)),
    );
    await tester.pumpAndSettle();
    expect(service.listCalls, 1);

    await tester.tap(find.text('Details test program'));
    await tester.pumpAndSettle();
    expect(find.text('Program details'), findsOneWidget);
    expect(find.text('Details test program'), findsOneWidget);
    expect(find.text('DESCRIPTION'), findsOneWidget);
    expect(find.text('ALLOWANCE (PHP)'), findsOneWidget);
    expect(find.text('PAID'), findsOneWidget);
    expect(find.text('Monthly'), findsOneWidget);
    expect(find.text('SUPPORT FROM'), findsOneWidget);
    expect(find.text('SUPPORT TO'), findsOneWidget);
    expect(find.text('SLOTS'), findsOneWidget);
    expect(find.text('PROGRAM BUDGET (PHP)'), findsOneWidget);
    expect(find.text('Leave empty for no limit.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('BUDGET USE'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('BUDGET USE'), findsOneWidget);
    expect(find.text('PHP 4,500.00'), findsOneWidget);
    expect(find.text('PHP 55,500.00'), findsOneWidget);
    expect(find.text('2 of 12'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 1000));
    await tester.pumpAndSettle();

    final description = List.filled(601, 'D').join();
    final descriptionField = find.byKey(const ValueKey('program-description'));
    await tester.scrollUntilVisible(
      descriptionField,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(descriptionField, description);
    expect(
      tester.widget<TextField>(descriptionField).controller!.text.length,
      600,
    );

    final allowanceField = find.byKey(const ValueKey('program-allowance'));
    await tester.scrollUntilVisible(
      allowanceField,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(allowanceField, '1250.50');

    final frequency = find.byKey(
      const ValueKey('program-frequency-semester'),
    );
    await tester.scrollUntilVisible(
      frequency,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(frequency);
    await tester.pumpAndSettle();

    final supportFrom = find.byKey(const ValueKey('program-support-from'));
    await tester.scrollUntilVisible(
      supportFrom,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(supportFrom);
    await tester.pumpAndSettle();
    await tester.tap(find.text('4th year').last);
    await tester.pumpAndSettle();

    final supportTo = find.byKey(const ValueKey('program-support-to'));
    await tester.scrollUntilVisible(
      supportTo,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(supportTo);
    await tester.pumpAndSettle();
    await tester.tap(find.text('3rd year'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(
      find.text('End year cannot be before start year.'),
      findsOneWidget,
    );
    expect(service.detailUpdates, isEmpty);

    await tester.scrollUntilVisible(
      supportTo,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(supportTo);
    await tester.pumpAndSettle();
    await tester.tap(find.text('4th year').last);
    await tester.pumpAndSettle();

    final slotsField = find.byKey(const ValueKey('program-slots'));
    await tester.scrollUntilVisible(
      slotsField,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(slotsField, '20');
    await tester.scrollUntilVisible(
      find.text('2 of 12'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('2 of 12'), findsOneWidget);
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(service.detailUpdates, hasLength(1));
    expect(service.detailUpdates.single, {
      'id': 8,
      'description': List.filled(600, 'D').join(),
      'allowanceAmount': 1250.5,
      'payoutFrequency': 'semester',
      'supportFromYear': 4,
      'supportToYear': 4,
      'slots': 20,
    });
    expect(service.listCalls, 2);
    expect(tester.takeException(), isNull);
  });

  test('catalog items accept responses without optional details', () {
    final item = ScholarshipCatalogItem.fromMap({
      'id': 9,
      'name': 'Legacy program',
      'is_active': true,
    });

    expect(item.description, isNull);
    expect(item.allowanceAmount, isNull);
    expect(item.payoutFrequency, isNull);
    expect(item.supportFromYear, isNull);
    expect(item.supportToYear, isNull);
    expect(item.slots, isNull);
    expect(item.slotsTaken, 0);

    final detailedItem = ScholarshipCatalogItem.fromMap({
      'id': 10,
      'name': 'Detailed program',
      'is_active': true,
      'description': 'Program details',
      'allowance_amount': 1250.5,
      'payout_frequency': 'semester',
      'support_from_year': 1,
      'support_to_year': 4,
      'slots': 20,
      'slots_taken': 7,
    });
    expect(detailedItem.description, 'Program details');
    expect(detailedItem.allowanceAmount, 1250.5);
    expect(detailedItem.payoutFrequency, 'semester');
    expect(detailedItem.supportFromYear, 1);
    expect(detailedItem.supportToYear, 4);
    expect(detailedItem.slots, 20);
    expect(detailedItem.slotsTaken, 7);
  });

  testWidgets('long program names stay clear of controls at compact size',
      (tester) async {
    _setViewport(tester, width: 320);
    final spacedName =
        '${List<String>.filled(5, 'Scholarship').join(' ')} awards program';
    final singleWordName = List<String>.filled(60, 'W').join();
    final service = _FakeScholarshipCatalogService(
      programs: [
        ScholarshipCatalogItem(id: 1, name: spacedName, isActive: true),
        ScholarshipCatalogItem(id: 2, name: singleWordName, isActive: true),
        const ScholarshipCatalogItem(
          id: 3,
          name: 'Short award',
          isActive: true,
        ),
      ],
    );
    await tester.pumpWidget(
      _app(ScholarshipProgramsScreen(catalogService: service)),
    );
    await tester.pumpAndSettle();

    for (final name in [spacedName, singleWordName, 'Short award']) {
      final nameFinder = find.text(name);
      expect(nameFinder, findsOneWidget);
      final cardFinder = find
          .ancestor(
            of: nameFinder,
            matching: find.byType(AppCard),
          )
          .first;
      final editFinder = find.descendant(
        of: cardFinder,
        matching: find.byTooltip('Rename scholarship'),
      );
      final switchFinder = find.descendant(
        of: cardFinder,
        matching: find.byType(Switch),
      );

      expect(tester.widget<Text>(nameFinder).maxLines, 2);
      expect(tester.getTopRight(nameFinder).dx,
          lessThanOrEqualTo(tester.getTopRight(cardFinder).dx));
      expect(tester.getSize(editFinder).shortestSide, greaterThanOrEqualTo(44));
      expect(
        tester.getSize(switchFinder).shortestSide,
        greaterThanOrEqualTo(44),
      );
    }

    final spacedNameCard = find
        .ancestor(
          of: find.text(spacedName),
          matching: find.byType(AppCard),
        )
        .first;
    final editFinder = find.descendant(
      of: spacedNameCard,
      matching: find.byTooltip('Rename scholarship'),
    );
    await tester.ensureVisible(editFinder);
    await tester.tap(editFinder);
    await tester.pumpAndSettle();
    expect(find.text('Rename scholarship'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add program'));
    await tester.pumpAndSettle();
    expect(find.text('Add program'), findsWidgets);
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    final shortNameCard = find
        .ancestor(
          of: find.text('Short award'),
          matching: find.byType(AppCard),
        )
        .first;
    final shortNameSwitch = find.descendant(
      of: shortNameCard,
      matching: find.byType(Switch),
    );
    await tester.ensureVisible(shortNameSwitch);
    await tester.tap(shortNameSwitch);
    await tester.pumpAndSettle();
    expect(service.activeChanges, [false]);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _chooseInDetails(WidgetTester tester, String name) async {
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Continue with this scholarship'));
  await tester.pumpAndSettle();
}

bool _optionChecked(WidgetTester tester, int id) {
  return tester
          .getSemantics(
            find.byKey(ValueKey('scholarship-option-$id')),
          )
          .getSemanticsData()
          .flagsCollection
          .isChecked ==
      CheckedState.isTrue;
}

int _selectedOptionCount(WidgetTester tester) {
  return [
    for (final id in [1, 2])
      if (_optionChecked(tester, id)) id,
  ].length;
}

void _setViewport(
  WidgetTester tester, {
  double width = 360,
  double height = 640,
}) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _app(Widget home, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: const TextScaler.linear(1.3),
      ),
      child: child!,
    ),
    home: home,
  );
}

class _FakeScholarshipCatalogService implements ScholarshipCatalogService {
  _FakeScholarshipCatalogService({
    List<ScholarshipCatalogItem> programs = const [],
    this.budgets = const [],
    this.failList = false,
  }) : programs = List.of(programs);

  final List<ScholarshipCatalogItem> programs;
  final List<ScholarshipProgramBudget> budgets;
  final bool failList;
  final List<bool> includeInactiveValues = [];
  final List<String> addedNames = [];
  final List<String> renamedNames = [];
  final List<bool> activeChanges = [];
  final List<Map<String, Object?>> detailUpdates = [];
  int listCalls = 0;
  int budgetCalls = 0;
  int _nextId = 2;

  @override
  Future<List<ScholarshipProgramBudget>> getProgramBudgets() async {
    budgetCalls++;
    return List.of(budgets);
  }

  @override
  Future<void> setProgramBudget({
    required String program,
    required double? budget,
  }) async {}

  @override
  Future<List<ScholarshipCatalogItem>> list({
    required bool includeInactive,
  }) async {
    listCalls++;
    includeInactiveValues.add(includeInactive);
    if (failList) throw StateError('test list failure');
    return List.of(programs);
  }

  @override
  Future<void> add({required String name}) async {
    addedNames.add(name);
    programs.add(
      ScholarshipCatalogItem(id: _nextId++, name: name, isActive: true),
    );
  }

  @override
  Future<void> rename({
    required int id,
    required String name,
  }) async {
    renamedNames.add(name);
    final index = programs.indexWhere((program) => program.id == id);
    programs[index] = ScholarshipCatalogItem(
      id: id,
      name: name,
      isActive: programs[index].isActive,
    );
  }

  @override
  Future<void> setActive({
    required int id,
    required bool active,
  }) async {
    activeChanges.add(active);
    final index = programs.indexWhere((program) => program.id == id);
    programs[index] = ScholarshipCatalogItem(
      id: id,
      name: programs[index].name,
      isActive: active,
    );
  }

  @override
  Future<void> setDetails({
    required int id,
    String? description,
    double? allowanceAmount,
    String? payoutFrequency,
    int? supportFromYear,
    int? supportToYear,
    int? slots,
  }) async {
    detailUpdates.add({
      'id': id,
      'description': description,
      'allowanceAmount': allowanceAmount,
      'payoutFrequency': payoutFrequency,
      'supportFromYear': supportFromYear,
      'supportToYear': supportToYear,
      'slots': slots,
    });
    final index = programs.indexWhere((program) => program.id == id);
    final program = programs[index];
    programs[index] = ScholarshipCatalogItem(
      id: program.id,
      name: program.name,
      isActive: program.isActive,
      description: description,
      allowanceAmount: allowanceAmount,
      payoutFrequency: payoutFrequency,
      supportFromYear: supportFromYear,
      supportToYear: supportToYear,
      slots: slots,
      slotsTaken: program.slotsTaken,
    );
  }
}
