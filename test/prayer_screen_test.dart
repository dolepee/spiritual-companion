import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spiritual_companion/app_theme.dart';
import 'package:spiritual_companion/screens/prayer_screen.dart';

void main() {
  testWidgets('Prayer screen opens instead of spinning when refresh fails', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: PrayerScreen(
          refreshPrayerData: () async {
            throw Exception('location unavailable');
          },
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Prayer Times'), findsOneWidget);
    expect(find.text('Prayer data needs attention'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}
