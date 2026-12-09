import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// With enableScrollWhenRefreshCompleted, touching the list while the header
// springs back after completion must not switch the header to idle while it
// is still on screen. Front-style headers jump to idle before the spring-back
// and are not part of this behaviour.

final Map<String, Widget Function()> _headers = <String, Widget Function()>{
  'BaseHeader follow': () => const BaseHeader(),
  'BaseHeader unFollow': () =>
      const BaseHeader(refreshStyle: RefreshStyle.unFollow),
  'BaseHeader behind': () =>
      const BaseHeader(refreshStyle: RefreshStyle.behind),
  'CustomHeader': () => CustomHeader(
        builder: (BuildContext context, RefreshStatus? mode) =>
            SizedBox(height: 60, child: Text('custom $mode')),
      ),
  'WaterDropHeader': () => const WaterDropHeader(),
};

ScrollPosition _freshPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(refresherScrollable()).position;

// Completes a refresh, touches the list with a small drag when the spring-back
// has started and returns every frame in which the header was idle although
// it was still visible.
Future<List<String>> _touchDuringSpringBack(RefreshHarness harness) async {
  final WidgetTester tester = harness.tester;
  final TestGesture pull = await slowPull(tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh,
      reason: harness.describe());
  await release(tester, pull);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    harness: harness,
  );
  await pumpFor(tester, const Duration(milliseconds: 100));

  final List<String> earlyIdle = <String>[];
  Duration elapsed = Duration.zero;
  void check() {
    final double pixels = _freshPosition(tester).pixels;
    if (harness.headerStatus == RefreshStatus.idle && pixels < -0.5) {
      earlyIdle.add('${elapsed.inMilliseconds} ms: idle at '
          '${pixels.toStringAsFixed(1)} px');
    }
  }

  Future<void> step(Duration duration) async {
    await tester.pump(duration);
    elapsed += duration;
    check();
  }

  harness.controller.refreshCompleted();
  const Duration frame = Duration(milliseconds: 50);
  while (elapsed < kBaseHeaderCompleteDuration + frame) {
    await step(frame);
  }
  final TestGesture touch =
      await tester.startGesture(tester.getCenter(refresherScrollable()));
  addTearDown(touch.removePointer);
  await touch.moveBy(const Offset(0, 30));
  await step(kFrame);
  await touch.moveBy(const Offset(0, -10));
  await step(kFrame);
  for (int i = 0; i < 3; i++) {
    await step(frame);
  }
  await touch.up();
  while (elapsed < const Duration(seconds: 3)) {
    await step(frame);
  }
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.idle,
    harness: harness,
  );
  return earlyIdle;
}

void main() {
  group('touching the list during the completed spring-back', () {
    _headers.forEach((String name, Widget Function() buildHeader) {
      testWidgets(
        'touching the list during the completed spring-back keeps completed '
        'until the header is hidden ($name)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: buildHeader(),
            configuration: (Widget child) => RefreshConfiguration(
              enableScrollWhenRefreshCompleted: true,
              child: child,
            ),
          );

          final List<String> earlyIdle = await _touchDuringSpringBack(harness);

          expect(earlyIdle, isEmpty,
              reason: 'The header became idle while still visible.\n'
                  '${harness.describe()}');
        },
        variant: bothPlatforms,
      );
    });

    testWidgets(
      'scrolling into the list in one move during the spring-back ends '
      'completed',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          configuration: (Widget child) => RefreshConfiguration(
            enableScrollWhenRefreshCompleted: true,
            child: child,
          ),
        );
        final TestGesture pull = await slowPull(tester, kPullToRefresh);
        await release(tester, pull);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        harness.controller.refreshCompleted();
        await pumpFor(tester, kBaseHeaderCompleteDuration + kFrame * 2);
        expect(harness.headerStatus, RefreshStatus.completed);
        expect(_freshPosition(tester).pixels, lessThan(-20));

        final TestGesture touch =
            await tester.startGesture(tester.getCenter(refresherScrollable()));
        addTearDown(touch.removePointer);
        await touch.moveBy(const Offset(0, -20));
        await tester.pump(kFrame);
        expect(harness.headerStatus, RefreshStatus.completed);
        await touch.moveBy(const Offset(0, -200));
        await tester.pump(kFrame);
        await touch.up();
        await pumpFor(tester, const Duration(seconds: 1));

        expect(_freshPosition(tester).pixels, greaterThan(0));
        expect(harness.headerStatus, RefreshStatus.idle,
            reason: harness.describe());
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'with the default configuration a touch during the spring-back keeps '
      'completed until the header is hidden',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());

        final List<String> earlyIdle = await _touchDuringSpringBack(harness);

        expect(earlyIdle, isEmpty, reason: harness.describe());
      },
      variant: bothPlatforms,
    );
  });
}
