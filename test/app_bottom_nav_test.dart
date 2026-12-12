import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scholar_wallet/widgets/widgets.dart';

void main() {
  testWidgets('scholar navigation retains its four existing destinations',
      (tester) async {
    await tester.pumpWidget(_app(AppBottomNavItems.scholar));

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Transactions'), findsOneWidget);
    expect(find.text('My Payouts'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });

  testWidgets('admin navigation shows its four destinations', (tester) async {
    await tester.pumpWidget(_app(AppBottomNavItems.admin));

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Payouts'), findsOneWidget);
    expect(find.text('Scholars'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });

  testWidgets(
      'selected tab has button and selected semantics and taps report index',
      (tester) async {
    final semantics = tester.ensureSemantics();
    var tappedIndex = -1;

    await tester.pumpWidget(
      _app(
        AppBottomNavItems.admin,
        currentIndex: 1,
        onTap: (index) => tappedIndex = index,
      ),
    );

    final selectedNode = tester.getSemantics(find.bySemanticsLabel('Payouts'));
    final selectedFlags =
        selectedNode.getSemanticsData().flagsCollection.toStrings();
    expect(selectedFlags, contains('isButton'));
    expect(selectedFlags, contains('isSelected'));

    final homeNode = tester.getSemantics(find.bySemanticsLabel('Home'));
    final homeFlags = homeNode.getSemanticsData().flagsCollection.toStrings();
    expect(homeFlags, contains('isButton'));
    expect(homeFlags, isNot(contains('isSelected')));

    await tester.tap(find.text('Scholars'));
    expect(tappedIndex, 2);
    semantics.dispose();
  });

  testWidgets('both roles use the same 76-pixel bar and fit at 1.3 text scale',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(AppBottomNavItems.scholar, textScale: 1.3));
    final scholarHeight = tester.getSize(find.byType(AppBottomNav)).height;
    final bottomSafeArea =
        MediaQuery.paddingOf(tester.element(find.byType(AppBottomNav))).bottom;
    expect(scholarHeight, 76 + bottomSafeArea);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(_app(AppBottomNavItems.admin, textScale: 1.3));
    final adminHeight = tester.getSize(find.byType(AppBottomNav)).height;
    expect(adminHeight, scholarHeight);
    expect(tester.takeException(), isNull);
  });
}

Widget _app(
  List<HomeNavigationItem> items, {
  int currentIndex = 0,
  ValueChanged<int>? onTap,
  double textScale = 1,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: const SizedBox.expand(),
        bottomNavigationBar: AppBottomNav(
          items: items,
          currentIndex: currentIndex,
          onTap: onTap ?? (_) {},
        ),
      ),
    ),
  );
}
