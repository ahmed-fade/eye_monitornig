import 'package:eye_monitoring/features/predictions/data/prediction_repository.dart';
import 'package:eye_monitoring/features/predictions/presentation/server/coach_marks.dart';
import 'package:eye_monitoring/features/predictions/presentation/server/server_views.dart';
import 'package:eye_monitoring/features/predictions/setup/setup_controller.dart';
import 'package:eye_monitoring/features/predictions/setup/setup_store.dart';
import 'package:eye_monitoring/features/predictions/setup/signal_health.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

SetupController _controller() => SetupController(
  repository: PredictionRepository(),
  store: FirestoreSetupStore(),
  uid: 'me',
  idToken: () async => null,
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(390, 1500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(
        size: Size(390, 1500),
        disableAnimations: true,
      ),
      child: MaterialApp(home: Scaffold(body: child)),
    ),
  );
}

// SignalEye animates forever, so pumpAndSettle would never return.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('welcome page offers the guided tour', (tester) async {
    var guided = false;
    await _pump(
      tester,
      SetupIntroView(onGuide: () => guided = true, onSkipTour: () {}),
    );
    await tester.tap(find.text('Guide me'));
    expect(guided, isTrue);
  });

  testWidgets('tour walks through four highlights, then gives control back', (
    tester,
  ) async {
    final c = _controller();
    addTearDown(c.dispose);
    await _pump(tester, SetupStepsView(controller: c, startWithTour: true));
    await _settle(tester);
    expect(find.text('First, look here'), findsOneWidget);
    for (final title in [
      '1. Your baseline',
      '2. You, feeling fresh',
      '3. You, feeling tired',
    ]) {
      await tester.tap(find.text('Next'));
      await _settle(tester);
      expect(find.text(title), findsOneWidget);
    }
    await tester.tap(find.text("I'm ready"));
    await _settle(tester);
    expect(find.text('Skip tour'), findsNothing);
  });

  testWidgets('the spotlight follows its target when the layout shifts', (
    tester,
  ) async {
    final key = GlobalKey();
    final gap = ValueNotifier<double>(400);
    await _pump(
      tester,
      CoachMarks(
        active: true,
        onFinished: () {},
        steps: [CoachStep(target: key, title: 'Here', body: 'This one')],
        child: ValueListenableBuilder<double>(
          valueListenable: gap,
          builder: (_, value, _) => SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(height: value),
                SizedBox(key: key, height: 80, width: 300),
                const SizedBox(height: 1500),
              ],
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    double cardTop() => tester.getTopLeft(find.text('Here')).dy;
    double targetTop() => tester.getTopLeft(find.byKey(key)).dy;
    final before = cardTop() - targetTop();
    gap.value = 520;
    await _settle(tester);
    expect(cardTop() - targetTop(), closeTo(before, 1));
  });

  testWidgets(
    'record buttons are disabled on a bad signal and enabled on a good one',
    (tester) async {
      final c = _controller();
      addTearDown(c.dispose);
      FilledButton button() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Record my baseline'),
      );

      c.health = SignalHealth.fromProblems(['flat signal']);
      await _pump(tester, SetupStepsView(controller: c, startWithTour: false));
      expect(button().onPressed, isNull);
      expect(
        find.textContaining('Unlocks as soon as your signal is green'),
        findsNWidgets(3),
      );

      c.health = SignalHealth.good;
      await _pump(
        tester,
        SetupStepsView(key: UniqueKey(), controller: c, startWithTour: false),
      );
      expect(button().onPressed, isNotNull);
    },
  );

  testWidgets('no stale verdict is shown while the signal is broken', (
    tester,
  ) async {
    await _pump(
      tester,
      const ResultTile(result: null, health: SignalHealth.notSending),
    );
    expect(find.text('No reading right now'), findsOneWidget);
  });
}
