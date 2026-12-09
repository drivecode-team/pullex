import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import 'pump_refresher.dart';

/// One frame at 60 Hz, the default step of [pumpUntil] and [pumpFor].
const Duration kFrame = Duration(milliseconds: 16);

/// The delay `requestRefresh` and `requestLoading` wait before animating.
const Duration kRequestDelay = Duration(milliseconds: 50);

/// The default animation duration of `RefreshController.requestRefresh`.
const Duration kRequestRefreshAnimation = Duration(milliseconds: 500);

/// The default animation duration of `RefreshController.requestLoading`.
const Duration kRequestLoadingAnimation = Duration(milliseconds: 300);

/// Fake time after which a default `requestRefresh()` has reached
/// `refreshing` (50 ms delay + 500 ms animation + margin).
const Duration kRequestRefreshSettle = Duration(milliseconds: 600);

/// Fake time after which a default `requestLoading()` has reached `loading`
/// (50 ms delay + 300 ms animation + three frames).
const Duration kRequestLoadingSettle = Duration(milliseconds: 398);

/// Time from `release` to `refreshing` for `WaterDropHeader` with 16 ms
/// frames: 416 ms on iOS and 432 ms on Android, so this is the longer one.
///
/// The header shrinks its drop with a 400 ms animation before it reports
/// `refreshing`.
const Duration kWaterDropRefreshDelay = Duration(milliseconds: 432);

/// `completeDuration` of `BaseHeader`, `WaterDropHeader`, `CustomHeader` and
/// `TwoLevelHeader`.
const Duration kBaseHeaderCompleteDuration = Duration(milliseconds: 600);

/// The default `completeDuration` of a `RefreshIndicator` subclass that does
/// not override it (for example `MaterialHeader`).
const Duration kIndicatorCompleteDuration = Duration(milliseconds: 500);

/// `completeDuration` of `BaseFooter`.
const Duration kBaseFooterCompleteDuration = Duration(milliseconds: 300);

/// The default timeout of [pumpUntil], in fake time.
const Duration kPumpUntilTimeout = Duration(seconds: 5);

/// Pumps [step] at a time until [condition] holds and returns the fake time
/// that passed.
///
/// This is the only settle primitive: it never waits on looping spinners.
/// After [timeout] it fails with [reason] and, when given, the [harness]
/// statuses and logs.
Future<Duration> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration step = kFrame,
  Duration timeout = kPumpUntilTimeout,
  String? reason,
  RefreshHarness? harness,
}) async {
  Duration elapsed = Duration.zero;
  while (!condition()) {
    if (elapsed >= timeout) {
      fail(<String>[
        'pumpUntil timed out after ${timeout.inMilliseconds} ms of fake time'
            '${reason == null ? '.' : ': $reason'}',
        if (harness != null) harness.describe(),
      ].join('\n'));
    }
    await tester.pump(step);
    elapsed += step;
  }
  return elapsed;
}

/// Pumps frames of [step] until [total] fake time has passed; the last frame
/// is shortened to land exactly on [total].
Future<void> pumpFor(
  WidgetTester tester,
  Duration total, {
  Duration step = kFrame,
}) async {
  Duration elapsed = Duration.zero;
  while (elapsed < total) {
    final Duration remaining = total - elapsed;
    final Duration next = remaining < step ? remaining : step;
    await tester.pump(next);
    elapsed += next;
  }
}

/// Completes the current refresh (or fails it when [failed] is `true`) and
/// pumps until the header is back to `idle`.
Future<void> completeRefresh(RefreshHarness harness, {bool failed = false}) {
  if (failed) {
    harness.controller.refreshFailed();
  } else {
    harness.controller.refreshCompleted();
  }
  return pumpUntil(
    harness.tester,
    () => harness.headerStatus == RefreshStatus.idle,
    reason: 'the header did not return to idle after '
        '${failed ? 'refreshFailed' : 'refreshCompleted'}()',
    harness: harness,
  );
}

/// Ends the current load with [to] (`idle`, `failed` or `noMore`) and pumps
/// until the footer has collapsed and scrolling stopped.
///
/// The controller applies footer statuses in a post-frame callback, so this
/// pumps two frames before waiting for the footer's `completeDuration` and
/// the spring-back.
///
/// `tester.pump()` renders a frame only when one is scheduled.
/// `loadComplete`, `loadFailed` and `loadNoData` schedule the frame that
/// applies the status, so this also works with a footer that does not
/// animate. Tests of that scheduling check `tester.binding.hasScheduledFrame`
/// themselves.
Future<void> completeLoad(
  RefreshHarness harness, {
  LoadStatus to = LoadStatus.idle,
}) async {
  final WidgetTester tester = harness.tester;
  switch (to) {
    case LoadStatus.idle:
      harness.controller.loadComplete();
      break;
    case LoadStatus.failed:
      harness.controller.loadFailed();
      break;
    case LoadStatus.noMore:
      harness.controller.loadNoData();
      break;
    case LoadStatus.canLoading:
    case LoadStatus.loading:
      throw ArgumentError.value(
          to,
          'to',
          'A load can only end in idle, '
              'failed or noMore');
  }
  await tester.pump();
  await tester.pump();
  expect(
    harness.footerStatus,
    to,
    reason: 'the footer did not switch to $to.\n${harness.describe()}',
  );
  await pumpFor(tester, kBaseFooterCompleteDuration + kFrame);
  await pumpUntil(
    tester,
    () {
      final ScrollPosition? position = harness.controller.position;
      return position == null ||
          (!position.outOfRange && !position.isScrollingNotifier.value);
    },
    reason: 'the footer did not collapse after the load ended with $to',
    harness: harness,
  );
}
