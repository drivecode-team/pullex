import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// After completeDuration the header stops floating and gives up its layout
// extent in the next layout, which moves the scroll offset by the header
// height. A scroll update that lands exactly on the top edge before that
// layout must not end the result while the header is still fully on screen:
// it would show the idle prompt for the whole spring-back.

const double headerHeight = 60;

const String idlePrompt = 'Pull down to refresh';

// The engine leaves no visible header below one pixel.
const double minVisibleExtent = 1;

// How long the spring-back of a collapsed header is watched.
const Duration springBackWindow = Duration(milliseconds: 1500);

class HeaderCase {
  const HeaderCase(this.name, this.build);

  final String name;

  final Widget Function(ValueChanged<RefreshStatus?> onModeChange) build;
}

final List<HeaderCase> headers = <HeaderCase>[
  HeaderCase('BaseHeader', (_) => const BaseHeader()),
  HeaderCase('WaterDropHeader', (_) => const WaterDropHeader()),
  HeaderCase(
    'CustomHeader',
    (ValueChanged<RefreshStatus?> onModeChange) => CustomHeader(
      onModeChange: onModeChange,
      builder: (BuildContext context, RefreshStatus? mode) => SizedBox(
        height: headerHeight,
        child: Text('custom ${mode?.name}'),
      ),
    ),
  ),
];

Duration now(WidgetTester tester) => Duration(
      microseconds: tester.binding.clock.now().microsecondsSinceEpoch,
    );

ScrollPosition freshPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(refresherScrollable()).position;

/// A refresher with [header] that is refreshing, with the header resting
/// fully in view, and every status the header reported through
/// `onModeChange` (CustomHeader only).
class RefreshingHeader {
  RefreshingHeader(this.harness);

  final RefreshHarness harness;

  final List<RefreshStatus?> reportedModes = <RefreshStatus?>[];

  int reportedBeforeResult = 0;

  static Future<RefreshingHeader> pump(
    WidgetTester tester,
    HeaderCase header,
  ) async {
    late final RefreshingHeader refreshing;
    final RefreshHarness harness = await pumpRefresher(
      tester,
      header: header.build((RefreshStatus? mode) {
        refreshing.reportedModes.add(mode);
      }),
    );
    refreshing = RefreshingHeader(harness);
    final TestGesture pull = await slowPull(tester, kPullToRefresh);
    expect(harness.headerStatus, RefreshStatus.canRefresh,
        reason: harness.describe());
    await release(tester, pull);
    await pumpUntil(
      tester,
      () => harness.headerStatus == RefreshStatus.refreshing,
      harness: harness,
    );
    await pumpFor(tester, const Duration(milliseconds: 800));
    expect(freshPosition(tester).pixels, 0,
        reason: 'the header must rest fully in view while refreshing');
    return refreshing;
  }

  void sendResult(RefreshStatus result) {
    reportedBeforeResult = reportedModes.length;
    if (result == RefreshStatus.failed) {
      harness.controller.refreshFailed();
    } else {
      harness.controller.refreshCompleted();
    }
  }
}

// The frame that took the header's extent away while the list was at the
// top edge leaves the list overscrolled by the header height, with the
// header still fully on screen. Without it the test checks nothing.
void expectCollapseFrameAtTopEdge(WidgetTester tester, RefreshHarness harness) {
  expect(
    freshPosition(tester).pixels,
    closeTo(-headerHeight, 0.01),
    reason: 'the header must stop floating in the frame in which the list '
        'reaches the top edge, otherwise this test checks nothing.\n'
        '${harness.describe()}',
  );
  expect(
    visibleHeaderExtent(tester),
    greaterThanOrEqualTo(headerHeight - minVisibleExtent),
    reason: 'the header must be on screen in that frame',
  );
}

// Pumps frames until the header has sprung back and fails if the header
// leaves [result] while at least one pixel of it is on screen, then checks
// that the idle status and prompt come back once it is gone.
Future<void> expectResultUntilHidden(
  WidgetTester tester,
  RefreshingHeader refreshing,
  RefreshStatus result,
) async {
  final RefreshHarness harness = refreshing.harness;
  final List<String> samples = <String>[];
  final List<String> violations = <String>[];
  bool hidden = false;
  int reportedBefore = refreshing.reportedBeforeResult;
  Duration elapsed = Duration.zero;
  void sample() {
    final double visible = visibleHeaderExtent(tester);
    final RefreshStatus? status = harness.headerStatus;
    final bool promptShown = find.text(idlePrompt).evaluate().isNotEmpty;
    final List<RefreshStatus?> reported =
        refreshing.reportedModes.sublist(reportedBefore);
    reportedBefore = refreshing.reportedModes.length;
    final String line = '${elapsed.inMilliseconds} ms: '
        'visible ${visible.toStringAsFixed(1)} px, status ${status?.name}'
        '${promptShown ? ', idle prompt shown' : ''}'
        '${reported.isEmpty ? '' : ', onModeChange '
            '${reported.map((RefreshStatus? mode) => mode?.name).join(' > ')}'}';
    samples.add(line);
    if (hidden) return;
    if (visible < minVisibleExtent) {
      hidden = true;
      return;
    }
    final bool reportedOther =
        reported.any((RefreshStatus? mode) => mode != result);
    if (status != result || promptShown || reportedOther) {
      violations.add(line);
    }
  }

  sample();
  while (elapsed < springBackWindow) {
    await tester.pump(kFrame);
    elapsed += kFrame;
    sample();
  }

  expect(
    violations,
    isEmpty,
    reason: 'The header left ${result.name} while it was still on screen:\n'
        '${samples.join('\n')}',
  );
  await pumpUntil(
    tester,
    () =>
        harness.headerStatus == RefreshStatus.idle &&
        visibleHeaderExtent(tester) < minVisibleExtent,
    reason: 'the header must become idle once it is hidden',
    harness: harness,
  );
  await pumpFor(tester, const Duration(milliseconds: 300));
  if (find.byType(BaseHeader).evaluate().isNotEmpty) {
    expect(headerText(tester), idlePrompt);
  }
}

// Runs [motion] once while refreshing and returns how long after its start
// the list lands exactly on the top edge, and the frame before that.
Future<(Duration, Duration)> measureLanding(
  WidgetTester tester,
  Future<void> Function() motion,
) async {
  final Duration start = now(tester);
  await motion();
  Duration before = now(tester) - start;
  Duration elapsed = before;
  expect(freshPosition(tester).pixels, isNot(0),
      reason: 'the list must not have landed during the gesture');
  while (freshPosition(tester).pixels != 0.0) {
    if (elapsed > const Duration(seconds: 3)) {
      fail('the list never landed exactly on the top edge');
    }
    before = elapsed;
    await tester.pump(kFrame);
    elapsed = now(tester) - start;
  }
  await pumpFor(tester, const Duration(seconds: 2));
  return (elapsed, before);
}

// Repeats [motion] with the result timed so that the header stops floating
// between the frame before the landing and the landing frame, then pumps
// that landing frame.
Future<void> runResultAsTheListLands(
  WidgetTester tester,
  RefreshingHeader refreshing,
  Future<void> Function() setUp,
  Future<void> Function() motion,
) async {
  final RefreshHarness harness = refreshing.harness;
  await setUp();
  final (Duration landing, Duration before) =
      await measureLanding(tester, motion);
  expect(harness.headerStatus, RefreshStatus.refreshing);

  await setUp();
  final Duration resultAt =
      (landing + before) ~/ 2 - kBaseHeaderCompleteDuration;
  final Duration start;
  if (resultAt < Duration.zero) {
    refreshing.sendResult(RefreshStatus.completed);
    await tester.pump(-resultAt);
    start = now(tester);
  } else {
    start = now(tester);
    Timer(resultAt, () => refreshing.sendResult(RefreshStatus.completed));
  }
  await motion();
  while (now(tester) - start < landing) {
    await tester.pump(kFrame);
  }
}

void main() {
  // A header that starts with a result never runs endRefresh, so nothing
  // collapses it: a pull below the trigger that springs back to the top
  // edge is what ends the result.
  group('BaseHeader mounted with a refresh result', () {
    for (final RefreshStatus result in <RefreshStatus>[
      RefreshStatus.completed,
      RefreshStatus.failed,
    ]) {
      final List<(String, RefreshController Function())> controllers =
          <(String, RefreshController Function())>[
        (
          'given as initialRefreshStatus',
          () => RefreshController(initialRefreshStatus: result),
        ),
        (
          'reported before the refresher mounts',
          () {
            final RefreshController controller = RefreshController();
            if (result == RefreshStatus.failed) {
              controller.refreshFailed();
            } else {
              controller.refreshCompleted();
            }
            return controller;
          },
        ),
      ];
      for (final (String how, RefreshController Function() create)
          in controllers) {
        testWidgets(
          'becomes idle after a small pull when ${result.name} is $how',
          (WidgetTester tester) async {
            final RefreshController controller = create();
            addTearDown(controller.dispose);
            final RefreshHarness harness = await pumpRefresher(
              tester,
              controller: controller,
              header: const BaseHeader(),
            );
            expect(harness.headerStatus, result);

            final TestGesture pull = await slowPull(tester, 30, steps: 4);
            await pull.up();
            await pumpUntil(
              tester,
              () =>
                  harness.headerStatus == RefreshStatus.idle &&
                  visibleHeaderExtent(tester) < minVisibleExtent,
              reason: 'the header must become idle once the pull has sprung '
                  'back',
              harness: harness,
            );
            await pumpFor(tester, const Duration(milliseconds: 300));
            expect(headerText(tester), idlePrompt);
          },
          variant: bothPlatforms,
        );
      }
    }
  });

  for (final HeaderCase header in headers) {
    group('${header.name} after the refresh result', () {
      for (final RefreshStatus result in <RefreshStatus>[
        RefreshStatus.completed,
        RefreshStatus.failed,
      ]) {
        testWidgets(
          'stays ${result.name} while visible when a held finger brings the '
          'list back to the top edge just as the header stops floating',
          (WidgetTester tester) async {
            final RefreshingHeader refreshing =
                await RefreshingHeader.pump(tester, header);
            final RefreshHarness harness = refreshing.harness;
            final TestGesture finger = await tester
                .startGesture(tester.getCenter(refresherScrollable()));
            addTearDown(finger.removePointer);

            refreshing.sendResult(result);
            Duration elapsed = Duration.zero;
            await finger.moveBy(const Offset(0, -40));
            await tester.pump(kFrame);
            elapsed += kFrame;
            final double scrolled = freshPosition(tester).pixels;
            expect(scrolled, greaterThan(minVisibleExtent),
                reason: 'the finger must hold the list scrolled into the '
                    'content');
            expect(harness.headerStatus, result);

            while (kBaseHeaderCompleteDuration - elapsed > kFrame) {
              await tester.pump(kFrame);
              elapsed += kFrame;
            }
            // A touch event arrives after the end of completeDuration and
            // before the next frame, as on a device: time passes without a
            // frame, then the finger moves.
            await tester.binding.delayed(
              kBaseHeaderCompleteDuration -
                  elapsed +
                  const Duration(milliseconds: 1),
            );
            await finger.moveBy(Offset(0, scrolled));
            await tester.pump(kFrame);
            expectCollapseFrameAtTopEdge(tester, harness);

            await finger.up();
            await expectResultUntilHidden(tester, refreshing, result);
          },
          variant: bothPlatforms,
        );
      }

      testWidgets(
        'stays completed while visible when a small pull springs back to the '
        'top edge just as the header stops floating',
        (WidgetTester tester) async {
          final RefreshingHeader refreshing =
              await RefreshingHeader.pump(tester, header);
          await runResultAsTheListLands(
            tester,
            refreshing,
            () async {},
            () async {
              final TestGesture pull = await slowPull(tester, 40, steps: 4);
              await pull.up();
            },
          );
          expectCollapseFrameAtTopEdge(tester, refreshing.harness);

          await expectResultUntilHidden(
              tester, refreshing, RefreshStatus.completed);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'stays completed while visible when a fling back to the top lands on '
        'the top edge just as the header stops floating',
        (WidgetTester tester) async {
          final RefreshingHeader refreshing =
              await RefreshingHeader.pump(tester, header);
          await runResultAsTheListLands(
            tester,
            refreshing,
            () async {
              freshPosition(tester).jumpTo(150);
              await tester.pump(kFrame);
            },
            () => tester.fling(refresherScrollable(), towardsHeader(100), 1500),
          );
          expectCollapseFrameAtTopEdge(tester, refreshing.harness);

          await expectResultUntilHidden(
              tester, refreshing, RefreshStatus.completed);
        },
        variant: bothPlatforms,
      );
    });
  }
}
