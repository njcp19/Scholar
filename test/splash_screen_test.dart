import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scholar_wallet/screens/splash_screen.dart';
import 'package:scholar_wallet/widgets/logo_mark.dart';

void main() {
  testWidgets('splash uses the vector logo without an image widget',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SplashScreen()),
    );

    expect(find.byType(LogoMark), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Scholar Wallet'), findsOneWidget);
    expect(find.text('Your scholarship allowance wallet'), findsOneWidget);
  });
}
