import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A header at least as tall as headerTriggerDistance gets its layout extent
// while the release spring-back is running. The spring's velocity must not
// carry the list into its content: after the refresh the list is back at the
// top, at any frame rate.

// Setting the header floating swaps the scroll physics, which replaces the
// ScrollPosition, so the position is looked up again on every read.
ScrollPosition _freshPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(refresherScrollable()).position;

class _Result {
  _Result(this.maxPixelsWhileRefreshing, this.finalPixels, this.log);

  final double maxPixelsWhileRefreshing;
  final double finalPixels;
  final String log;
}

// Drags 10 pixels per frame until the header can refresh, then [extraMoves]
// more, so the release happens slightly past the trigger on both platforms.
Future<_Result> _refreshWithSlowPull(
  RefreshHarness harness, {
  required int extraMoves,
  required Duration frame,
}) async {
  final WidgetTester tester = harness.tester;
  final TestGesture gesture =
      await tester.startGesture(tester.getCenter(refresherScrollable()));
  addTearDown(gesture.removePointer);
  Duration timeStamp = Duration.zero;
  Future<void> move() async {
    timeStamp += frame;
    await gesture.moveBy(const Offset(0, 10), timeStamp: timeStamp);
    await tester.pump(frame);
  }

  for (int i = 0;
      i < 100 && harness.headerStatus != RefreshStatus.canRefresh;
      i++) {
    await move();
  }
  expect(harness.headerStatus, RefreshStatus.canRefresh,
      reason: harness.describe());
  for (int i = 0; i < extraMoves; i++) {
    await move();
  }
  final double atRelease = _freshPosition(tester).pixels;
  await gesture.up(timeStamp: timeStamp + frame);

  double maxPixelsWhileRefreshing = double.negativeInfinity;
  Duration elapsed = Duration.zero;
  while (elapsed < const Duration(seconds: 2)) {
    await tester.pump(frame);
    elapsed += frame;
    final double pixels = _freshPosition(tester).pixels;
    if (harness.headerStatus == RefreshStatus.refreshing &&
        pixels > maxPixelsWhileRefreshing) {
      maxPixelsWhileRefreshing = pixels;
    }
  }
  expect(harness.headerStatus, RefreshStatus.refreshing,
      reason: harness.describe());
  harness.controller.refreshCompleted();
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.idle,
    step: frame,
    harness: harness,
  );
  await pumpFor(tester, const Duration(seconds: 2), step: frame);
  final double finalPixels = _freshPosition(tester).pixels;
  return _Result(
    maxPixelsWhileRefreshing,
    finalPixels,
    'release at ${atRelease.toStringAsFixed(1)} px, max while refreshing '
    '${maxPixelsWhileRefreshing.toStringAsFixed(1)} px, final '
    '${finalPixels.toStringAsFixed(1)} px',
  );
}

Widget _header(double height) {
  return CustomHeader(
    height: height,
    builder: (BuildContext context, RefreshStatus? mode) =>
        SizedBox(height: height, child: Text('custom $mode')),
  );
}

void main() {
  group('a header as tall as the trigger distance after a slow pull', () {
    for (final double height in <double>[80, 100]) {
      for (final int frameMs in <int>[16, 50]) {
        for (final int extraMoves in <int>[0, 2, 6]) {
          testWidgets(
            'after the refresh the list is back at the top (height $height, '
            '$frameMs ms frames, $extraMoves extra moves)',
            (WidgetTester tester) async {
              final RefreshHarness harness =
                  await pumpRefresher(tester, header: _header(height));

              final _Result result = await _refreshWithSlowPull(
                harness,
                extraMoves: extraMoves,
                frame: Duration(milliseconds: frameMs),
              );

              expect(result.finalPixels, moreOrLessEquals(0, epsilon: 0.5),
                  reason: result.log);
              expect(harness.refreshCalls, 1);
            },
            variant: bothPlatforms,
          );
        }
      }
    }

    for (final int frameMs in <int>[16, 50]) {
      testWidgets(
        'while refreshing a header as tall as the trigger distance stays '
        'mostly on screen ($frameMs ms frames)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: _header(80));

          final _Result result = await _refreshWithSlowPull(
            harness,
            extraMoves: 0,
            frame: Duration(milliseconds: frameMs),
          );

          // The header is not pulled further into view after the release,
          // so a few pixels may stay above the edge when the spring-back has
          // already moved below the trigger; most of it must stay visible.
          expect(result.maxPixelsWhileRefreshing, lessThan(80 / 4),
              reason: result.log);
        },
        variant: bothPlatforms,
      );
    }
  });
}
