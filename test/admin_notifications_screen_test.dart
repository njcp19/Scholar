import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scholar_wallet/models/models.dart';
import 'package:scholar_wallet/screens/admin/admin_notifications_screen.dart';
import 'package:scholar_wallet/theme/app_theme.dart';

void main() {
  testWidgets('Admin notifications group registrations and open verification',
      (tester) async {
    final now = DateTime.now();
    final registrations = [
      AppUser.fromMap({
        'id': 'today-registration',
        'full_name': 'Today Scholar',
        'email': 'today@example.test',
        'student_number': 'STU-101',
        'program': 'Computer Science',
        'created_at': now.toIso8601String(),
      }),
      AppUser.fromMap({
        'id': 'earlier-registration',
        'full_name': 'Earlier Scholar',
        'email': 'earlier@example.test',
        'student_number': 'STU-202',
        'program': 'Engineering',
        'created_at': now.subtract(const Duration(days: 1)).toIso8601String(),
      }),
    ];
    var opened = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AdminNotificationsScreen(
          registrations: registrations,
          onRegistrationTap: () => opened++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('EARLIER'), findsOneWidget);
    expect(
      find.text('Today Scholar registered. STU-101 - Computer Science'),
      findsOneWidget,
    );
    expect(find.text('Open Registration Verification'), findsNothing);
    expect(find.text('Tap a registration to open Registration verification.'),
        findsOneWidget);
    expect(find.text('Notifications never contain QR codes.'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('admin-notification-today-registration')),
    );
    expect(opened, 1);
  });
}
