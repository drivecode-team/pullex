import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// The first frame after the user releases a pull starts the spring-back
// ticker and moves nothing. When the frame after it runs long, the spring-back
// has already carried the content close to the edge by the time the header
// hears of the release. The header must still rest fully visible while it
// refreshes, exactly where it rests without the long frame, start the refresh
// the pull armed, and go back to the top after the refresh completes.

final Map<String, Widget Function()> _headers = <String, Widget Function()>{
  'BaseHeader': () => const BaseHeader(),
  'StretchCircleHeader': () => StretchCircleHeader(),
};

// Frames that end while the spring-back still runs: the header has to rest
// fully visible. A frame longer than the whole spring-back: the content is
// already back at the edge, and the armed refresh still has to start.
const Map<int, String> _longFrames = <int, String>{
  250: 'leaves the header resting where it rests without one',
  400: 'leaves the header resting where it rests without one',
  700: 'longer than the spring-back still starts the armed refresh',
};

const Duration _refreshingWindow = Duration(milliseconds: 1500);
const Duration _completedWindow = Duration(milliseconds: 2500);

class _Rest {
  const _Rest(this.status, this.pixels, this.refreshCalls);

  final RefreshStatus? status;
  final double pixels;
  final int refreshCalls;

  @override
  String toString() => '${status?.name} at ${pixels.toStringAsFixed(1)} px, '
      'onRefresh called $refreshCalls times';
}

double _pixels(WidgetTester tester) =>
    tester.state<ScrollableState>(refresherScrollable()).position.pixels;

// Pulls past the trigger, releases, pumps the first frame of the spring-back,
// then one frame of [longFrame] when given, and returns where the content
// rests while the header refreshes and after the refresh completes.
Future<(_Rest, _Rest)> _pullAndRelease(
  WidgetTester tester,
  Widget header, {
  Duration? longFrame,
}) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    header: header,
    refresherKey: UniqueKey(),
  );
  final TestGesture gesture = await slowPull(tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh,
      reason: harness.describe());
  await gesture.up();
  Duration elapsed = kFrame;
  await tester.pump(kFrame);
  if (longFrame != null) {
    await tester.pump(longFrame);
    elapsed += longFrame;
  }
  await pumpFor(tester, _refreshingWindow - elapsed);
  final _Rest refreshing =
      _Rest(harness.headerStatus, _pixels(tester), harness.refreshCalls);

  harness.controller.refreshCompleted();
  await pumpFor(tester, _completedWindow);
  final _Rest completed =
      _Rest(harness.headerStatus, _pixels(tester), harness.refreshCalls);
  return (refreshing, completed);
}

void main() {
  for (final MapEntry<String, Widget Function()> header in _headers.entries) {
    group('${header.key} after a long frame right after the release', () {
      testWidgets(
          'without a long frame rests fully visible while refreshing '
          'and goes back to the top', (WidgetTester tester) async {
        final (_Rest refreshing, _Rest completed) =
            await _pullAndRelease(tester, header.value());

        expect(refreshing.status, RefreshStatus.refreshing,
            reason: '$refreshing');
        expect(refreshing.refreshCalls, 1, reason: '$refreshing');
        expect(refreshing.pixels, moreOrLessEquals(0.0, epsilon: 0.5),
            reason: '$refreshing');
        expect(completed.status, RefreshStatus.idle, reason: '$completed');
        expect(completed.pixels, moreOrLessEquals(0.0, epsilon: 0.5),
            reason: '$completed');
      }, variant: bothPlatforms);

      for (final MapEntry<int, String> longFrame in _longFrames.entries) {
        final int longFrameMs = longFrame.key;
        testWidgets('a $longFrameMs ms frame ${longFrame.value}',
            (WidgetTester tester) async {
          final (_Rest normal, _) =
              await _pullAndRelease(tester, header.value());
          final (_Rest refreshing, _Rest completed) = await _pullAndRelease(
            tester,
            header.value(),
            longFrame: Duration(milliseconds: longFrameMs),
          );

          expect(refreshing.status, RefreshStatus.refreshing,
              reason: 'a pull released past the trigger must refresh; '
                  'got $refreshing');
          expect(refreshing.refreshCalls, 1, reason: '$refreshing');
          expect(
              refreshing.pixels, moreOrLessEquals(normal.pixels, epsilon: 0.5),
              reason: 'without the long frame: $normal; '
                  'with it: $refreshing');
          expect(completed.status, RefreshStatus.idle, reason: '$completed');
          expect(completed.pixels, moreOrLessEquals(0.0, epsilon: 0.5),
              reason: '$completed');
        }, variant: bothPlatforms);
      }
    });
  }

  // Android only: on iOS the bouncing fling itself overscrolls past the
  // trigger, and refreshing from the stale status there is a separate case.
  group('a stale canRefresh', () {
    testWidgets(
        'left by dragging back into the content does not start a refresh '
        'on a later fling to the top', (WidgetTester tester) async {
      final RefreshHarness harness =
          await pumpRefresher(tester, header: const BaseHeader());
      final TestGesture gesture = await slowPull(tester, kPullToRefresh);
      expect(harness.headerStatus, RefreshStatus.canRefresh,
          reason: harness.describe());
      // One pointer move carries the content from the overscroll straight
      // into the list, so the header never sees its offset fall below the
      // trigger and keeps canRefresh.
      await gesture.moveBy(const Offset(0, -400));
      await tester.pump();
      await gesture.up();
      await pumpFor(tester, const Duration(seconds: 2));

      await tester.fling(refresherScrollable(), towardsHeader(100), 3000);
      await pumpFor(tester, const Duration(seconds: 2));

      expect(harness.headerStatus, RefreshStatus.idle,
          reason: 'only a release past the trigger may refresh; '
              '${harness.describe()}');
      expect(harness.refreshCalls, 0, reason: harness.describe());
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });
}
