import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hint_kit/hint_kit.dart';
import 'package:hint_kit/src/core/measure_size.dart' show HideUntilPlaced;
import 'package:hint_kit/testing.dart';

/// Regressions found by auditing the source for paths no other test walked.
///
/// Each test names the behaviour a user would notice, not the line that broke.
void main() {
  setUp(resetHintKit);

  Widget app(Widget body, {bool reduceMotion = false}) => MaterialApp(
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data:
              MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: Scaffold(body: Center(child: body)),
      );

  Widget tourApp(
    TourController tour,
    Widget body, {
    bool reduceMotion = false,
    bool shortcuts = true,
    Duration? stepTimeout,
    void Function(String, int)? onStepUnavailable,
    Map<String, int>? tourLengths,
  }) =>
      TourScope(
        controller: tour,
        enableKeyboardShortcuts: shortcuts,
        stepTimeout: stepTimeout,
        onStepUnavailable: onStepUnavailable,
        tourLengths: tourLengths,
        child: app(body, reduceMotion: reduceMotion),
      );

  HintTarget step(int order, {Key? key, bool enabled = true, Widget? child}) =>
      HintTarget(
        key: key,
        tour: 't',
        order: order,
        enabled: enabled,
        title: 'Step $order',
        child: child ?? Text('target $order'),
      );

  TourController newTour({TourStorage? storage, TourEndCallback? onEnd}) {
    final TourController tour = TourController(storage: storage, onEnd: onEnd);
    addTearDown(tour.dispose);
    return tour;
  }

  group('Hint', () {
    testWidgets('releasing a long press does not close what it opened', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        app(
          const Hint(
            message: 'bubble',
            triggers: <HintTrigger>{HintTrigger.tap, HintTrigger.longPress},
            child: Text('target'),
          ),
        ),
      );
      await tester.longPress(find.text('target'));
      await tester.pumpAndSettle();
      expect(find.text('bubble'), findsOneWidget);
    });

    testWidgets('a controller swapped in while open can close the hint', (
      WidgetTester tester,
    ) async {
      final HintController first = HintController();
      final HintController second = HintController();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      Widget build(HintController controller) => app(
            Hint(
              message: 'bubble',
              controller: controller,
              child: const Text('target'),
            ),
          );
      await tester.pumpWidget(build(first));
      first.show();
      await tester.pumpAndSettle();
      await tester.pumpWidget(build(second));
      await tester.pumpAndSettle();
      expect(second.isShown, isTrue);
      second.hide();
      await tester.pumpAndSettle();
      expect(find.text('bubble'), findsNothing);
    });

    testWidgets('tapping the padding of an interactive bubble keeps it open', (
      WidgetTester tester,
    ) async {
      final HintController controller = HintController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        app(
          Hint(
            controller: controller,
            interactive: true,
            theme: const HintThemeData(padding: EdgeInsets.all(30)),
            contentBuilder: (_) => const Text('rich'),
            child: const Text('target'),
          ),
        ),
      );
      controller.show();
      await tester.pumpAndSettle();
      await tester.tapAt(
        tester.getTopLeft(find.text('rich')) - const Offset(15, 0),
      );
      await tester.pumpAndSettle();
      expect(controller.isShown, isTrue);
    });

    testWidgets('with reduced motion the unplaced first frame is not visible', (
      WidgetTester tester,
    ) async {
      final HintController controller = HintController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        app(
          Hint(
            controller: controller,
            message: 'bubble',
            child: const Text('target'),
          ),
          reduceMotion: true,
        ),
      );
      controller.show();
      await tester.pump();
      final Offset first = tester.getTopLeft(find.text('bubble'));
      final bool hidden =
          tester.widget<HideUntilPlaced>(find.byType(HideUntilPlaced)).hidden;
      await tester.pumpAndSettle();
      final Offset settled = tester.getTopLeft(find.text('bubble'));
      expect(hidden || first == settled, isTrue);
    });

    testWidgets('a queue moves on when the open hint is removed', (
      WidgetTester tester,
    ) async {
      final HintController a = HintController();
      final HintController b = HintController();
      final HintQueue queue = HintQueue(<HintController>[a, b]);
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      addTearDown(queue.dispose);
      Widget build({required bool withA}) => app(
            Column(
              children: <Widget>[
                if (withA)
                  Hint(
                    key: const ValueKey<String>('a'),
                    controller: a,
                    message: 'tip a',
                    child: const Text('A'),
                  ),
                Hint(
                  key: const ValueKey<String>('b'),
                  controller: b,
                  message: 'tip b',
                  child: const Text('B'),
                ),
              ],
            ),
          );
      await tester.pumpWidget(build(withA: true));
      queue.start();
      await tester.pumpAndSettle();
      expect(find.text('tip a'), findsOneWidget);
      await tester.pumpWidget(build(withA: false));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('tip b'), findsOneWidget);
    });

    testWidgets('a beacon does not pulse again when the theme changes', (
      WidgetTester tester,
    ) async {
      Widget build(ThemeData theme) => MaterialApp(
            theme: theme,
            themeAnimationDuration: Duration.zero,
            home: const Scaffold(
              body: Center(
                child: Beacon(
                  message: 'm',
                  pulseCount: 1,
                  period: Duration(seconds: 5),
                ),
              ),
            ),
          );
      await tester.pumpWidget(build(ThemeData.light()));
      await tester.pumpAndSettle();
      await tester.pumpWidget(build(ThemeData.dark()));
      await tester.pump();
      // Long enough for Material's own theme animations to finish.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a scaled target is measured at its painted size', (
      WidgetTester tester,
    ) async {
      final HintRectTracker tracker = HintRectTracker();
      addTearDown(tracker.dispose);
      final GlobalKey key = GlobalKey();
      await tester.pumpWidget(
        app(
          Transform.scale(
            scale: 2,
            child: SizedBox(key: key, width: 50, height: 20),
          ),
        ),
      );
      tracker.start(
        targetContext: key.currentContext!,
        overlayContext: Overlay.of(key.currentContext!).context,
      );
      await tester.pump();
      expect(tracker.value!.size, const Size(100, 40));
    });
  });

  group('Hint replaced or scaled', () {
    testWidgets('a hint can be replaced by another with its controller', (
      WidgetTester tester,
    ) async {
      final HintController controller = HintController();
      addTearDown(controller.dispose);
      Widget build(String key) => app(
            Hint(
              key: ValueKey<String>(key),
              controller: controller,
              message: 'bubble',
              child: const Text('target'),
            ),
          );
      await tester.pumpWidget(build('portrait'));
      controller.show();
      await tester.pumpAndSettle();
      await tester.pumpWidget(build('landscape'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(controller.isAttached, isTrue);
      expect(controller.isShown, isTrue);
      expect(find.text('bubble'), findsOneWidget);
    });

    testWidgets('the bubble of a scaled target is not scaled with it', (
      WidgetTester tester,
    ) async {
      final HintController controller = HintController();
      addTearDown(controller.dispose);
      Widget build(double scale) => app(
            Transform.scale(
              scale: scale,
              child: Hint(
                controller: controller,
                message: 'bubble',
                direction: HintDirection.bottom,
                child: const SizedBox(key: Key('t'), width: 60, height: 20),
              ),
            ),
          );
      await tester.pumpWidget(build(1));
      controller.show();
      await tester.pumpAndSettle();
      final Size natural = tester.getRect(find.text('bubble')).size;
      for (final double scale in <double>[2, 0.5, 1]) {
        await tester.pumpWidget(build(scale));
        controller.refresh();
        await tester.pumpAndSettle();
        final Rect bubble = tester.getRect(find.byType(HintBubbleDecoration));
        final Rect target = tester.getRect(find.byKey(const Key('t')));
        expect(tester.getRect(find.text('bubble')).size, natural);
        expect(bubble.top, greaterThanOrEqualTo(target.bottom));
        expect(bubble.top - target.bottom, lessThan(20));
        expect(bubble.center.dx, moreOrLessEquals(target.center.dx));
      }
    });

    testWidgets('a hint opened during a zoom lands on the settled target', (
      WidgetTester tester,
    ) async {
      final AnimationController zoom = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 400),
      );
      addTearDown(zoom.dispose);
      final HintController controller = HintController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        app(
          ScaleTransition(
            scale: Tween<double>(begin: 0.5, end: 1).animate(zoom),
            child: SizedBox(
              width: 400,
              height: 400,
              child: Align(
                alignment: Alignment.topCenter,
                child: Hint(
                  controller: controller,
                  message: 'bubble',
                  direction: HintDirection.bottom,
                  child: const SizedBox(key: Key('t'), width: 60, height: 20),
                ),
              ),
            ),
          ),
        ),
      );
      unawaited(zoom.forward());
      await tester.pump(const Duration(milliseconds: 100));
      controller.show();
      await tester.pumpAndSettle();
      final Rect bubble = tester.getRect(find.byType(HintBubbleDecoration));
      final Rect target = tester.getRect(find.byKey(const Key('t')));
      expect(bubble.top - target.bottom, inInclusiveRange(0, 20));
    });
  });

  group('TourController', () {
    test('starting twice before storage answers starts once', () async {
      final RecordingHintObserver observer = RecordingHintObserver();
      HintRegistry.instance.addObserver(observer);
      final TourController tour = newTour();
      await Future.wait(<Future<void>>[tour.start('t'), tour.start('t')]);
      expect(
        observer.events.where((String e) => e == 'tour-start:t'),
        hasLength(1),
      );
    });

    test('disposing while storage is read does not throw', () async {
      final TourController tour = TourController();
      final Future<void> starting = tour.start('t');
      tour.dispose();
      await expectLater(starting, completes);
    });

    test('starting another tour reports the end of the first', () async {
      final List<String> ended = <String>[];
      final TourController tour = newTour(
        onEnd: (String t, TourEndReason r) => ended.add('$t:${r.name}'),
      );
      await tour.start('a');
      await tour.start('b');
      expect(ended, <String>['a:cancelled']);
    });

    test('ending the tour from onStepChanged leaves no late step', () async {
      final RecordingHintObserver observer = RecordingHintObserver();
      HintRegistry.instance.addObserver(observer);
      final FakeTourStorage storage = FakeTourStorage();
      late final TourController tour;
      tour = TourController(
        storage: storage,
        onStepChanged: (_, __) => tour.skip(),
      );
      addTearDown(tour.dispose);
      await tour.start('t');
      expect(observer.events.last, 'tour-end:t:skipped');
      expect(storage.indices, isEmpty);
    });
  });

  group('HintTarget', () {
    testWidgets('two steps can swap orders in one rebuild', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      Widget build(int a, int b) => tourApp(
            tour,
            Column(
              children: <Widget>[
                HintTarget(
                  tour: 't',
                  order: a,
                  title: 'card A',
                  child: const Text('A'),
                ),
                HintTarget(
                  tour: 't',
                  order: b,
                  title: 'card B',
                  child: const Text('B'),
                ),
              ],
            ),
          );
      await tester.pumpWidget(build(1, 2));
      await tester.pumpWidget(build(2, 1));
      expect(tester.takeException(), isNull);
      await tour.start('t');
      await tester.pumpAndSettle();
      expect(find.text('card B'), findsOneWidget);
      tour.next();
      await tester.pumpAndSettle();
      expect(find.text('card A'), findsOneWidget);
    });

    testWidgets('a step can be replaced by another widget at the same order', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      await tester.pumpWidget(
        tourApp(tour, step(1, key: const ValueKey<String>('portrait'))),
      );
      await tester.pumpWidget(
        tourApp(tour, step(1, key: const ValueKey<String>('landscape'))),
      );
      expect(tester.takeException(), isNull);
      await tour.start('t');
      await tester.pumpAndSettle();
      expect(find.text('Step 1'), findsOneWidget);
    });

    testWidgets('changing an order leaves no phantom step behind', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      Widget build(int second) =>
          tourApp(tour, Column(children: <Widget>[step(1), step(second)]));
      await tester.pumpWidget(build(2));
      await tester.pumpWidget(build(5));
      await tour.start('t');
      await tester.pumpAndSettle();
      expect(tour.length, 2);
      tour.next();
      await tester.pumpAndSettle();
      expect(find.text('Step 5'), findsOneWidget);
    });

    testWidgets('disabling an earlier step keeps the tour where it is', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      Widget build({required bool first}) => tourApp(
            tour,
            Column(
              children: <Widget>[
                step(1, enabled: first),
                step(2),
                step(3),
              ],
            ),
          );
      await tester.pumpWidget(build(first: true));
      await tour.start('t');
      tour.next();
      await tester.pumpAndSettle();
      expect(find.text('Step 2'), findsOneWidget);
      await tester.pumpWidget(build(first: false));
      await tester.pumpAndSettle();
      expect(find.text('Step 2'), findsOneWidget);
      expect(find.text('Step 3'), findsNothing);
      expect(tour.length, 2);
      expect(tour.index, 0);
    });

    testWidgets('the active step can opt out with reduced motion on', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      Widget build({required bool first}) => tourApp(
            tour,
            Column(
              children: <Widget>[
                step(1, enabled: first),
                step(2),
              ],
            ),
            reduceMotion: true,
          );
      await tester.pumpWidget(build(first: true));
      await tour.start('t');
      await tester.pumpAndSettle();
      await tester.pumpWidget(build(first: false));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(find.text('Step 2'), findsOneWidget);
      expect(find.text('Step 1'), findsNothing);
    });

    testWidgets('leaving and returning waits for the new beforeShow', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      final List<Completer<void>> gates = <Completer<void>>[];
      await tester.pumpWidget(
        tourApp(
          tour,
          Column(
            children: <Widget>[
              step(1),
              HintTarget(
                tour: 't',
                order: 2,
                title: 'Step 2',
                beforeShow: () {
                  gates.add(Completer<void>());
                  return gates.last.future;
                },
                child: const Text('two'),
              ),
            ],
          ),
        ),
      );
      await tour.start('t');
      tour
        ..next()
        ..previous()
        ..next();
      await tester.pumpAndSettle();
      expect(gates, hasLength(2));
      gates.first.complete();
      await tester.pumpAndSettle();
      expect(find.text('Step 2'), findsNothing);
      gates.last.complete();
      await tester.pumpAndSettle();
      expect(find.text('Step 2'), findsOneWidget);
    });

    testWidgets('a blurred scrim still blocks taps in the hole', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      int taps = 0;
      await tester.pumpWidget(
        tourApp(
          tour,
          HintTarget(
            tour: 't',
            order: 1,
            title: 'Step',
            theme: const HintThemeData(scrimBlur: 3),
            child: ElevatedButton(
              onPressed: () => taps++,
              child: const Text('danger'),
            ),
          ),
        ),
      );
      await tour.start('t');
      await tester.pumpAndSettle();
      await tester.tap(find.text('danger'), warnIfMissed: false);
      expect(taps, 0);
    });

    testWidgets('tapping the padding of a card does not dismiss the tour', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      await tester.pumpWidget(
        tourApp(
          tour,
          const HintTarget(
            tour: 't',
            order: 1,
            title: 'Step',
            dismissOnTapOutside: true,
            theme: HintThemeData(padding: EdgeInsets.all(30)),
            child: Text('target'),
          ),
        ),
      );
      await tour.start('t');
      await tester.pumpAndSettle();
      await tester.tapAt(
        tester.getTopLeft(find.text('Step')) - const Offset(15, 0),
      );
      await tester.pumpAndSettle();
      expect(tour.isRunning, isTrue);
    });

    testWidgets('a custom card is told which side it is on', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      await tester.pumpWidget(
        tourApp(
          tour,
          HintTarget(
            tour: 't',
            order: 1,
            direction: HintDirection.top,
            contentBuilder: (_, TourStepInfo info) =>
                Text('side ${info.side.name}'),
            child: const Text('target'),
          ),
        ),
      );
      await tour.start('t');
      await tester.pumpAndSettle();
      expect(find.text('side top'), findsOneWidget);
    });

    testWidgets('the spotlight follows a jump with nothing else animating', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      final ScrollController scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        tourApp(
          tour,
          SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: <Widget>[
                const SizedBox(height: 500),
                step(1),
                const SizedBox(height: 1500),
              ],
            ),
          ),
        ),
      );
      await tour.start('t');
      await tester.pumpAndSettle();
      scroll.jumpTo(scroll.offset + 60);
      await tester.pumpAndSettle();
      final Rect hole =
          tester.widget<Spotlight>(find.byType(Spotlight)).holeRect;
      expect(
        hole.center.dy,
        moreOrLessEquals(tester.getCenter(find.text('target 1')).dy),
      );
    });
  });

  group('TourScope', () {
    testWidgets('each unavailable step gets its own timeout', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      final List<int> missing = <int>[];
      await tester.pumpWidget(
        tourApp(
          tour,
          step(1),
          tourLengths: <String, int>{'t': 4},
          stepTimeout: const Duration(seconds: 5),
          onStepUnavailable: (_, int index) => missing.add(index),
        ),
      );
      await tour.start('t');
      await tester.pumpAndSettle();
      tour.next();
      await tester.pump(const Duration(seconds: 2));
      tour.next();
      await tester.pump(const Duration(seconds: 6));
      expect(missing, <int>[2]);
      tour.cancel();
      await tester.pumpAndSettle();
    });

    testWidgets('shortcuts can be switched on later', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      final Widget body = Column(children: <Widget>[step(1), step(2)]);
      await tester.pumpWidget(tourApp(tour, body, shortcuts: false));
      await tester.pumpWidget(tourApp(tour, body));
      await tour.start('t');
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(tour.index, 1);
    });

    testWidgets('swapping the controller takes the old step down', (
      WidgetTester tester,
    ) async {
      final TourController first = newTour();
      final TourController second = newTour();
      await tester.pumpWidget(tourApp(first, step(1)));
      await first.start('t');
      await tester.pumpAndSettle();
      await tester.pumpWidget(tourApp(second, step(1)));
      await tester.pumpAndSettle();
      expect(find.text('Step 1'), findsNothing);
    });

    testWidgets('typing while the tour waits does not advance it', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      await tester.pumpWidget(
        tourApp(
          tour,
          Column(children: <Widget>[step(1), const TextField()]),
          tourLengths: <String, int>{'t': 3},
        ),
      );
      await tour.start('t');
      await tester.pumpAndSettle();
      tour.next();
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(tour.index, 1);
      tour.cancel();
      await tester.pumpAndSettle();
    });

    testWidgets('typing in a field inside a card does not advance the tour', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      await tester.pumpWidget(
        tourApp(
          tour,
          Column(
            children: <Widget>[
              HintTarget(
                tour: 't',
                order: 1,
                contentBuilder: (_, __) => const SizedBox(
                  width: 200,
                  child: Material(child: TextField()),
                ),
                child: const Text('one'),
              ),
              step(2),
            ],
          ),
        ),
      );
      await tour.start('t');
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(tour.index, 0);
    });

    testWidgets('Enter presses the focused card button', (
      WidgetTester tester,
    ) async {
      TourEndReason? reason;
      final TourController tour = newTour(
        onEnd: (_, TourEndReason r) => reason = r,
      );
      await tester.pumpWidget(
        tourApp(tour, Column(children: <Widget>[step(1), step(2)])),
      );
      await tour.start('t');
      await tester.pumpAndSettle();
      Focus.of(tester.element(find.text('Skip'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(reason, TourEndReason.skipped);
    });

    testWidgets('a card takes focus from the button that started the tour', (
      WidgetTester tester,
    ) async {
      final TourController tour = newTour();
      final FocusNode start = FocusNode();
      addTearDown(start.dispose);
      int presses = 0;
      await tester.pumpWidget(
        tourApp(
          tour,
          Column(
            children: <Widget>[
              ElevatedButton(
                focusNode: start,
                onPressed: () => presses++,
                child: const Text('Start'),
              ),
              step(1),
              step(2),
            ],
          ),
        ),
      );
      start.requestFocus();
      await tester.pump();
      await tour.start('t');
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(presses, 0);
      expect(tour.index, 1);
      tour.finish();
      await tester.pumpAndSettle();
      expect(start.hasFocus, isTrue);
    });
  });
}
