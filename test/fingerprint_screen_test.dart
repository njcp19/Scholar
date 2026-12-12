import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/screens/fingerprint_screen.dart';
import 'package:scholar_wallet/services/biometric_service.dart';
import 'package:scholar_wallet/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('no enrolled biometrics shows warning and keeps setup action',
      (tester) async {
    final state = _BiometricScreenState(
      biometricService: _NoEnrolledBiometricService(),
      registered: false,
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const FingerprintScreen(required: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Supported on this phone'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Device biometrics'), findsOneWidget);
    expect(find.text('Not set up on this phone'), findsOneWidget);
    expect(find.text('Set up now'), findsOneWidget);
    expect(find.text('Set up biometrics'), findsNothing);
    await tester.tap(find.text('Set up now'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Add a fingerprint in your phone settings. You need it to confirm and receive your allowance.',
      ),
      findsOneWidget,
    );
    expect(find.text('3. Add a fingerprint'), findsOneWidget);
    expect(find.text('Back to Home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no biometric hardware keeps the existing unsupported state',
      (tester) async {
    final state = _BiometricScreenState(
      biometricService: _UnsupportedBiometricService(),
      registered: false,
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const FingerprintScreen(required: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Supported on this phone'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Not set up on this phone'), findsOneWidget);
    expect(find.text('Set up now'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('enabled biometrics screen fits and scrolls at compact scale',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _BiometricScreenState();
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.3),
            ),
            child: child!,
          ),
          home: const FingerprintScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final titleFinder = find.text('Device biometrics enabled');
    final title = tester.widget<Text>(titleFinder);
    expect(title.style?.color, AppColors.light.successText);
    expect(title.style?.fontSize, 20);
    expect(title.style?.fontWeight, FontWeight.w700);
    final dateFinder = find.textContaining('Enabled ');
    expect(dateFinder, findsOneWidget);
    expect(
      tester.widget<Text>(dateFinder).style?.color,
      AppColors.light.successText,
    );

    for (final step in [
      'Turn on biometrics on your phone',
      'Scan the QR',
      'Confirm with biometrics',
    ]) {
      await tester.scrollUntilVisible(
        find.text(step),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(step), findsOneWidget);
    }

    final availabilityLabel = find.text('Supported on this phone');
    await tester.scrollUntilVisible(
      availabilityLabel,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    final availableCard = find.ancestor(
      of: availabilityLabel,
      matching: find.byType(Container),
    );
    expect(
      find.descendant(
        of: availableCard.first,
        matching: find.text('Fingerprint'),
      ),
      findsOneWidget,
    );
    final footerFinder = find.text(
      'Scholar Wallet never captures or stores your biometric data. Your phone does the check.',
    );
    expect(footerFinder, findsOneWidget);
    final footer = tester.widget<Text>(footerFinder);
    expect(footer.maxLines, isNull);
    expect(footer.overflow, isNull);
    expect(footer.softWrap, isTrue);
    expect(footer.style?.fontSize, 12);
    expect(footer.style?.height, 1.5);
    expect(footer.style?.color, AppColors.light.brandTintText);
    expect(tester.getSize(footerFinder).height, greaterThan(18));
    final listRect = tester.getRect(find.byType(ListView));
    expect(tester.getRect(availableCard.first).bottom,
        lessThanOrEqualTo(listRect.bottom));

    final enableButton = find.ancestor(
      of: find.text('Enable again'),
      matching: find.byType(OutlinedButton),
    );
    expect(tester.widget<OutlinedButton>(enableButton).onPressed, isNotNull);
    expect(tester.getSize(enableButton).height, greaterThanOrEqualTo(48));

    final removeButton = find.ancestor(
      of: find.text('Remove device biometrics'),
      matching: find.byType(TextButton),
    );
    expect(tester.widget<TextButton>(removeButton).onPressed, isNotNull);
    expect(tester.getSize(removeButton).height, 44);
    expect(tester.takeException(), isNull);
  });

  testWidgets('duplicate available biometric types show one support chip',
      (tester) async {
    final state = _BiometricScreenState(
      biometricService: _MultipleBiometricService(
        [
          BiometricType.fingerprint,
          BiometricType.fingerprint,
          BiometricType.strong,
        ],
      ),
      registered: false,
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const FingerprintScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final availabilityLabel = find.text('Supported on this phone');
    await tester.scrollUntilVisible(
      availabilityLabel,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Fingerprint'), findsOneWidget);
    expect(find.text('Not set up on this phone'), findsNothing);
  });

  testWidgets('library copy contains no face-based biometric wording',
      (tester) async {
    final dartFiles = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    for (final file in dartFiles) {
      final source = file.readAsStringSync().toLowerCase();
      expect(source, isNot(contains('face unlock')), reason: file.path);
      expect(source, isNot(contains('fingerprint or face')), reason: file.path);
    }
  });
}

class _ReadyBiometricService extends BiometricService {
  @override
  Future<bool> deviceSupportsBiometrics() async => true;

  @override
  Future<List<BiometricType>> enrolledBiometrics() async =>
      [BiometricType.fingerprint];
}

class _NoEnrolledBiometricService extends BiometricService {
  @override
  Future<bool> deviceSupportsBiometrics() async => true;

  @override
  Future<List<BiometricType>> enrolledBiometrics() async => [];
}

class _MultipleBiometricService extends BiometricService {
  _MultipleBiometricService(this.types);

  final List<BiometricType> types;

  @override
  Future<bool> deviceSupportsBiometrics() async => true;

  @override
  Future<List<BiometricType>> enrolledBiometrics() async => types;
}

class _UnsupportedBiometricService extends BiometricService {
  @override
  Future<bool> deviceSupportsBiometrics() async => false;

  @override
  Future<List<BiometricType>> enrolledBiometrics() async => [];
}

class _BiometricScreenState extends ChangeNotifier implements AppState {
  _BiometricScreenState({
    BiometricService? biometricService,
    bool registered = true,
  })  : biometric = biometricService ?? _ReadyBiometricService(),
        fingerprintRegistered = registered;

  @override
  final BiometricService biometric;

  @override
  bool fingerprintRegistered;

  @override
  DateTime? fingerprintEnrolledAt = DateTime(2026, 11, 21, 10, 30);

  @override
  AppUser? user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
