import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scholar_wallet/theme/app_theme.dart';
import 'package:scholar_wallet/widgets/receipt_layout.dart';
import 'package:scholar_wallet/widgets/widgets.dart';

void main() {
  void setCompactViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget app(Widget home) => MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.3),
          ),
          child: child!,
        ),
        home: home,
      );

  ReceiptLayout layout() => const ReceiptLayout(
        heading: 'Receipt test',
        caption: 'Simulation - test',
        allocationReceipt: false,
        amount: 125,
        rows: [
          ReceiptDetailRow(label: 'Missing value'),
          ReceiptDetailRow(label: 'Empty value', value: '  '),
          ReceiptDetailRow(label: 'Visible value', value: 'Available'),
        ],
        note: 'Test note.',
        footer: 'Test footer.',
      );

  testWidgets('hides rows with missing or empty values without overflow',
      (tester) async {
    setCompactViewport(tester);
    await tester.pumpWidget(app(layout()));
    await tester.pump();

    expect(find.text('Missing value'), findsNothing);
    expect(find.text('Empty value'), findsNothing);
    expect(find.text('Visible value'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shared receipt scaffold renders content and invokes Done',
      (tester) async {
    setCompactViewport(tester);
    var donePressed = false;
    await tester.pumpWidget(
      app(
        ReceiptScaffold(
          title: 'Test receipt',
          subtitle: 'Receipt subtitle',
          amount: 125,
          amountColor: const Color(0xFF0F7B4F),
          rows: const [
            ReceiptRow(label: 'Program', value: 'Example program'),
            ReceiptRow(label: 'Reference', value: '#123'),
          ],
          footnote: 'Test footnote.',
          circleColor: const Color(0xFFE3F6EC),
          iconColor: const Color(0xFF0F7B4F),
          onDone: () => donePressed = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Test receipt'), findsOneWidget);
    expect(find.bySemanticsLabel('PHP 125.00'), findsOneWidget);
    expect(find.text('Program'), findsOneWidget);
    expect(find.text('Example program'), findsOneWidget);
    expect(find.text('Reference'), findsOneWidget);
    expect(find.text('#123'), findsOneWidget);
    await tester.ensureVisible(find.text('Test footnote.'));
    expect(find.text('Test footnote.'), findsOneWidget);
    expect(find.text('Share receipt'), findsNothing);

    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(donePressed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Done pops the receipt', (tester) async {
    setCompactViewport(tester);
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute<void>(builder: (_) => layout()),
              ),
              child: const Text('Open receipt'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open receipt'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Done'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('Open receipt'), findsOneWidget);
    expect(find.text('Receipt test'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
