import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../header_cases.dart';

// Drags the held gesture back towards the list until less than [overscroll]
// pixels of the header remain pulled out.
Future<void> dragBackUntil(
  WidgetTester tester,
  RefreshHarness harness,
  TestGesture gesture, {
  required double overscroll,
}) async {
  for (int i = 0; i < 40 && -harness.position.pixels >= overscroll; i++) {
    await gesture.moveBy(const Offset(0, -5));
    await tester.pump();
  }
  expect(-harness.position.pixels, lessThan(overscroll));
}

double listTop(WidgetTester tester, RefreshHarness harness) {
  return tester.getTopLeft(find.text('item 0')).dy -
      tester.getTopLeft(harness.scrollable).dy;
}

void main() {
  group('RefreshIndicator state machine', () {
    for (final HeaderCase headerCase in headerCases) {
      group('$headerCase', () {
        testWidgets(
          'pulling less than headerTriggerDistance and releasing returns to '
          'idle without calling onRefresh',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                (await headerCase.pump(tester)).harness;

            final TestGesture gesture =
                await slowPull(tester, kPullBelowTrigger);
            expect(harness.position.pixels, lessThan(0));
            expect(harness.headerStatus, RefreshStatus.idle);
            await release(tester, gesture);
            await pumpUntil(
              tester,
              () => harness.position.pixels == 0,
              reason: 'the list did not spring back',
              harness: harness,
            );
            await pumpFor(tester, const Duration(milliseconds: 500));

            expect(harness.headerStatus, RefreshStatus.idle);
            harness.expectHeaderLog(<RefreshStatus>[]);
            expect(harness.refreshCalls, 0);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'pulling past headerTriggerDistance enters canRefresh before release',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                (await headerCase.pump(tester)).harness;

            final TestGesture gesture = await slowPull(tester, kPullToRefresh);

            expect(-harness.position.pixels, greaterThanOrEqualTo(80));
            expect(harness.headerStatus, RefreshStatus.canRefresh);
            harness.expectHeaderLog(<RefreshStatus>[RefreshStatus.canRefresh]);
            expect(harness.refreshCalls, 0);

            await release(tester, gesture);
            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.refreshing,
              harness: harness,
            );
            await completeRefresh(harness);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'dragging back below the trigger before release returns canRefresh '
          'to idle',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                (await headerCase.pump(tester)).harness;

            final TestGesture gesture = await slowPull(tester, kPullToRefresh);
            expect(harness.headerStatus, RefreshStatus.canRefresh);
            await dragBackUntil(tester, harness, gesture, overscroll: 40);
            expect(harness.headerStatus, RefreshStatus.idle);
            await release(tester, gesture);
            await pumpFor(tester, const Duration(seconds: 1));

            harness.expectHeaderLog(<RefreshStatus>[
              RefreshStatus.canRefresh,
              RefreshStatus.idle,
            ]);
            expect(harness.refreshCalls, 0);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'releasing in canRefresh enters refreshing and calls onRefresh '
          'exactly once',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                (await headerCase.pump(tester)).harness;

            await pullToRefreshing(tester, harness);
            await pumpFor(tester, const Duration(seconds: 1));

            expect(harness.headerStatus, RefreshStatus.refreshing);
            expect(harness.controller.isRefresh, isTrue);
            expect(harness.refreshCalls, 1);
            await completeRefresh(harness);
            expect(harness.refreshCalls, 1);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'a successful cycle logs idle, canRefresh, refreshing, completed, '
          'idle',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                (await headerCase.pump(tester)).harness;
            expect(harness.headerStatus, RefreshStatus.idle);

            await pullToRefreshing(tester, harness);
            await completeRefresh(harness);

            harness.expectHeaderLog(<RefreshStatus>[
              RefreshStatus.canRefresh,
              RefreshStatus.refreshing,
              RefreshStatus.completed,
              RefreshStatus.idle,
            ]);
            await pumpFor(tester, const Duration(milliseconds: 500));
            expect(harness.headerStatus, RefreshStatus.idle);
            expect(harness.position.pixels, 0);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'a failed cycle logs idle, canRefresh, refreshing, failed, idle',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                (await headerCase.pump(tester)).harness;
            expect(harness.headerStatus, RefreshStatus.idle);

            await pullToRefreshing(tester, harness);
            await completeRefresh(harness, failed: true);

            harness.expectHeaderLog(<RefreshStatus>[
              RefreshStatus.canRefresh,
              RefreshStatus.refreshing,
              RefreshStatus.failed,
              RefreshStatus.idle,
            ]);
            await pumpFor(tester, const Duration(milliseconds: 500));
            expect(harness.position.pixels, 0);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'the header stays completed until it is fully hidden and only then '
          'becomes idle',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                (await headerCase.pump(tester)).harness;
            await pullToRefreshing(tester, harness);
            await pumpFor(tester, const Duration(milliseconds: 600));

            harness.controller.refreshCompleted();
            await tester.pump();
            expect(harness.headerLog.last, isNot(RefreshStatus.refreshing));
            if (headerCase.height > 0) {
              expect(harness.headerStatus, RefreshStatus.completed);
              expect(visibleHeaderExtent(tester), greaterThan(0));
            } else {
              // The zero-height proxy is never visible and its linked
              // endRefresh returns at once, so it is idle in the same frame.
              expect(harness.headerStatus, RefreshStatus.idle);
              harness.expectHeaderLog(<RefreshStatus>[
                RefreshStatus.canRefresh,
                RefreshStatus.refreshing,
                RefreshStatus.completed,
                RefreshStatus.idle,
              ]);
            }

            final List<String> unexpected = <String>[];
            await pumpUntil(
              tester,
              () {
                final RefreshStatus? status = harness.headerStatus;
                if (status != RefreshStatus.completed &&
                    status != RefreshStatus.idle) {
                  unexpected.add('$status');
                }
                return status == RefreshStatus.idle;
              },
              harness: harness,
            );
            expect(unexpected, isEmpty);
            expect(visibleHeaderExtent(tester), 0,
                reason: 'the header became idle while still visible');

            await pumpFor(tester, const Duration(milliseconds: 500));
            expect(harness.headerStatus, RefreshStatus.idle);
            expect(visibleHeaderExtent(tester), 0);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'skipCanRefresh enters refreshing as soon as the trigger is crossed '
          'while still dragging',
          (WidgetTester tester) async {
            final RefreshHarness harness = (await headerCase.pump(
              tester,
              configuration: (Widget child) =>
                  RefreshConfiguration(skipCanRefresh: true, child: child),
            ))
                .harness;

            final TestGesture gesture = await slowPull(tester, kPullToRefresh);
            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.refreshing,
              reason: 'the header did not refresh while the pointer was down',
              harness: harness,
            );
            expect(harness.refreshCalls, 1);
            harness.expectHeaderLog(<RefreshStatus>[RefreshStatus.refreshing]);

            await release(tester, gesture);
            await completeRefresh(harness);
            expect(harness.refreshCalls, 1);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'enablePullDown false keeps the header idle on any overscroll',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                (await headerCase.pump(tester, enablePullDown: false)).harness;
            expect(findHeader(), findsNothing);

            await pull(tester, 400);
            await pumpFor(tester, const Duration(seconds: 1));

            expect(harness.headerStatus, RefreshStatus.idle);
            harness.expectHeaderLog(<RefreshStatus>[]);
            expect(harness.refreshCalls, 0);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'the header occupies its height in layout while refreshing and zero '
          'when idle',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                (await headerCase.pump(tester)).harness;
            expect(listTop(tester, harness), 0);

            await pullToRefreshing(tester, harness);
            await pumpFor(tester, const Duration(seconds: 1));

            // Front-style headers paint over the list instead of pushing it
            // down.
            final double layoutExtent =
                headerCase.refreshStyle == RefreshStyle.front
                    ? 0
                    : headerCase.height;
            expect(listTop(tester, harness),
                moreOrLessEquals(layoutExtent, epsilon: 0.5));

            await completeRefresh(harness);
            await pumpFor(tester, const Duration(milliseconds: 500));
            expect(listTop(tester, harness), 0);
          },
          variant: bothPlatforms,
        );

        // Front-style headers and the zero-height proxy become idle in the
        // frame their end animation finishes, so only headers that spring back
        // have a completed phase the user could drag in.
        if (headerCase.refreshStyle != RefreshStyle.front &&
            !headerCase.linked) {
          testWidgets(
            'with enableScrollWhenRefreshCompleted false the list cannot be '
            'dragged while completed',
            (WidgetTester tester) async {
              final RefreshHarness harness =
                  (await headerCase.pump(tester)).harness;
              await pullToRefreshing(tester, harness);
              await pumpFor(tester, const Duration(milliseconds: 600));

              harness.controller.refreshCompleted();
              await tester.pump();
              await pumpUntil(
                tester,
                () => harness.position.pixels < -1,
                reason: 'the completed header did not start springing back',
                harness: harness,
              );
              expect(harness.headerStatus, RefreshStatus.completed);

              await tester.drag(harness.scrollable, const Offset(0, -300));
              await pumpUntil(
                tester,
                () => harness.headerStatus == RefreshStatus.idle,
                harness: harness,
              );
              await pumpFor(tester, const Duration(milliseconds: 500));

              expect(harness.position.pixels, 0,
                  reason: 'the drag scrolled the list while completed');
            },
            variant: bothPlatforms,
          );
        }
      });
    }

    group('enableBallisticRefresh', () {
      for (final HeaderCase headerCase in headerCases) {
        testWidgets(
          'enableBallisticRefresh starts a refresh when a fling overscrolls '
          'past the trigger ($headerCase)',
          (WidgetTester tester) async {
            final RefreshHarness harness = (await headerCase.pump(
              tester,
              configuration: (Widget child) => RefreshConfiguration(
                enableBallisticRefresh: true,
                // Clamping physics stop a fling at the top edge by default.
                topHitBoundary: double.infinity,
                child: child,
              ),
            ))
                .harness;
            await tester.drag(harness.scrollable, const Offset(0, -400));
            await pumpFor(tester, const Duration(seconds: 1));
            expect(harness.position.pixels, greaterThan(300));

            await tester.fling(harness.scrollable, const Offset(0, 200), 4000);
            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.refreshing,
              harness: harness,
            );

            harness.expectHeaderLog(<RefreshStatus>[
              RefreshStatus.canRefresh,
              RefreshStatus.refreshing,
            ]);
            expect(harness.refreshCalls, 1);
            await completeRefresh(harness);
          },
          variant: bothPlatforms,
        );
      }

      testWidgets(
        'without enableBallisticRefresh the same fling does not refresh',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            configuration: (Widget child) => RefreshConfiguration(
              topHitBoundary: double.infinity,
              child: child,
            ),
          );
          await tester.drag(harness.scrollable, const Offset(0, -400));
          await pumpFor(tester, const Duration(seconds: 1));

          await tester.fling(harness.scrollable, const Offset(0, 200), 4000);
          await pumpFor(tester, const Duration(seconds: 2));

          expect(harness.headerStatus, RefreshStatus.idle);
          expect(harness.refreshCalls, 0);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'on clamping physics the default topHitBoundary stops the fling at '
        'the edge, so it does not refresh',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            configuration: (Widget child) => RefreshConfiguration(
              enableBallisticRefresh: true,
              child: child,
            ),
          );
          await tester.drag(harness.scrollable, const Offset(0, -400));
          await pumpFor(tester, const Duration(seconds: 1));

          await tester.fling(harness.scrollable, const Offset(0, 200), 4000);
          double minPixels = 0;
          for (int i = 0; i < 60; i++) {
            await tester.pump(kFrame);
            if (harness.position.pixels < minPixels) {
              minPixels = harness.position.pixels;
            }
          }

          expect(minPixels, 0);
          harness.expectHeaderLog(<RefreshStatus>[]);
          expect(harness.refreshCalls, 0);
        },
        variant: const TargetPlatformVariant(
            <TargetPlatform>{TargetPlatform.android}),
      );
    });

    group('refreshStyle', () {
      // Pulls a BaseHeader of [style] out by about 100 pixels and returns the
      // overscroll, with the pointer still down.
      Future<double> holdPull(
        WidgetTester tester,
        RefreshStyle style,
      ) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: BaseHeader(refreshStyle: style),
        );
        await slowPull(tester, kPullToRefresh);
        expect(harness.headerStatus, RefreshStatus.canRefresh);
        return -harness.position.pixels;
      }

      testWidgets(
        'refreshStyle follow, unFollow, behind and front place the indicator '
        'as documented during a pull (follow)',
        (WidgetTester tester) async {
          final double overscroll = await holdPull(tester, RefreshStyle.follow);

          final Rect header = headerRect(tester);
          expect(header.height, 60);
          expect(header.bottom, moreOrLessEquals(overscroll, epsilon: 0.5));
          expect(tester.getTopLeft(find.text('item 0')).dy,
              moreOrLessEquals(header.bottom, epsilon: 0.5));
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'refreshStyle follow, unFollow, behind and front place the indicator '
        'as documented during a pull (unFollow)',
        (WidgetTester tester) async {
          final double overscroll =
              await holdPull(tester, RefreshStyle.unFollow);

          final Rect header = headerRect(tester);
          expect(overscroll, greaterThan(60));
          expect(header.top, 0);
          expect(header.bottom, 60);
          expect(tester.getTopLeft(find.text('item 0')).dy,
              moreOrLessEquals(overscroll, epsilon: 0.5));
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'unFollow follows the list until the header is fully visible',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(refreshStyle: RefreshStyle.unFollow),
          );
          await slowPull(tester, 60, steps: 4);
          final double overscroll = -harness.position.pixels;
          expect(overscroll, lessThan(60));

          expect(headerRect(tester).bottom,
              moreOrLessEquals(overscroll, epsilon: 0.5));
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'refreshStyle follow, unFollow, behind and front place the indicator '
        'as documented during a pull (behind)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(refreshStyle: RefreshStyle.behind),
          );
          final TestGesture gesture = await slowPull(tester, 40, steps: 4);
          final double shortPull = -harness.position.pixels;
          expect(shortPull, lessThan(60));
          expect(headerRect(tester).top, 0);
          expect(headerRect(tester).height,
              moreOrLessEquals(shortPull, epsilon: 0.5));

          for (int i = 0; i < 8; i++) {
            await gesture.moveBy(const Offset(0, 20));
            await tester.pump();
          }
          final double overscroll = -harness.position.pixels;
          expect(overscroll, greaterThan(60));
          expect(headerRect(tester).top, 0);
          expect(headerRect(tester).height, 60);
          expect(tester.getTopLeft(find.text('item 0')).dy,
              moreOrLessEquals(overscroll, epsilon: 0.5));
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'refreshStyle follow, unFollow, behind and front place the indicator '
        'as documented during a pull (front)',
        (WidgetTester tester) async {
          final double overscroll = await holdPull(tester, RefreshStyle.front);

          expect(overscroll, greaterThan(80));
          expect(headerRect(tester), const Rect.fromLTWH(0, 0, 400, 60));
          expect(tester.getTopLeft(find.text('item 0')).dy, 0);
        },
        variant: bothPlatforms,
      );
    });

    group('WaterDropHeader', () {
      testWidgets(
        'WaterDropHeader enters refreshing only after its ready animation, '
        'about 550 ms after release',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const WaterDropHeader());
          final TestGesture gesture = await slowPull(tester, kPullToRefresh);
          expect(harness.headerStatus, RefreshStatus.canRefresh);

          await release(tester, gesture);
          await pumpFor(tester, const Duration(milliseconds: 300));
          expect(harness.headerStatus, RefreshStatus.canRefresh);
          expect(harness.refreshCalls, 0);

          final Duration elapsed = await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.refreshing,
            harness: harness,
          );
          // Observed 416 ms (iOS) and 432 ms (Android) with 16 ms frames; the
          // ready animation runs 400 ms scaled by the drop's stretch.
          expect(
            const Duration(milliseconds: 300) + elapsed,
            lessThanOrEqualTo(const Duration(milliseconds: 650)),
          );
          expect(harness.refreshCalls, 1);
          await completeRefresh(harness);
        },
        variant: bothPlatforms,
      );
    });

    group('CustomHeader', () {
      testWidgets(
        'CustomHeader reports increasing offsets to onOffsetChange during a '
        'pull',
        (WidgetTester tester) async {
          final List<double> offsets = <double>[];
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: CustomHeader(
              onOffsetChange: offsets.add,
              builder: (BuildContext context, RefreshStatus? mode) =>
                  const SizedBox(height: 60),
            ),
          );

          final TestGesture gesture = await slowPull(tester, kPullToRefresh);

          expect(offsets, isNotEmpty);
          for (int i = 1; i < offsets.length; i++) {
            expect(offsets[i], greaterThanOrEqualTo(offsets[i - 1]),
                reason: 'offsets were $offsets');
          }
          expect(offsets.last,
              moreOrLessEquals(-harness.position.pixels, epsilon: 0.01));
          expect(offsets.last, greaterThan(80));
          await release(tester, gesture);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.refreshing,
            harness: harness,
          );
          await completeRefresh(harness);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'CustomHeader calls onModeChange per transition, onResetValue on idle '
        'and awaits readyToRefresh and endRefresh',
        (WidgetTester tester) async {
          final List<RefreshStatus?> modes = <RefreshStatus?>[];
          final List<RefreshStatus?> resetIn = <RefreshStatus?>[];
          late RefreshHarness harness;
          Completer<void> ready = Completer<void>();
          Completer<void> end = Completer<void>();
          harness = await pumpRefresher(
            tester,
            header: CustomHeader(
              onModeChange: modes.add,
              onResetValue: () => resetIn.add(harness.headerStatus),
              readyToRefresh: () => ready.future,
              endRefresh: () => end.future,
              builder: (BuildContext context, RefreshStatus? mode) =>
                  const SizedBox(height: 60),
            ),
          );

          final TestGesture gesture = await slowPull(tester, kPullToRefresh);
          await release(tester, gesture);
          await pumpFor(tester, const Duration(seconds: 2));
          expect(harness.headerStatus, RefreshStatus.canRefresh,
              reason: 'refreshing started before readyToRefresh completed');
          expect(harness.refreshCalls, 0);

          ready.complete();
          await tester.pump();
          expect(harness.headerStatus, RefreshStatus.refreshing);
          expect(harness.refreshCalls, 1);
          await pumpFor(tester, const Duration(milliseconds: 600));

          harness.controller.refreshCompleted();
          await pumpFor(tester, const Duration(seconds: 2));
          expect(harness.headerStatus, RefreshStatus.completed,
              reason: 'the header left completed before endRefresh completed');
          expect(visibleHeaderExtent(tester), 60);

          end.complete();
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );

          expect(modes, <RefreshStatus>[
            RefreshStatus.canRefresh,
            RefreshStatus.refreshing,
            RefreshStatus.completed,
            RefreshStatus.idle,
          ]);
          // resetValue also runs when the header arms in canRefresh.
          expect(resetIn, <RefreshStatus>[
            RefreshStatus.canRefresh,
            RefreshStatus.idle,
          ]);
          ready = Completer<void>();
          end = Completer<void>();
        },
        variant: bothPlatforms,
      );
    });

    group('pinned: the refresh haptic may change in a later release', () {
      for (final HeaderCase headerCase in headerCases) {
        testWidgets(
          'enableRefreshVibrate sends one HapticFeedback.vibrate on refreshing '
          'and none by default',
          (WidgetTester tester) async {
            final PlatformCallRecorder calls = recordPlatformCalls(tester);
            final HeaderSetup setup = await headerCase.pump(
              tester,
              configuration: (Widget child) =>
                  RefreshConfiguration(child: child),
            );
            final RefreshHarness harness = setup.harness;

            await pullToRefreshing(tester, harness);
            await completeRefresh(harness);
            expect(calls.haptics, isEmpty);

            await setup.rebuildWith(
              (Widget child) => RefreshConfiguration(
                  enableRefreshVibrate: true, child: child),
            );
            await pullToRefreshing(tester, harness);
            await pumpFor(tester, const Duration(milliseconds: 500));
            expect(calls.hapticTypes, <String?>[null]);
            await completeRefresh(harness);
            expect(calls.hapticTypes, <String?>[null]);
          },
          variant: bothPlatforms,
        );
      }
    });
  });
}
