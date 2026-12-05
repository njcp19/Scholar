import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:scholar_wallet/providers/app_state.dart';
import 'package:scholar_wallet/screens/admin/reports_screen.dart';
import 'package:scholar_wallet/services/wallet_service.dart';
import 'package:scholar_wallet/theme/app_theme.dart';
import 'package:scholar_wallet/widgets/widgets.dart';
import 'helpers/card_layering_test_utils.dart';

class _TestWalletService implements WalletService {
  _TestWalletService({
    this.amountPerScholar = 6000,
    this.batchCount = 1,
    this.title = 'Allowance 2026',
  });

  final double amountPerScholar;
  final int batchCount;
  final String title;

  @override
  Future<List<Map<String, dynamic>>> getDisbursements() async => List.generate(
        batchCount,
        (index) => {
          'title': index == 0 ? title : '$title $index',
          'created_at': DateTime.utc(2026, 11, 5 + index).toIso8601String(),
          'recipient_count': 1,
          'amount_per_scholar': amountPerScholar,
        },
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestAppState extends ChangeNotifier implements AppState {
  _TestAppState(this.wallet);

  @override
  final WalletService wallet;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('reports use loaded batch data and omit unavailable export data',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _TestAppState(_TestWalletService());
    addTearDown(state.dispose);

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: theme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.3),
              ),
              child: child!,
            ),
            home: const ReportsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Reports'), findsOneWidget);
      expect(find.text('View history'), findsNothing);
      expect(find.text('TOTAL DISBURSED'), findsOneWidget);
      expect(find.text('1 batch recorded'), findsOneWidget);
      expect(find.text('Allowance 2026'), findsOneWidget);
      expect(
        find.text('Nov 5, 2026 · 1 scholar × PHP 6,000.00'),
        findsOneWidget,
      );
      expect(find.text('PDF'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Export report'));
      await tester.pumpAndSettle();

      expect(find.text('Choose a file format for the disbursement report'),
          findsOneWidget);
      expect(find.text('PDF'), findsOneWidget);
      expect(find.text('CSV'), findsOneWidget);
      expect(find.text('Batch summary'), findsOneWidget);
      expect(find.text('Scholar list per batch'), findsNothing);
      expect(find.text('Export PDF'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('reports summary fits at narrow scaled size', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = _TestAppState(
      _TestWalletService(amountPerScholar: 137174.21, batchCount: 9),
    );
    addTearDown(state.dispose);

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
          home: const ReportsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TOTAL DISBURSED'), findsOneWidget);
    expect(find.text('9 batches recorded'), findsOneWidget);
    final label = find.text('TOTAL DISBURSED');
    final amount = find.bySemanticsLabel('PHP 1,234,567.89');
    final count = find.text('9 batches recorded');
    expect(
      amount,
      findsOneWidget,
    );
    final summaryCard = find
        .ancestor(
          of: find.text('TOTAL DISBURSED'),
          matching: find.byType(AppCard),
        )
        .first;
    final labelLeft = tester.getTopLeft(label).dx;
    expect(
      labelLeft - tester.getRect(summaryCard).left,
      greaterThanOrEqualTo(14),
    );
    expect(tester.getRect(amount).right,
        lessThanOrEqualTo(tester.getRect(summaryCard).right - 16 + 1));
    expect(tester.getTopLeft(count).dx, closeTo(labelLeft, 1));
    expectNoForegroundPaint(tester, summaryCard);
    expect(tester.widget<AppCard>(summaryCard).radius, 22);
    expect(find.text('Export report'), findsOneWidget);
    expect(find.text('View history'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long batch name keeps its amount on one line at 360px',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const longTitle =
        'University Merit Scholarship Program Allowance Disbursement Batch';
    final state = _TestAppState(
      _TestWalletService(title: longTitle),
    );
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ReportsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final name = find.text(longTitle);
    final amount = find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          widget.data == 'PHP 6,000.00' &&
          widget.style?.fontSize == 14,
    );
    expect(name, findsOneWidget);
    expect(amount, findsOneWidget);
    final amountText = tester.widget<Text>(amount);
    expect(amountText.maxLines, 1);
    expect(amountText.softWrap, isFalse);
    expect(amountText.textAlign, TextAlign.right);
    expect(
      tester.getTopLeft(amount).dy,
      closeTo(tester.getTopLeft(name).dy, 1),
    );
    expect(tester.takeException(), isNull);
  });
}
