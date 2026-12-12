import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scholar_wallet/screens/not_on_payout_list_screen.dart';
import 'package:scholar_wallet/widgets/shell_tab_controller.dart';

void main() {
  testWidgets('roster error screen scrolls and preserves both actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final shellController = ShellTabController();
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.3),
          ),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => NotOnPayoutListScreen(
                      shellController: shellController,
                    ),
                  ),
                ),
                child: const Text('Open result'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open result'));
    await tester.pumpAndSettle();

    expect(find.text('Scan QR'), findsOneWidget);
    expect(find.text('You are not on this payout list.'), findsOneWidget);
    expect(find.text('Please check with the office.'), findsOneWidget);
    expect(
      find.text('Check that you scanned the QR for your own program.'),
      findsOneWidget,
    );
    expect(
      find.text(
          'If it still does not work, ask the office to check your roster.'),
      findsOneWidget,
    );
    expect(find.text('Scan again'), findsOneWidget);
    expect(find.text('Back to Home'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Scan again'));
    await tester.pumpAndSettle();
    expect(find.text('Open result'), findsOneWidget);

    shellController.select(1);
    await tester.tap(find.text('Open result'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back to Home'));
    await tester.pumpAndSettle();
    expect(shellController.selectedIndex, 0);
    expect(find.text('Open result'), findsOneWidget);
  });
}
