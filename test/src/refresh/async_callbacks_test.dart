import 'dart:async';

import 'package:flutter/foundation.dart' show AsyncCallback;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// The type of the physics PullexRefresh.builder hands to its builder.
import 'package:pullex/src/internal/refresh_physics.dart' show RefreshPhysics;

import '../../helpers/helpers.dart';

class _OfflineException implements Exception {
  const _OfflineException();
}

class _Repository {
  Future<List<int>> fetchItems() => Future<List<int>>.value(<int>[1, 2, 3]);
}

const List<RefreshStatus> _completedCycle = <RefreshStatus>[
  RefreshStatus.refreshing,
  RefreshStatus.completed,
  RefreshStatus.idle,
];

const List<RefreshStatus> _failedCycle = <RefreshStatus>[
  RefreshStatus.refreshing,
  RefreshStatus.failed,
  RefreshStatus.idle,
];

// Errors that are not an Exception: they fail the side and are reported.
final Map<String, Object> _bugs = <String, Object>{
  'a StateError': StateError('bug'),
  'an ArgumentError': ArgumentError('bug'),
  'a String': 'thrown string',
};

Future<void> _settle(WidgetTester tester) {
  return pumpFor(tester, kResultSettle, step: kSlowFrame);
}

void _expectReport(
  List<FlutterErrorDetails> reports,
  Object error,
  String callback,
) {
  expect(reports, hasLength(1), reason: 'reports: $reports');
  final FlutterErrorDetails report = reports.single;
  expect(report.exception, same(error));
  expect(report.library, 'pullex');
  expect(
      '${report.context}', contains('while running PullexRefresh.$callback'));
}

void main() {
  group('PullexRefresh.onRefresh without onRefreshAsync', () {
    testWidgets(
      'an async function passed as onRefresh leaves the header refreshing '
      'until refreshCompleted (AC 1)',
      (WidgetTester tester) async {
        final Completer<void> request = Completer<void>();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          onRefresh: () async {
            await request.future;
          },
        );

        await pull(tester, kPullToRefresh);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        request.complete();
        await _settle(tester);

        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
        expect(harness.headerStatus, RefreshStatus.idle);
      },
      variant: bothPlatforms,
    );
  });

  group('PullexRefresh.onRefreshAsync', () {
    late ControlledCallback refresh;

    setUp(() {
      refresh = ControlledCallback();
    });

    group('settled by its future', () {
      testWidgets(
        'requestRefresh calls it once, a value completes the header and the '
        'header returns to idle (AC 2)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, onRefreshAsync: refresh.call);

          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
          expect(harness.headerStatus, RefreshStatus.refreshing);

          refresh.single.complete();
          await tester.pump();
          expect(harness.headerStatus, RefreshStatus.completed);
          await _settle(tester);

          harness.expectHeaderLog(_completedCycle);
          expect(harness.refreshAsyncCalls, 1);
          expect(harness.refreshCalls, 0);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'a pull past the trigger calls it once, a value completes the header '
        'and the header returns to idle (AC 2)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, onRefreshAsync: refresh.call);

          final TestGesture gesture = await slowPull(tester, kPullToRefresh);
          expect(harness.headerStatus, RefreshStatus.canRefresh);
          await release(tester, gesture);
          await pumpUntil(
            tester,
            () => harness.refreshAsyncCalls > 0,
            reason: 'onRefreshAsync was not called after the pull',
            harness: harness,
          );
          expect(harness.headerStatus, RefreshStatus.refreshing);

          refresh.single.complete();
          await tester.pump();
          expect(harness.headerStatus, RefreshStatus.completed);
          await _settle(tester);

          harness.expectHeaderLog(<RefreshStatus>[
            RefreshStatus.canRefresh,
            ..._completedCycle,
          ]);
          expect(harness.refreshAsyncCalls, 1);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'the header completes in the microtask the future settles in, '
        'before the next frame (rule 15)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, onRefreshAsync: refresh.call);
          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

          refresh.single.complete();
          await tester.idle();

          expect(harness.headerStatus, RefreshStatus.completed);
          await _settle(tester);
        },
      );

      testWidgets(
        'a future of a non-void value completes the header with no error in '
        'the zone (AC 15)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            onRefreshAsync: () => Future<List<int>>.value(<int>[1]),
          );

          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
          expect(harness.headerStatus, RefreshStatus.completed);
          await _settle(tester);

          harness.expectHeaderLog(_completedCycle);
          expect(tester.takeException(), isNull);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'a method tear-off returning Future<List<int>> completes the header '
        '(AC 15)',
        (WidgetTester tester) async {
          final _Repository repository = _Repository();
          final RefreshHarness harness = await pumpRefresher(
            tester,
            onRefreshAsync: repository.fetchItems,
          );

          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
          expect(harness.headerStatus, RefreshStatus.completed);
          expect(tester.takeException(), isNull);
          await _settle(tester);
        },
      );
    });

    group('failing future', () {
      final Map<String, Exception> exceptions = <String, Exception>{
        'a TimeoutException': TimeoutException('timed out'),
        'an app Exception': const _OfflineException(),
      };
      for (final MapEntry<String, Exception> exception in exceptions.entries) {
        testWidgets(
          '${exception.key} fails the header without a report (AC 3)',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                await pumpRefresher(tester, onRefreshAsync: refresh.call);

            final List<FlutterErrorDetails> reports =
                await captureFlutterErrors(() async {
              await startRefresh(tester, harness.controller);
              expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

              refresh.single.completeError(exception.value);
              await tester.pump();
              expect(harness.headerStatus, RefreshStatus.failed);
              await _settle(tester);
            });

            expect(reports, isEmpty);
            expect(tester.takeException(), isNull);
            harness.expectHeaderLog(_failedCycle);
          },
          variant: bothPlatforms,
        );
      }

      for (final MapEntry<String, Object> bug in _bugs.entries) {
        testWidgets(
          '${bug.key} fails the header, then is reported once with library '
          'pullex (AC 4)',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                await pumpRefresher(tester, onRefreshAsync: refresh.call);
            final StackTrace stack = StackTrace.current;
            RefreshStatus? statusWhenReported;

            final List<FlutterErrorDetails> reports =
                await captureFlutterErrors(
              () async {
                await startRefresh(tester, harness.controller);
                expect(harness.refreshAsyncCalls, 1,
                    reason: harness.describe());

                refresh.single.completeError(bug.value, stack);
                await tester.pump();
                expect(harness.headerStatus, RefreshStatus.failed);
                await _settle(tester);
              },
              onReport: (_) => statusWhenReported = harness.headerStatus,
            );

            _expectReport(reports, bug.value, 'onRefreshAsync');
            expect(reports.single.stack, same(stack));
            expect(statusWhenReported, RefreshStatus.failed,
                reason: 'the header fails before the error is reported');
            harness.expectHeaderLog(_failedCycle);
          },
        );
      }

      testWidgets(
        'a StateError reaches the test binding as the one exception (AC 4)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, onRefreshAsync: refresh.call);
          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

          final StateError error = StateError('bug');
          refresh.single.completeError(error);
          await tester.pump();

          expect(harness.headerStatus, RefreshStatus.failed);
          expect(tester.takeException(), same(error));
          await _settle(tester);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'an Exception thrown before the first await fails the header and '
        'nothing escapes the pull (AC 5)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            onRefreshAsync: () => throw const _OfflineException(),
          );

          await pull(tester, kPullToRefresh);
          await pumpUntil(
            tester,
            () => harness.refreshAsyncCalls > 0,
            reason: 'onRefreshAsync was not called after the pull',
            harness: harness,
          );
          await tester.pump();

          expect(tester.takeException(), isNull);
          expect(harness.headerStatus, RefreshStatus.failed);
          await _settle(tester);
          expect(harness.headerStatus, RefreshStatus.idle);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'an Error thrown before the first await fails the header and is '
        'reported once (AC 5)',
        (WidgetTester tester) async {
          final StateError error = StateError('thrown synchronously');
          final RefreshHarness harness = await pumpRefresher(
            tester,
            onRefreshAsync: () => throw error,
          );

          final List<FlutterErrorDetails> reports =
              await captureFlutterErrors(() async {
            await startRefresh(tester, harness.controller);
            expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
            await tester.pump();
            expect(harness.headerStatus, RefreshStatus.failed);
          });

          _expectReport(reports, error, 'onRefreshAsync');
          await _settle(tester);
        },
      );
    });

    group('controller calls while the future is pending', () {
      testWidgets(
        'refreshFailed() wins over a later value: failed, then idle, never '
        'completed (AC 8)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, onRefreshAsync: refresh.call);
          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

          harness.controller.refreshFailed();
          refresh.single.complete();
          await _settle(tester);
          harness.expectHeaderLog(_failedCycle);

          await _settle(tester);
          harness.expectHeaderLog(_failedCycle);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'refreshFailed() in a catch block without rethrow shows failed '
        '(rule 6a)',
        (WidgetTester tester) async {
          late final RefreshHarness harness;
          final Completer<void> request = Completer<void>();
          harness = await pumpRefresher(
            tester,
            onRefreshAsync: () async {
              try {
                await request.future;
              } on Exception {
                harness.controller.refreshFailed();
              }
            },
          );
          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

          request.completeError(const _OfflineException());
          await _settle(tester);

          harness.expectHeaderLog(_failedCycle);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'refreshCompleted() before the first await closes the run, so the '
        'later value adds no second completed (AC 23)',
        (WidgetTester tester) async {
          late final RefreshHarness harness;
          final ControlledCallback refreshCompletingFirst = ControlledCallback(
            onCall: () => harness.controller.refreshCompleted(),
          );
          harness = await pumpRefresher(
            tester,
            onRefreshAsync: refreshCompletingFirst.call,
          );
          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

          refreshCompletingFirst.single.complete();
          await _settle(tester);

          harness.expectHeaderLog(_completedCycle);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'refreshFailed() before the first await wins over the later value '
        '(rule 4)',
        (WidgetTester tester) async {
          late final RefreshHarness harness;
          final ControlledCallback refreshFailingFirst = ControlledCallback(
            onCall: () => harness.controller.refreshFailed(),
          );
          harness = await pumpRefresher(
            tester,
            onRefreshAsync: refreshFailingFirst.call,
          );
          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

          refreshFailingFirst.single.complete();
          await _settle(tester);

          harness.expectHeaderLog(_failedCycle);
        },
      );

      testWidgets(
        'refreshFailed(), then an Error: one report and one failed (AC 24)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, onRefreshAsync: refresh.call);
          final StateError error = StateError('late bug');

          final List<FlutterErrorDetails> reports =
              await captureFlutterErrors(() async {
            await startRefresh(tester, harness.controller);
            expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

            harness.controller.refreshFailed();
            refresh.single.completeError(error);
            await _settle(tester);
          });

          _expectReport(reports, error, 'onRefreshAsync');
          expect(
            harness.headerLog.where((RefreshStatus status) {
              return status == RefreshStatus.failed;
            }),
            hasLength(1),
            reason: 'header log: ${harness.headerLog}',
          );
          harness.expectHeaderLog(_failedCycle);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'refreshToIdle() and a new pull: the old value changes nothing, the '
        'new one completes the header (AC 9)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, onRefreshAsync: refresh.call);
          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
          harness.controller.refreshToIdle();
          await pumpFor(tester, const Duration(seconds: 1));

          await pull(tester, kPullToRefresh);
          await pumpUntil(
            tester,
            () => refresh.count == 2,
            reason: 'the second pull did not call onRefreshAsync',
            harness: harness,
          );

          refresh[0].complete();
          await tester.pump();
          expect(harness.headerStatus, RefreshStatus.refreshing,
              reason: 'the value of the closed run must not complete run 2');

          refresh[1].complete();
          await tester.pump();
          expect(harness.headerStatus, RefreshStatus.completed);
          await _settle(tester);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'refreshToIdle() and a new pull: an Error of the old run is reported '
        'and changes nothing (AC 9)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, onRefreshAsync: refresh.call);
          final StateError error = StateError('late bug');

          final List<FlutterErrorDetails> reports =
              await captureFlutterErrors(() async {
            await startRefresh(tester, harness.controller);
            expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
            harness.controller.refreshToIdle();
            await pumpFor(tester, const Duration(seconds: 1));
            await pull(tester, kPullToRefresh);
            await pumpUntil(
              tester,
              () => refresh.count == 2,
              reason: 'the second pull did not call onRefreshAsync',
              harness: harness,
            );

            refresh[0].completeError(error);
            await tester.pump();
            expect(harness.headerStatus, RefreshStatus.refreshing);
          });

          _expectReport(reports, error, 'onRefreshAsync');
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'a value arriving after refreshCompleted() and the spring-back adds '
        'no completed (rule 10)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, onRefreshAsync: refresh.call);
          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
          harness.controller.refreshCompleted();
          await _settle(tester);

          refresh.single.complete();
          await _settle(tester);

          harness.expectHeaderLog(_completedCycle);
        },
      );
    });

    group('started without a pull', () {
      testWidgets(
        'initialRefresh calls it once (AC 13)',
        (WidgetTester tester) async {
          final RefreshController controller =
              RefreshController(initialRefresh: true);
          addTearDown(controller.dispose);
          final RefreshHarness harness = await pumpRefresher(
            tester,
            controller: controller,
            onRefreshAsync: refresh.call,
          );

          await pumpFor(tester, const Duration(seconds: 1));
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
          expect(harness.headerStatus, RefreshStatus.refreshing);

          refresh.single.complete();
          await _settle(tester);
          harness.expectHeaderLog(_completedCycle);
          expect(harness.refreshAsyncCalls, 1);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'requestRefresh(needCallback: false) does not call it and the header '
        'waits for refreshCompleted() (AC 13)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, onRefreshAsync: refresh.call);

          await startRefresh(tester, harness.controller, needCallback: false);
          await tester.pump(const Duration(minutes: 1));
          expect(harness.headerStatus, RefreshStatus.refreshing);
          expect(harness.refreshAsyncCalls, 0);

          harness.controller.refreshCompleted();
          await tester.pump();
          expect(harness.headerStatus, RefreshStatus.completed);
          await _settle(tester);
          harness.expectHeaderLog(<RefreshStatus>[
            RefreshStatus.completed,
            RefreshStatus.idle,
          ]);
        },
      );

      testWidgets(
        'requestRefresh(needMove: false, needCallback: false) notifies, so '
        'it calls it once (rule 2)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, onRefreshAsync: refresh.call);

          unawaited(harness.controller.requestRefresh(
            needMove: false,
            needCallback: false,
          ));
          await tester.pump();

          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
          refresh.single.complete();
          await tester.pump();
          expect(harness.headerStatus, RefreshStatus.completed);
          await _settle(tester);
        },
      );

      testWidgets(
        'requestRefresh() while it is pending returns a completed future and '
        'does not call it again (AC 22)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, onRefreshAsync: refresh.call);
          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

          bool returned = false;
          final Future<void>? again = harness.controller.requestRefresh();
          expect(again, isNotNull);
          unawaited(again!.then((_) => returned = true));
          await tester.pump();
          expect(returned, isTrue);
          await pumpFor(tester, const Duration(seconds: 1));

          expect(harness.refreshAsyncCalls, 1);
          expect(harness.headerStatus, RefreshStatus.refreshing);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'requestRefresh() while completed shows starts a second run (AC 25)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            onRefreshAsync: () async {},
          );
          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
          expect(harness.headerStatus, RefreshStatus.completed);

          unawaited(harness.controller.requestRefresh());
          await pumpFor(tester, const Duration(seconds: 4), step: kSlowFrame);

          expect(harness.refreshAsyncCalls, 2);
          harness.expectHeaderLog(<RefreshStatus>[
            RefreshStatus.refreshing,
            RefreshStatus.completed,
            RefreshStatus.refreshing,
            RefreshStatus.completed,
            RefreshStatus.idle,
          ]);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'requestTwoLevel() while it is pending changes nothing and the value '
        'still completes the header',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            enableTwoLevel: true,
            onRefreshAsync: refresh.call,
          );
          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

          await harness.controller.requestTwoLevel();
          await pumpFor(tester, const Duration(milliseconds: 500));
          expect(harness.headerStatus, RefreshStatus.refreshing);

          refresh.single.complete();
          await tester.pump();
          expect(harness.headerStatus, RefreshStatus.completed);
          expect(harness.twoLevelCalls, isEmpty);
          await _settle(tester);
        },
      );

      testWidgets(
        'PullexRefresh.builder passes it on like the default constructor',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            onRefreshAsync: refresh.call,
            builder: (BuildContext context, RefreshPhysics physics) {
              return CustomScrollView(
                physics: physics,
                slivers: <Widget>[
                  const BaseHeader(),
                  SliverFixedExtentList(
                    itemExtent: 50,
                    delegate: SliverChildBuilderDelegate(
                      (BuildContext context, int index) => Text('item $index'),
                      childCount: 30,
                    ),
                  ),
                ],
              );
            },
          );

          await startRefresh(tester, harness.controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
          refresh.single.completeError(const _OfflineException());
          await tester.pump();

          expect(harness.headerStatus, RefreshStatus.failed);
          await _settle(tester);
        },
      );
    });

    group('in any list geometry', () {
      final Map<String, Future<RefreshHarness> Function(WidgetTester tester)>
          geometries =
          <String, Future<RefreshHarness> Function(WidgetTester tester)>{
        'a short right-to-left list in Arabic': (WidgetTester tester) {
          return pumpRefresher(
            tester,
            onRefreshAsync: refresh.call,
            itemCount: 4,
            textDirection: TextDirection.rtl,
            locale: const Locale('ar'),
            // pullex has no Arabic strings; without its delegate the header
            // falls back to English the way an app's does, and Flutter does
            // not report the unsupported locale.
            pullexLocalizations: false,
          );
        },
        'a horizontal list': (WidgetTester tester) {
          return pumpRefresher(
            tester,
            onRefreshAsync: refresh.call,
            scrollDirection: Axis.horizontal,
          );
        },
        'a reversed list': (WidgetTester tester) {
          return pumpRefresher(
            tester,
            onRefreshAsync: refresh.call,
            reverse: true,
          );
        },
      };

      for (final MapEntry<String,
              Future<RefreshHarness> Function(WidgetTester tester)> geometry
          in geometries.entries) {
        testWidgets(
          'on ${geometry.key} a pull and a value complete the header (AC 17)',
          (WidgetTester tester) async {
            final RefreshHarness harness = await geometry.value(tester);

            final TestGesture gesture = await slowPull(tester, kPullToRefresh);
            expect(harness.headerStatus, RefreshStatus.canRefresh);
            await release(tester, gesture);
            await pumpUntil(
              tester,
              () => harness.refreshAsyncCalls > 0,
              reason: 'onRefreshAsync was not called after the pull',
              harness: harness,
            );
            refresh.single.complete();
            await tester.pump();
            expect(harness.headerStatus, RefreshStatus.completed);
            await _settle(tester);

            harness.expectHeaderLog(<RefreshStatus>[
              RefreshStatus.canRefresh,
              ..._completedCycle,
            ]);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'on ${geometry.key} an Exception fails the header without a report '
          '(AC 17)',
          (WidgetTester tester) async {
            final RefreshHarness harness = await geometry.value(tester);

            await startRefresh(tester, harness.controller);
            expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
            refresh.single.completeError(const _OfflineException());
            await tester.pump();
            expect(harness.headerStatus, RefreshStatus.failed);
            await _settle(tester);

            harness.expectHeaderLog(_failedCycle);
            expect(tester.takeException(), isNull);
          },
          variant: bothPlatforms,
        );
      }
    });
  });

  group('PullexRefresh.onLoadingAsync', () {
    late ControlledCallback load;

    setUp(() {
      load = ControlledCallback();
    });

    Future<RefreshHarness> pumpLoading(
      WidgetTester tester, {
      AsyncCallback? onLoadingAsync,
      int itemCount = 30,
      ConfigurationWrapper? configuration,
    }) {
      return pumpRefresher(
        tester,
        enablePullUp: true,
        onLoadingAsync: onLoadingAsync ?? load.call,
        itemCount: itemCount,
        configuration: configuration,
      );
    }

    testWidgets(
      'a value returns the footer to idle on the next frame (AC 7)',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpLoading(tester);
        await startLoad(tester, harness.controller);
        expect(harness.loadAsyncCalls, 1, reason: harness.describe());
        expect(harness.footerStatus, LoadStatus.loading);

        load.single.complete();
        await tester.idle();
        expect(harness.footerStatus, LoadStatus.loading,
            reason: 'loadComplete() applies the status after a frame');
        await tester.pump();

        expect(harness.footerStatus, LoadStatus.idle);
        harness
            .expectFooterLog(<LoadStatus>[LoadStatus.loading, LoadStatus.idle]);
        expect(harness.loadCalls, 0);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'an Exception fails the footer on the next frame without a report '
      '(AC 7)',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpLoading(tester);

        final List<FlutterErrorDetails> reports =
            await captureFlutterErrors(() async {
          await startLoad(tester, harness.controller);
          expect(harness.loadAsyncCalls, 1, reason: harness.describe());

          load.single.completeError(TimeoutException('timed out'));
          await tester.idle();
          expect(harness.footerStatus, LoadStatus.loading);
          await tester.pump();
          expect(harness.footerStatus, LoadStatus.failed);
          await pumpFor(tester, const Duration(seconds: 1));
        });

        expect(reports, isEmpty);
        expect(harness.footerStatus, LoadStatus.failed);
        harness.expectFooterLog(<LoadStatus>[
          LoadStatus.loading,
          LoadStatus.failed,
        ]);
      },
      variant: bothPlatforms,
    );

    for (final MapEntry<String, Object> bug in _bugs.entries) {
      testWidgets(
        '${bug.key} fails the footer and is reported once (AC 4)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpLoading(tester);

          final List<FlutterErrorDetails> reports =
              await captureFlutterErrors(() async {
            await startLoad(tester, harness.controller);
            expect(harness.loadAsyncCalls, 1, reason: harness.describe());
            load.single.completeError(bug.value);
            await tester.pump();
            await tester.pump();
            expect(harness.footerStatus, LoadStatus.failed);
          });

          _expectReport(reports, bug.value, 'onLoadingAsync');
          await _settle(tester);
        },
      );
    }

    testWidgets(
      'an Exception thrown before the first await fails the footer (AC 5)',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpLoading(
          tester,
          onLoadingAsync: () => throw TimeoutException('thrown synchronously'),
        );

        await startLoad(tester, harness.controller);
        expect(harness.loadAsyncCalls, 1, reason: harness.describe());
        await tester.pump();
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(harness.footerStatus, LoadStatus.failed);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'loadNoData() inside a callback that completes in the same microtask '
      'keeps noMore (AC 6)',
      (WidgetTester tester) async {
        late final RefreshHarness harness;
        harness = await pumpLoading(
          tester,
          onLoadingAsync: () async {
            harness.controller.loadNoData();
          },
        );

        await startLoad(tester, harness.controller);
        expect(harness.loadAsyncCalls, 1, reason: harness.describe());
        await tester.pump();
        await tester.pump();
        expect(harness.footerStatus, LoadStatus.noMore);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.footerStatus, LoadStatus.noMore);
        harness.expectFooterLog(<LoadStatus>[
          LoadStatus.loading,
          LoadStatus.noMore,
        ]);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'loadNoData() and a value in the same frame keep noMore (AC 6)',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpLoading(tester);
        await startLoad(tester, harness.controller);
        expect(harness.loadAsyncCalls, 1, reason: harness.describe());

        harness.controller.loadNoData();
        load.single.complete();
        await tester.pump();
        await tester.pump();
        expect(harness.footerStatus, LoadStatus.noMore);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.footerStatus, LoadStatus.noMore);
        harness.expectFooterLog(<LoadStatus>[
          LoadStatus.loading,
          LoadStatus.noMore,
        ]);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'loadFailed() wins over a later value (AC 8)',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpLoading(tester);
        await startLoad(tester, harness.controller);
        expect(harness.loadAsyncCalls, 1, reason: harness.describe());

        harness.controller.loadFailed();
        load.single.complete();
        await tester.pump();
        await tester.pump();
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.footerStatus, LoadStatus.failed);
        harness.expectFooterLog(<LoadStatus>[
          LoadStatus.loading,
          LoadStatus.failed,
        ]);
      },
    );

    testWidgets(
      'loadNoData() before the first await wins over the later value '
      '(AC 23)',
      (WidgetTester tester) async {
        late final RefreshHarness harness;
        final ControlledCallback loadEndingFirst = ControlledCallback(
          onCall: () => harness.controller.loadNoData(),
        );
        harness = await pumpLoading(
          tester,
          onLoadingAsync: loadEndingFirst.call,
        );
        await startLoad(tester, harness.controller);
        expect(harness.loadAsyncCalls, 1, reason: harness.describe());

        loadEndingFirst.single.complete();
        await tester.pump();
        await tester.pump();
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.footerStatus, LoadStatus.noMore);
        harness.expectFooterLog(<LoadStatus>[
          LoadStatus.loading,
          LoadStatus.noMore,
        ]);
      },
    );

    testWidgets(
      'loadFailed(), then an Error: one report and one failed (AC 24)',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpLoading(tester);
        final StateError error = StateError('late bug');

        final List<FlutterErrorDetails> reports =
            await captureFlutterErrors(() async {
          await startLoad(tester, harness.controller);
          expect(harness.loadAsyncCalls, 1, reason: harness.describe());
          harness.controller.loadFailed();
          load.single.completeError(error);
          await tester.pump();
          await tester.pump();
          await pumpFor(tester, const Duration(seconds: 1));
        });

        _expectReport(reports, error, 'onLoadingAsync');
        harness.expectFooterLog(<LoadStatus>[
          LoadStatus.loading,
          LoadStatus.failed,
        ]);
      },
    );

    testWidgets(
      'requestLoading() while it is pending does not call it again (AC 22)',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpLoading(tester);
        await startLoad(tester, harness.controller);
        expect(harness.loadAsyncCalls, 1, reason: harness.describe());

        final Future<void>? again = harness.controller.requestLoading();
        expect(again, isNotNull);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.loadAsyncCalls, 1);
        expect(harness.footerStatus, LoadStatus.loading);
      },
    );

    testWidgets(
      'requestLoading(needCallback: false) does not call it and the footer '
      'waits for loadComplete() (AC 13)',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpLoading(tester);

        await startLoad(tester, harness.controller, needCallback: false);
        await tester.pump(const Duration(minutes: 1));
        expect(harness.footerStatus, LoadStatus.loading);
        expect(harness.loadAsyncCalls, 0);

        await completeLoad(harness);
        expect(harness.footerStatus, LoadStatus.idle);
      },
    );

    testWidgets(
      'requestLoading() on a short list calls it once and a value returns '
      'the footer to idle (AC 18)',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpLoading(tester, itemCount: 4);

        await startLoad(tester, harness.controller);
        expect(harness.loadAsyncCalls, 1, reason: harness.describe());
        expect(harness.footerStatus, LoadStatus.loading);

        load.single.complete();
        await tester.pump();
        await tester.pump();
        expect(harness.footerStatus, LoadStatus.idle);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'requestLoading() on a short list with a footer that follows the '
      'content calls it once (AC 18)',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpLoading(
          tester,
          itemCount: 4,
          configuration: (Widget child) => RefreshConfiguration(
            shouldFooterFollowWhenNotFull: (_) => true,
            child: child,
          ),
        );

        await startLoad(tester, harness.controller);

        expect(harness.loadAsyncCalls, 1, reason: harness.describe());
        expect(harness.footerStatus, LoadStatus.loading);
      },
    );
  });

  group('onRefreshAsync with onLoadingAsync', () {
    late ControlledCallback refresh;
    late ControlledCallback load;

    setUp(() {
      refresh = ControlledCallback();
      load = ControlledCallback();
    });

    Future<RefreshHarness> pumpBoth(WidgetTester tester) {
      return pumpRefresher(
        tester,
        enablePullUp: true,
        itemCount: 4,
        onRefreshAsync: refresh.call,
        onLoadingAsync: load.call,
      );
    }

    testWidgets(
      'a load settles only the footer and a refresh only the header (AC 12)',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpBoth(tester);
        await startRefresh(tester, harness.controller);
        await startLoad(tester, harness.controller);
        expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
        expect(harness.loadAsyncCalls, 1, reason: harness.describe());

        load.single.complete();
        await tester.pump();
        await tester.pump();
        expect(harness.footerStatus, LoadStatus.idle);
        expect(harness.headerStatus, RefreshStatus.refreshing);

        refresh.single.completeError(const _OfflineException());
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.failed);
        expect(harness.footerStatus, LoadStatus.idle);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a refresh that settles first leaves the pending load loading (AC 12)',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpBoth(tester);
        await startLoad(tester, harness.controller);
        await startRefresh(tester, harness.controller);
        expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
        expect(harness.loadAsyncCalls, 1, reason: harness.describe());

        refresh.single.complete();
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.completed);
        expect(harness.footerStatus, LoadStatus.loading);

        load.single.completeError(const _OfflineException());
        await tester.pump();
        await tester.pump();
        expect(harness.footerStatus, LoadStatus.failed);
        await _settle(tester);
      },
    );

    testWidgets(
      'a successful refresh does not reset noMore (rule 13)',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpBoth(tester);
        await startLoad(tester, harness.controller);
        expect(harness.loadAsyncCalls, 1, reason: harness.describe());
        harness.controller.loadNoData();
        load.single.complete();
        await tester.pump();
        await tester.pump();
        expect(harness.footerStatus, LoadStatus.noMore);

        await startRefresh(tester, harness.controller);
        expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
        refresh.single.complete();
        await _settle(tester);

        expect(harness.headerStatus, RefreshStatus.idle);
        expect(harness.footerStatus, LoadStatus.noMore);
      },
    );
  });

  group('PullexRefresh constructors', () {
    late RefreshController controller;

    setUp(() {
      controller = RefreshController();
    });

    tearDown(() {
      controller.dispose();
    });

    Matcher assertionWith(String message) {
      return throwsA(isA<AssertionError>().having(
        (AssertionError error) => error.message,
        'message',
        message,
      ));
    }

    const String bothRefreshCallbacks =
        'PullexRefresh: pass either onRefresh or onRefreshAsync, not both.';
    const String bothLoadCallbacks =
        'PullexRefresh: pass either onLoading or onLoadingAsync, not both.';

    Widget builder(BuildContext context, RefreshPhysics physics) {
      return CustomScrollView(physics: physics);
    }

    test(
        'PullexRefresh asserts when onRefresh and onRefreshAsync are both '
        'passed (AC 14)', () {
      expect(
        () => PullexRefresh(
          controller: controller,
          onRefresh: () {},
          onRefreshAsync: () async {},
        ),
        assertionWith(bothRefreshCallbacks),
      );
    });

    test(
        'PullexRefresh asserts when onLoading and onLoadingAsync are both '
        'passed (AC 14)', () {
      expect(
        () => PullexRefresh(
          controller: controller,
          onLoading: () {},
          onLoadingAsync: () async {},
        ),
        assertionWith(bothLoadCallbacks),
      );
    });

    test(
        'PullexRefresh.builder asserts when onRefresh and onRefreshAsync are '
        'both passed (AC 14)', () {
      expect(
        () => PullexRefresh.builder(
          controller: controller,
          builder: builder,
          onRefresh: () {},
          onRefreshAsync: () async {},
        ),
        assertionWith(bothRefreshCallbacks),
      );
    });

    test(
        'PullexRefresh.builder asserts when onLoading and onLoadingAsync are '
        'both passed (AC 14)', () {
      expect(
        () => PullexRefresh.builder(
          controller: controller,
          builder: builder,
          onLoading: () {},
          onLoadingAsync: () async {},
        ),
        assertionWith(bothLoadCallbacks),
      );
    });

    test(
        'an async callback of one side goes with the plain callback of the '
        'other', () {
      expect(
        () => PullexRefresh(
          controller: controller,
          onRefreshAsync: () async {},
          onLoading: () {},
        ),
        returnsNormally,
      );
      expect(
        () => PullexRefresh.builder(
          controller: controller,
          builder: builder,
          onRefresh: () {},
          onLoadingAsync: () async {},
        ),
        returnsNormally,
      );
    });
  });
}
