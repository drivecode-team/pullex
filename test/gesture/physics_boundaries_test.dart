import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// The physics type is not exported by the barrel; the live position's physics
// is the only way to observe a runtime configuration change.
import 'package:pullex/src/internal/refresh_physics.dart';

import '../helpers/helpers.dart';

const TargetPlatformVariant iOSOnly =
    TargetPlatformVariant(<TargetPlatform>{TargetPlatform.iOS});

const TargetPlatformVariant androidOnly =
    TargetPlatformVariant(<TargetPlatform>{TargetPlatform.android});

/// Height of the default BaseHeader.
const double _headerHeight = 60;

/// A trigger distance no test pull reaches, so overscroll can be measured
/// without starting a refresh.
const double _unreachableTrigger = 10000;

/// Lets a released pull either spring back or refresh, and completes the
/// refresh when one started.
Future<void> _finishPull(RefreshHarness harness) async {
  await pumpFor(harness.tester, kRequestRefreshSettle);
  if (harness.headerStatus == RefreshStatus.refreshing) {
    await completeRefresh(harness);
  }
  await pumpUntil(
    harness.tester,
    () =>
        !harness.position.outOfRange &&
        !harness.position.isScrollingNotifier.value,
    reason: 'the list did not come to rest after the pull',
    harness: harness,
  );
}

/// Flings [harness] by [offset] and returns the smallest and largest pixels
/// seen until the list is at rest.
Future<List<double>> _flingAndTrack(
  RefreshHarness harness,
  Offset offset,
  double velocity,
) async {
  final WidgetTester tester = harness.tester;
  double lowest = harness.position.pixels;
  double highest = harness.position.pixels;
  void track() {
    final double pixels = harness.position.pixels;
    if (pixels < lowest) {
      lowest = pixels;
    }
    if (pixels > highest) {
      highest = pixels;
    }
  }

  final ScrollPosition position = harness.position;
  position.addListener(track);
  await tester.fling(harness.scrollable, offset, velocity);
  await pumpUntil(
    tester,
    () => !position.outOfRange && !position.isScrollingNotifier.value,
    reason: 'the fling did not settle',
    harness: harness,
  );
  position.removeListener(track);
  return <double>[lowest, highest];
}

void main() {
  group('RefreshPhysics overscroll at the top', () {
    testWidgets(
      'bouncing parent physics allow unbounded overscroll at the top',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());

        final TestGesture gesture = await slowPull(tester, 300);
        final double afterShortPull = harness.position.pixels;
        for (int i = 0; i < 10; i++) {
          await gesture.moveBy(const Offset(0, 30));
          await tester.pump();
        }
        final double afterLongPull = harness.position.pixels;

        expect(afterShortPull, lessThan(-(60.0 + _headerHeight)));
        expect(afterLongPull, lessThan(afterShortPull));
        await release(tester, gesture);
        await _finishPull(harness);
      },
      variant: iOSOnly,
    );

    testWidgets(
      'clamping parent physics cap the top overscroll at maxOverScrollExtent '
      'plus the header extent',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());

        final TestGesture gesture = await slowPull(tester, 400);

        expect(harness.position.pixels, -(60.0 + _headerHeight));
        await release(tester, gesture);
        await _finishPull(harness);
      },
      variant: androidOnly,
    );

    testWidgets(
      'clamping parent physics allow no underscroll at the bottom without a '
      'footer',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        harness.position.jumpTo(harness.position.maxScrollExtent);
        await tester.pump();

        final TestGesture gesture = await slowPullUp(tester, 300);

        expect(harness.position.pixels, harness.position.maxScrollExtent);
        await release(tester, gesture);
        await _finishPull(harness);
      },
      variant: androidOnly,
    );
  });

  group('RefreshConfiguration physics fields', () {
    testWidgets(
      'RefreshConfiguration maxOverScrollExtent and maxUnderScrollExtent '
      'override the platform defaults',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
          configuration: (Widget child) => RefreshConfiguration(
            maxOverScrollExtent: 30,
            maxUnderScrollExtent: 20,
            headerTriggerDistance: _unreachableTrigger,
            child: child,
          ),
        );

        TestGesture gesture = await slowPull(tester, 400);
        expect(harness.position.pixels, -(30.0 + _headerHeight));
        await release(tester, gesture);
        await _finishPull(harness);

        harness.position.jumpTo(harness.position.maxScrollExtent);
        await tester.pump();
        gesture = await slowPullUp(tester, 300);
        expect(
          harness.position.pixels,
          harness.position.maxScrollExtent + 20,
        );
        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.footerStatus == LoadStatus.loading,
          harness: harness,
        );
        await completeLoad(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'topHitBoundary and bottomHitBoundary stop a fling at the boundary',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
          configuration: (Widget child) => RefreshConfiguration(
            topHitBoundary: 20,
            bottomHitBoundary: 20,
            enableBallisticLoad: false,
            child: child,
          ),
        );
        harness.position.jumpTo(300);
        await tester.pump();

        final List<double> towardsHeader = await _flingAndTrack(
          harness,
          const Offset(0, 100),
          5000,
        );
        expect(towardsHeader.first, moreOrLessEquals(-20, epsilon: 0.01));

        harness.position.jumpTo(harness.position.maxScrollExtent - 300);
        await tester.pump();
        final List<double> towardsFooter = await _flingAndTrack(
          harness,
          const Offset(0, -100),
          5000,
        );
        expect(
          towardsFooter.last,
          moreOrLessEquals(
            harness.position.maxScrollExtent + 20,
            epsilon: 0.01,
          ),
        );
        expect(harness.headerStatus, RefreshStatus.idle);
        expect(harness.footerStatus, LoadStatus.idle);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'dragSpeedRatio scales the overscroll distance',
      (WidgetTester tester) async {
        Future<double> overscrollWith(double ratio) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            refresherKey: ValueKey<double>(ratio),
            header: const BaseHeader(),
            configuration: (Widget child) => RefreshConfiguration(
              dragSpeedRatio: ratio,
              headerTriggerDistance: _unreachableTrigger,
              child: child,
            ),
          );
          final TestGesture gesture = await slowPull(tester, 100);
          final double overscroll = -harness.position.pixels;
          await release(tester, gesture);
          await _finishPull(harness);
          return overscroll;
        }

        final double full = await overscrollWith(1.0);
        final double half = await overscrollWith(0.5);

        expect(half, greaterThan(0));
        expect(half, lessThan(full));
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'changing a physics field in RefreshConfiguration at runtime is '
      'applied to the live scroll position',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          configuration: (Widget child) => RefreshConfiguration(
            headerTriggerDistance: _unreachableTrigger,
            child: child,
          ),
        );

        final double platformDefault =
            defaultTargetPlatform == TargetPlatform.iOS ? double.infinity : 60;
        expect(
          harness.position.physics,
          isA<RefreshPhysics>().having(
            (RefreshPhysics physics) => physics.maxOverScrollExtent,
            'maxOverScrollExtent',
            platformDefault,
          ),
        );

        await harness.rebuild(
          configuration: (Widget child) => RefreshConfiguration(
            maxOverScrollExtent: 20,
            headerTriggerDistance: _unreachableTrigger,
            child: child,
          ),
        );

        expect(
          harness.position.physics,
          isA<RefreshPhysics>().having(
            (RefreshPhysics physics) => physics.maxOverScrollExtent,
            'maxOverScrollExtent',
            20,
          ),
        );
        final TestGesture gesture = await slowPull(tester, 400);
        expect(harness.position.pixels, -(20.0 + _headerHeight));
        await release(tester, gesture);
        await _finishPull(harness);
      },
      variant: bothPlatforms,
    );
  });

  group('ScrollView physics passed to PullexRefresh', () {
    testWidgets(
      'NeverScrollableScrollPhysics blocks drag refresh while requestRefresh '
      'with needMove false still works',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          physics: const NeverScrollableScrollPhysics(),
        );

        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        expect(harness.position.pixels, 0);
        expect(harness.headerStatus, RefreshStatus.idle);
        await release(tester, gesture);
        await pumpFor(tester, const Duration(milliseconds: 500));
        expect(harness.refreshCalls, 0);

        harness.controller.requestRefresh(needMove: false);
        await tester.pump();

        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );

    group('pinned: may change', () {
      testWidgets(
        'AlwaysScrollableScrollPhysics with a bouncing parent is treated as '
        'clamping on Android',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
          );

          final TestGesture gesture = await slowPull(tester, 400);

          expect(harness.position.pixels, -(60.0 + _headerHeight));
          await release(tester, gesture);
          await _finishPull(harness);
        },
        variant: androidOnly,
      );
    });
  });
}
