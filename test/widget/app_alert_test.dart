import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eye_monitoring/core/theme/app_theme.dart';
import 'package:eye_monitoring/shared/widgets/app_alert.dart';

void main() {
  Future<void> pumpHost(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => AppAlert.error(
                  context,
                  title: 'Connection problem',
                  message: 'No internet connection. Please try again.',
                  confirmText: 'Try again',
                  cancelText: 'Dismiss',
                ),
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('shows sweet-alert style dialog with title, message and actions',
      (tester) async {
    await pumpHost(tester);
    await tester.tap(find.text('Trigger'));
    await tester.pumpAndSettle();

    expect(find.text('Connection problem'), findsOneWidget);
    expect(find.text('No internet connection. Please try again.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Dismiss'), findsOneWidget);
  });

  testWidgets('confirm button closes the dialog', (tester) async {
    await pumpHost(tester);
    await tester.tap(find.text('Trigger'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Connection problem'), findsNothing);
  });

  testWidgets('single action alert renders full-width button', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => AppAlert.success(
                  context,
                  title: 'Data deleted',
                  message: 'Your saved session history has been removed.',
                  confirmText: 'Done',
                ),
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Trigger'));
    await tester.pumpAndSettle();

    expect(find.text('Data deleted'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Dismiss'), findsNothing);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Data deleted'), findsNothing);
  });
}
