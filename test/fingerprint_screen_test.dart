import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/screens/fingerprint_screen.dart';
import 'package:scholar_wallet/services/biometric_service.dart';
import 'package:scholar_wallet/theme/app_theme.dart';
import 'package:scholar_wallet/widgets/widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('no enrolled biometrics shows setup guidance and home action',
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

    expect(find.text('Set up biometrics'), findsOneWidget);
    expect(find.text('HOW TO SET UP'), findsOneWidget);
    expect(find.text('1. Open your phone Settings'), findsOneWidget);
    expect(find.text('4. Come back and scan again'), findsOneWidget);
    expect(find.text('Back to Home'), findsOneWidget);
    expect(find.text('Open phone settings'), findsNothing);
    expect(find.text('Set up now'), findsNothing);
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

    expect(find.text('Set up biometrics'), findsNothing);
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
    expect(title.style?.color, Colors.white);
    expect(title.style?.fontSize, 22);
    expect(title.style?.fontWeight, FontWeight.w800);
    final dateFinder = find.textContaining('Enabled ');
    expect(dateFinder, findsOneWidget);
    expect(
      tester.widget<Text>(dateFinder).style?.color,
      Colors.white.withValues(alpha: .85),
    );

    for (final step in [
      'Confirm with device biometrics',
      'Confirm on your device',
      'Receive your allowance',
    ]) {
      await tester.scrollUntilVisible(
        find.text(step),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(step), findsOneWidget);
    }

    final availabilityLabel = find.text('Available on this device:');
    await tester.scrollUntilVisible(
      availabilityLabel,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    final availableCard = find.ancestor(
      of: availabilityLabel,
      matching: find.byType(AppCard),
    );
    expect(
      find.descendant(
        of: availableCard.first,
        matching: find.text('Device biometric'),
      ),
      findsOneWidget,
    );
    final footerFinder = find.text(
      'Scholar Wallet uses biometrics already enrolled on your device. It does not capture or store biometric data.',
    );
    expect(footerFinder, findsOneWidget);
    final footer = tester.widget<Text>(footerFinder);
    expect(footer.maxLines, isNull);
    expect(footer.overflow, isNull);
    expect(footer.softWrap, isTrue);
    expect(footer.textAlign, TextAlign.center);
    expect(footer.style?.fontSize, 12);
    expect(footer.style?.height, 1.5);
    expect(footer.style?.color, const Color(0xFF5B6678));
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
    expect(tester.getSize(removeButton).height, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });

  testWidgets('duplicate generic biometric types show one chip',
      (tester) async {
    final state = _BiometricScreenState(
      biometricService: _MultipleBiometricService(
        [BiometricType.fingerprint, BiometricType.strong],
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

    final availabilityLabel = find.text('Available on this device:');
    await tester.scrollUntilVisible(
      availabilityLabel,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    final availableCard = find.ancestor(
      of: availabilityLabel,
      matching: find.byType(AppCard),
    );
    expect(
      find.descendant(
        of: availableCard.first,
        matching: find.text('Device biometric'),
      ),
      findsOneWidget,
    );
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
