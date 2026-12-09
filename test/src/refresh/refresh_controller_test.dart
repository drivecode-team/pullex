import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../../helpers/indicator_visuals.dart' show kStatusFadeSettle;

const List<RefreshStatus> twoLevelStatuses = <RefreshStatus>[
  RefreshStatus.twoLevelOpening,
  RefreshStatus.twoLeveling,
  RefreshStatus.twoLevelClosing,
];

// Pulls the header past the trigger, releases and waits for `refreshing`.
Future<void> _pullToRefreshing(RefreshHarness harness) async {
  final WidgetTester tester = harness.tester;
  final TestGesture gesture = await slowPull(tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh,
      reason: harness.describe());
  await release(tester, gesture);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    reason: 'the pull did not start a refresh',
    harness: harness,
  );
}

// Drains timers and animations that a test does not assert on, so that no
// pending timer outlives the test.
Future<void> _drain(WidgetTester tester) =>
    pumpFor(tester, const Duration(seconds: 2),
        step: const Duration(milliseconds: 50));

// A controller owned by the test, for harnesses that need constructor
// arguments; the harness only disposes controllers it creates itself.
RefreshController _ownedController({
  bool initialRefresh = false,
  LoadStatus? initialLoadStatus,
}) {
  final RefreshController controller = RefreshController(
    initialRefresh: initialRefresh,
    initialLoadStatus: initialLoadStatus,
  );
  addTearDown(controller.dispose);
  return controller;
}

void main() {
  group('RefreshController', () {
    group('constructor', () {
      test('a new controller starts with idle header and idle footer', () {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);

        expect(controller.headerStatus, RefreshStatus.idle);
        expect(controller.footerStatus, LoadStatus.idle);
        expect(controller.initialRefresh, isFalse);
        expect(controller.position, isNull);
        expect(controller.isRefresh, isFalse);
        expect(controller.isLoading, isFalse);
        expect(controller.isTwoLevel, isFalse);
      });

      test('initial statuses are stored before any widget mounts', () {
        final RefreshController controller = RefreshController(
          initialRefreshStatus: RefreshStatus.completed,
          initialLoadStatus: LoadStatus.noMore,
        );
        addTearDown(controller.dispose);

        expect(controller.headerStatus, RefreshStatus.completed);
        expect(controller.footerStatus, LoadStatus.noMore);
      });

      testWidgets('initialLoadStatus is kept after the footer mounts',
          (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: _ownedController(initialLoadStatus: LoadStatus.noMore),
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );

        expect(harness.footerStatus, LoadStatus.noMore);
        expect(footerText(tester), 'No more data');
        harness.expectFooterLog(<LoadStatus>[]);
      });
    });

    group('refreshCompleted', () {
      late RefreshHarness harness;

      Future<void> setUpRefreshing(WidgetTester tester) async {
        harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );
        await _pullToRefreshing(harness);
        await pumpFor(tester, const Duration(milliseconds: 300));
      }

      testWidgets(
        'refreshCompleted moves refreshing to completed and then to idle '
        'after completeDuration and the spring-back',
        (WidgetTester tester) async {
          await setUpRefreshing(tester);

          harness.controller.refreshCompleted();
          expect(harness.headerStatus, RefreshStatus.completed);
          await tester.pump();
          await tester.pump(kStatusFadeSettle);
          expect(headerText(tester), 'Refresh completed');

          await pumpFor(
              tester,
              kBaseHeaderCompleteDuration -
                  kStatusFadeSettle -
                  const Duration(milliseconds: 50));
          expect(harness.headerStatus, RefreshStatus.completed);
          expect(visibleHeaderExtent(tester), greaterThan(0));

          final Duration untilIdle = await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
          expect(untilIdle, greaterThan(Duration.zero));
          expect(visibleHeaderExtent(tester), 0);
          harness.expectHeaderLog(<RefreshStatus>[
            RefreshStatus.canRefresh,
            RefreshStatus.refreshing,
            RefreshStatus.completed,
            RefreshStatus.idle,
          ]);
          expect(harness.refreshCalls, 1);
          await _drain(tester);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'refreshCompleted with resetFooterState resets a noMore footer to idle',
        (WidgetTester tester) async {
          await setUpRefreshing(tester);
          harness.controller.loadNoData();
          await tester.pump();
          await tester.pump();
          expect(harness.footerStatus, LoadStatus.noMore);

          harness.controller.refreshCompleted(resetFooterState: true);

          expect(harness.headerStatus, RefreshStatus.completed);
          expect(harness.footerStatus, LoadStatus.idle);
          await completeRefresh(harness);
          expect(harness.footerStatus, LoadStatus.idle);
          await _drain(tester);
        },
      );

      testWidgets('without resetFooterState a noMore footer stays noMore',
          (WidgetTester tester) async {
        await setUpRefreshing(tester);
        harness.controller.loadNoData();
        await tester.pump();
        await tester.pump();

        await completeRefresh(harness);

        expect(harness.footerStatus, LoadStatus.noMore);
        await _drain(tester);
      });
    });

    group('refreshCompleted while idle', () {
      testWidgets(
        'refreshCompleted while idle passes through completed and returns to '
        'idle after completeDuration without calling onRefresh',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());

          harness.controller.refreshCompleted();
          expect(harness.headerStatus, RefreshStatus.completed);
          final Duration untilIdle = await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );

          expect(untilIdle, greaterThanOrEqualTo(kBaseHeaderCompleteDuration));
          harness.expectHeaderLog(<RefreshStatus>[
            RefreshStatus.completed,
            RefreshStatus.idle,
          ]);
          expect(harness.refreshCalls, 0);
          expect(harness.position.pixels, 0);
          await _drain(tester);
        },
      );
    });

    group('refreshFailed', () {
      testWidgets(
        'refreshFailed moves refreshing to failed and then to idle',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());
          await _pullToRefreshing(harness);
          await pumpFor(tester, const Duration(milliseconds: 300));

          harness.controller.refreshFailed();
          expect(harness.headerStatus, RefreshStatus.failed);
          await tester.pump();
          await tester.pump(kStatusFadeSettle);
          expect(headerText(tester), 'Refresh failed');

          await pumpFor(
              tester,
              kBaseHeaderCompleteDuration -
                  kStatusFadeSettle -
                  const Duration(milliseconds: 50));
          expect(harness.headerStatus, RefreshStatus.failed);

          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
          expect(visibleHeaderExtent(tester), 0);
          harness.expectHeaderLog(<RefreshStatus>[
            RefreshStatus.canRefresh,
            RefreshStatus.refreshing,
            RefreshStatus.failed,
            RefreshStatus.idle,
          ]);
          await _drain(tester);
        },
        variant: bothPlatforms,
      );
    });

    group('refreshToIdle', () {
      testWidgets(
        'refreshToIdle during refreshing returns the header to idle and '
        'collapses it',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());
          await _pullToRefreshing(harness);
          await pumpFor(tester, const Duration(milliseconds: 500));
          expect(visibleHeaderExtent(tester), greaterThan(0));

          harness.controller.refreshToIdle();

          expect(harness.headerStatus, RefreshStatus.idle);
          await pumpUntil(
            tester,
            () => visibleHeaderExtent(tester) == 0,
            reason: 'the header did not collapse after refreshToIdle',
            harness: harness,
          );
          harness.expectHeaderLog(<RefreshStatus>[
            RefreshStatus.canRefresh,
            RefreshStatus.refreshing,
            RefreshStatus.idle,
          ]);
          expect(headerText(tester), 'Pull down to refresh');
          await _drain(tester);
          expect(harness.headerStatus, RefreshStatus.idle);
        },
        variant: bothPlatforms,
      );
    });

    group('resetNoData', () {
      test(
          'resetNoData changes only noMore and leaves failed and loading '
          'untouched', () {
        for (final LoadStatus status in LoadStatus.values) {
          final RefreshController controller =
              RefreshController(initialLoadStatus: status);
          addTearDown(controller.dispose);

          controller.resetNoData();

          expect(
            controller.footerStatus,
            status == LoadStatus.noMore ? LoadStatus.idle : status,
            reason: 'resetNoData from $status',
          );
        }
      });
    });

    group('loadComplete, loadFailed and loadNoData', () {
      testWidgets(
        'loadComplete, loadFailed and loadNoData take effect on the next '
        'frame, not synchronously',
        (WidgetTester tester) async {
          final Map<LoadStatus, void Function(RefreshController)> calls =
              <LoadStatus, void Function(RefreshController)>{
            LoadStatus.idle: (RefreshController c) => c.loadComplete(),
            LoadStatus.failed: (RefreshController c) => c.loadFailed(),
            LoadStatus.noMore: (RefreshController c) => c.loadNoData(),
          };
          for (final LoadStatus target in calls.keys) {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              header: const BaseHeader(),
              footer: const BaseFooter(),
              enablePullUp: true,
            );
            await flingToEnd(tester);
            expect(harness.footerStatus, LoadStatus.loading,
                reason: harness.describe());

            calls[target]!(harness.controller);

            expect(harness.footerStatus, LoadStatus.loading,
                reason: 'changed synchronously to ${harness.footerStatus}');
            await tester.pump();
            expect(harness.footerStatus, target,
                reason: 'not applied on the next frame');
            await _drain(tester);
            await harness.unmount();
          }
        },
      );
    });

    group('requestRefresh', () {
      test(
          'requestRefresh, requestLoading and requestTwoLevel on a controller '
          'that was never attached assert', () {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);

        expect(controller.requestRefresh, throwsAssertionError);
        expect(controller.requestLoading, throwsAssertionError);
        expect(controller.requestTwoLevel, throwsAssertionError);
        expect(controller.headerStatus, RefreshStatus.idle);
        expect(controller.footerStatus, LoadStatus.idle);
      });

      testWidgets(
        'requestRefresh scrolls to the header, enters refreshing and calls '
        'onRefresh once',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());
          harness.position.jumpTo(300);
          await tester.pump();

          harness.controller.requestRefresh();
          await tester.pump();
          expect(harness.headerStatus, RefreshStatus.idle);
          await pumpFor(tester, kRequestRefreshSettle);

          expect(harness.headerStatus, RefreshStatus.refreshing);
          expect(harness.refreshCalls, 1);
          expect(harness.position.pixels, lessThanOrEqualTo(0));
          expect(visibleHeaderExtent(tester), greaterThan(0));
          harness.expectHeaderLog(<RefreshStatus>[RefreshStatus.refreshing]);

          await pumpFor(tester, const Duration(seconds: 1));
          expect(harness.refreshCalls, 1);
          await completeRefresh(harness);
          await _drain(tester);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'requestRefresh with needCallback false enters refreshing without '
        'calling onRefresh',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());

          harness.controller.requestRefresh(needCallback: false);
          await pumpFor(tester, kRequestRefreshSettle);
          await tester.pump(kStatusFadeSettle);

          expect(harness.headerStatus, RefreshStatus.refreshing);
          expect(harness.refreshCalls, 0);
          harness.expectHeaderLog(<RefreshStatus>[]);
          expect(headerText(tester), 'Refreshing…');

          await completeRefresh(harness);
          expect(harness.refreshCalls, 0);
          await _drain(tester);
        },
      );

      testWidgets(
        'requestRefresh with needMove false enters refreshing without '
        'scrolling',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());
          harness.position.jumpTo(300);
          await tester.pump();
          final Offset itemBefore = tester.getTopLeft(find.text('item 6'));

          harness.controller.requestRefresh(needMove: false);
          await tester.pump();

          expect(harness.headerStatus, RefreshStatus.refreshing);
          expect(harness.refreshCalls, 1);
          await pumpFor(tester, kRequestRefreshSettle);
          expect(tester.getTopLeft(find.text('item 6')), itemBefore);
          expect(visibleHeaderExtent(tester), 0);
          // The floating header adds its height before the content, and the
          // viewport keeps the content in place by moving the offset.
          expect(harness.position.pixels, 300 + 60);

          await completeRefresh(harness);
          await _drain(tester);
        },
      );

      testWidgets(
        'requestRefresh during refreshing returns a completed future and '
        'does not call onRefresh again',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());
          harness.controller.requestRefresh();
          await pumpFor(tester, kRequestRefreshSettle);
          expect(harness.headerStatus, RefreshStatus.refreshing);

          final Future<void>? second = harness.controller.requestRefresh();
          bool completed = false;
          expect(second, isNotNull);
          second!.then((_) => completed = true);
          await tester.pump();

          expect(completed, isTrue);
          await pumpFor(tester, const Duration(seconds: 1));
          expect(harness.refreshCalls, 1);
          expect(harness.headerStatus, RefreshStatus.refreshing);
          harness.expectHeaderLog(<RefreshStatus>[RefreshStatus.refreshing]);
          await completeRefresh(harness);
          await _drain(tester);
        },
      );
    });

    group('requestLoading', () {
      testWidgets(
        'requestLoading scrolls to the end, enters loading and calls '
        'onLoading once',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: const BaseFooter(),
            enablePullUp: true,
          );

          harness.controller.requestLoading();
          await tester.pump();
          expect(harness.footerStatus, LoadStatus.idle);
          await pumpFor(tester, kRequestLoadingSettle);

          expect(harness.footerStatus, LoadStatus.loading);
          expect(harness.loadCalls, 1);
          expect(harness.position.extentAfter, moreOrLessEquals(0, epsilon: 1));
          expect(visibleFooterExtent(tester), greaterThan(0));
          harness.expectFooterLog(<LoadStatus>[LoadStatus.loading]);

          await pumpFor(tester, const Duration(seconds: 1));
          expect(harness.loadCalls, 1);
          await completeLoad(harness);
          await _drain(tester);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'requestLoading with needCallback false enters loading without '
        'calling onLoading',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: const BaseFooter(),
            enablePullUp: true,
          );

          harness.controller.requestLoading(needCallback: false);
          await pumpFor(tester, kRequestLoadingSettle);
          await tester.pump(kStatusFadeSettle);

          expect(harness.footerStatus, LoadStatus.loading);
          expect(harness.loadCalls, 0);
          harness.expectFooterLog(<LoadStatus>[]);
          expect(footerText(tester), 'Loading…');

          await completeLoad(harness);
          expect(harness.loadCalls, 0);
          await _drain(tester);
        },
      );

      testWidgets(
        'requestLoading with needMove false calls onLoading without scrolling',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: const BaseFooter(),
            enablePullUp: true,
          );

          harness.controller.requestLoading(needMove: false);
          await tester.pump();

          expect(harness.footerStatus, LoadStatus.loading);
          expect(harness.loadCalls, 1);
          await pumpFor(tester, const Duration(seconds: 1));
          expect(harness.position.pixels, 0);

          await completeLoad(harness);
          await _drain(tester);
        },
      );

      testWidgets('requestLoading during loading does nothing',
          (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );
        await flingToEnd(tester);
        expect(harness.footerStatus, LoadStatus.loading);
        final double pixels = harness.position.pixels;

        final Future<void>? second = harness.controller.requestLoading();
        bool completed = false;
        expect(second, isNotNull);
        second!.then((_) => completed = true);
        await tester.pump();

        expect(completed, isTrue);
        await pumpFor(tester, const Duration(seconds: 1));
        expect(harness.loadCalls, 1);
        expect(harness.footerStatus, LoadStatus.loading);
        expect(harness.position.pixels, pixels);
        await completeLoad(harness);
        await _drain(tester);
      });

      testWidgets('requestLoading in noMore still calls onLoading',
          (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: _ownedController(initialLoadStatus: LoadStatus.noMore),
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );

        harness.controller.requestLoading();
        await pumpFor(tester, kRequestLoadingSettle);

        expect(harness.footerStatus, LoadStatus.loading);
        expect(harness.loadCalls, 1);
        await completeLoad(harness, to: LoadStatus.noMore);
        await _drain(tester);
      });

      // With the footer hidden on a short list, requestLoading switches the
      // status to loading without calling onLoading, so the app never gets a
      // chance to end the load. This records that trap until it is fixed.
      group('pinned: may change', () {
        testWidgets(
          'requestLoading with hideFooterWhenNotFull on a short list never '
          'reaches onLoading and leaves the status loading',
          (WidgetTester tester) async {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              header: const BaseHeader(),
              footer: const BaseFooter(),
              enablePullUp: true,
              itemCount: 3,
              configuration: (Widget child) => RefreshConfiguration(
                  hideFooterWhenNotFull: true, child: child),
            );

            harness.controller.requestLoading();
            await pumpFor(tester, const Duration(seconds: 2));

            expect(harness.footerStatus, LoadStatus.loading);
            expect(harness.loadCalls, 0);
            expect(visibleFooterExtent(tester), 0);
            await _drain(tester);
          },
        );
      });
    });

    group('requestTwoLevel', () {
      testWidgets(
        'requestTwoLevel opens the second floor and calls onTwoLevel with true',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            enableTwoLevel: true,
          );

          harness.controller.requestTwoLevel();

          expect(harness.headerStatus, RefreshStatus.twoLevelOpening);
          expect(harness.controller.isTwoLevel, isTrue);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.twoLeveling,
            harness: harness,
          );
          expect(harness.twoLevelCalls, <bool>[true]);
          harness.expectHeaderLog(<RefreshStatus>[
            RefreshStatus.twoLevelOpening,
            RefreshStatus.twoLeveling,
          ]);
          expect(harness.refreshCalls, 0);

          harness.controller.twoLevelComplete();
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
          await _drain(tester);
        },
      );
    });

    group('status getters', () {
      test('isRefresh, isLoading and isTwoLevel reflect the current statuses',
          () {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);

        for (final RefreshStatus status in RefreshStatus.values) {
          controller.headerMode!.value = status;
          expect(controller.headerStatus, status);
          expect(controller.isRefresh, status == RefreshStatus.refreshing,
              reason: 'isRefresh in $status');
          expect(controller.isTwoLevel, twoLevelStatuses.contains(status),
              reason: 'isTwoLevel in $status');
          expect(controller.isLoading, isFalse,
              reason: 'isLoading in header $status');
        }
        controller.headerMode!.value = RefreshStatus.idle;
        for (final LoadStatus status in LoadStatus.values) {
          controller.footerMode!.value = status;
          expect(controller.footerStatus, status);
          expect(controller.isLoading, status == LoadStatus.loading,
              reason: 'isLoading in $status');
          expect(controller.isRefresh, isFalse,
              reason: 'isRefresh in footer $status');
          expect(controller.isTwoLevel, isFalse,
              reason: 'isTwoLevel in footer $status');
        }
      });

      test('after dispose the statuses are null and the getters are false', () {
        final RefreshController controller = RefreshController(
          initialRefreshStatus: RefreshStatus.refreshing,
          initialLoadStatus: LoadStatus.loading,
        );

        controller.dispose();

        expect(controller.headerStatus, isNull);
        expect(controller.footerStatus, isNull);
        expect(controller.isRefresh, isFalse);
        expect(controller.isLoading, isFalse);
        expect(controller.isTwoLevel, isFalse);
      });
    });

    group('dispose', () {
      void callEveryStatusMethod(RefreshController controller) {
        controller.refreshCompleted();
        controller.refreshCompleted(resetFooterState: true);
        controller.refreshFailed();
        controller.refreshToIdle();
        controller.loadComplete();
        controller.loadFailed();
        controller.loadNoData();
        controller.resetNoData();
      }

      testWidgets('status methods called after dispose do not throw',
          (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        controller.dispose();

        callEveryStatusMethod(controller);
        await tester.pump();
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(controller.headerStatus, isNull);
        expect(controller.footerStatus, isNull);
      });

      testWidgets(
          'status methods called after the refresher is unmounted and the '
          'controller disposed do not throw', (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: controller,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );
        await harness.unmount();
        controller.dispose();

        callEveryStatusMethod(controller);
        await tester.pump();
        await tester.pump();

        expect(tester.takeException(), isNull);
      });

      test('dispose can be called twice', () {
        final RefreshController controller = RefreshController();

        controller.dispose();

        expect(controller.dispose, returnsNormally);
      });
    });

    group('bindState', () {
      testWidgets(
        'binding one controller to two PullexRefresh widgets at the same '
        'time asserts',
        (WidgetTester tester) async {
          final RefreshController controller = _ownedController();
          Widget refresher() => PullexRefresh(
                controller: controller,
                header: const BaseHeader(),
                child: ListView(children: const <Widget>[Text('item')]),
              );

          await tester.pumpWidget(MaterialApp(
            localizationsDelegates: const <LocalizationsDelegate<Object?>>[
              PullexLocalizations.delegate,
            ],
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  Expanded(child: refresher()),
                  Expanded(child: refresher()),
                ],
              ),
            ),
          ));

          final Object? error = tester.takeException();
          expect(error, isA<AssertionError>());
          expect(
            error.toString(),
            contains("Don't use one PullexRefreshController with multiple "
                'PullexRefresh widgets'),
          );
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    });

    group('initialRefresh', () {
      testWidgets(
        'initialRefresh true starts a refresh after the first frame and '
        'calls onRefresh once',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            controller: _ownedController(initialRefresh: true),
            header: const BaseHeader(),
          );

          expect(harness.headerStatus, RefreshStatus.idle);
          expect(harness.refreshCalls, 0);
          await pumpFor(tester, kRequestRefreshSettle);

          expect(harness.headerStatus, RefreshStatus.refreshing);
          expect(harness.refreshCalls, 1);
          await pumpFor(tester, const Duration(seconds: 1));
          expect(harness.refreshCalls, 1);
          harness.expectHeaderLog(<RefreshStatus>[RefreshStatus.refreshing]);
          await completeRefresh(harness);
          await _drain(tester);
          expect(harness.refreshCalls, 1);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'initialRefresh does nothing when the widget is disposed before the '
        'first post-frame callback',
        (WidgetTester tester) async {
          final RefreshController controller =
              _ownedController(initialRefresh: true);
          int refreshCalls = 0;

          await tester.pumpWidget(MaterialApp(
            localizationsDelegates: const <LocalizationsDelegate<Object?>>[
              PullexLocalizations.delegate,
            ],
            home: Scaffold(
              body: _LayoutTwice(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    if (constraints.biggest.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return PullexRefresh(
                      controller: controller,
                      header: const BaseHeader(),
                      onRefresh: () => refreshCalls++,
                      child: ListView.builder(
                        itemCount: 30,
                        itemExtent: 50,
                        itemBuilder: (BuildContext context, int index) =>
                            Text('item $index'),
                      ),
                    );
                  },
                ),
              ),
            ),
          ));
          expect(controller.position, isNotNull,
              reason: 'the refresher was never laid out in the first frame');
          expect(find.byType(PullexRefresh), findsNothing);

          await pumpFor(tester, const Duration(seconds: 2));

          expect(tester.takeException(), isNull);
          expect(refreshCalls, 0);
          expect(controller.headerStatus, RefreshStatus.idle);
        },
      );
    });

    group('pinned: twoLevelComplete may return a Future in a later release',
        () {
      testWidgets('twoLevelComplete returns null', (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          enableTwoLevel: true,
        );
        harness.controller.requestTwoLevel();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.twoLeveling,
          harness: harness,
        );

        final Future<void>? result = harness.controller.twoLevelComplete();

        expect(result, isNull);
        expect(harness.headerStatus, RefreshStatus.twoLevelClosing);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
        expect(harness.twoLevelCalls, <bool>[true, false]);
        await _drain(tester);
      });
    });

    group(
        'pinned: a request in a disabled direction may report it in a later '
        'release', () {
      testWidgets('requestRefresh returns null when pull-down is disabled',
          (WidgetTester tester) async {
        // The footer binds the scroll position; without any indicator
        // requestRefresh fails its position assertion instead.
        final RefreshHarness harness = await pumpRefresher(
          tester,
          footer: const BaseFooter(),
          enablePullDown: false,
          enablePullUp: true,
        );
        expect(findHeader(), findsNothing);

        final Future<void>? result = harness.controller.requestRefresh();
        await pumpFor(tester, const Duration(seconds: 1));

        expect(result, isNull);
        expect(harness.headerStatus, RefreshStatus.idle);
        expect(harness.refreshCalls, 0);
        expect(harness.position.pixels, 0);
      });

      testWidgets('requestLoading returns null when pull-up is disabled',
          (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        expect(findFooter(), findsNothing);

        final Future<void>? result = harness.controller.requestLoading();
        await pumpFor(tester, const Duration(seconds: 1));

        expect(result, isNull);
        expect(harness.footerStatus, LoadStatus.idle);
        expect(harness.loadCalls, 0);
        expect(harness.position.pixels, 0);
      });
    });
  });
}

// Lays its child out twice in one frame, the second time with zero size, so a
// LayoutBuilder below builds a subtree and drops it again before the frame's
// post-frame callbacks run.
class _LayoutTwice extends SingleChildRenderObjectWidget {
  const _LayoutTwice({required Widget child}) : super(child: child);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLayoutTwice();
}

class _RenderLayoutTwice extends RenderProxyBox {
  @override
  void performLayout() {
    final RenderBox? child = this.child;
    if (child != null) {
      child.layout(constraints);
      child.layout(BoxConstraints.tight(Size.zero));
    }
    size = constraints.biggest;
  }
}
