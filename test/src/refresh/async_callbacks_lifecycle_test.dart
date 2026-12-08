import 'dart:async';

import 'package:flutter/foundation.dart' show AsyncCallback;
import 'package:flutter/material.dart' show MaterialApp, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex/src/internal/pullex_motion.dart';

import '../../helpers/helpers.dart';

// An open run of onRefreshAsync / onLoadingAsync belongs to the PullexRefresh
// state that started it. These tests cover what ends it besides its future
// (unmounting, a new key, a removed indicator, leaving the status another
// way) and what moves it along (a new closure, a new controller).

final PlatformFrameVariant _platformFrames = PlatformFrameVariant();

class _OfflineException implements Exception {
  const _OfflineException();
}

enum _Side {
  refresh,
  load;

  Object? statusOf(RefreshController controller) {
    return switch (this) {
      _Side.refresh => controller.headerStatus,
      _Side.load => controller.footerStatus,
    };
  }

  Object get idle {
    return switch (this) {
      _Side.refresh => RefreshStatus.idle,
      _Side.load => LoadStatus.idle,
    };
  }

  Object get busy {
    return switch (this) {
      _Side.refresh => RefreshStatus.refreshing,
      _Side.load => LoadStatus.loading,
    };
  }

  String get busyText {
    return switch (this) {
      _Side.refresh => 'Refreshing…',
      _Side.load => 'Loading…',
    };
  }

  String get asyncCallback {
    return switch (this) {
      _Side.refresh => 'onRefreshAsync',
      _Side.load => 'onLoadingAsync',
    };
  }

  int asyncCallsOf(RefreshHarness harness) {
    return switch (this) {
      _Side.refresh => harness.refreshAsyncCalls,
      _Side.load => harness.loadAsyncCalls,
    };
  }

  List<Object> heardBy(OutsideListener listener) {
    return switch (this) {
      _Side.refresh => listener.headerLog,
      _Side.load => listener.footerLog,
    };
  }

  Future<void> start(
    WidgetTester tester,
    RefreshController controller, {
    Duration step = kFrame,
    bool needCallback = true,
  }) {
    return switch (this) {
      _Side.refresh => startRefresh(
          tester,
          controller,
          step: step,
          needCallback: needCallback,
        ),
      _Side.load => startLoad(
          tester,
          controller,
          step: step,
          needCallback: needCallback,
        ),
    };
  }
}

enum _Outcome {
  value('a value'),
  exception('an Exception');

  const _Outcome(this.label);

  final String label;

  void settle(Completer<void> completer) {
    switch (this) {
      case _Outcome.value:
        completer.complete();
      case _Outcome.exception:
        completer.completeError(const _OfflineException());
    }
  }
}

class _Runs {
  final ControlledCallback refresh = ControlledCallback();
  final ControlledCallback load = ControlledCallback();

  ControlledCallback of(_Side side) {
    return switch (side) {
      _Side.refresh => refresh,
      _Side.load => load,
    };
  }

  Future<RefreshHarness> pump(
    WidgetTester tester, {
    RefreshController? controller,
    ConfigurationWrapper? configuration,
    Widget? header,
    Widget? footer,
    Widget? child,
    Key? refresherKey,
  }) {
    return pumpRefresher(
      tester,
      controller: controller,
      enablePullUp: true,
      onRefreshAsync: refresh.call,
      onLoadingAsync: load.call,
      configuration: configuration,
      header: header,
      footer: footer,
      child: child,
      refresherKey: refresherKey,
    );
  }
}

class _CountingNotifier<T> extends RefreshNotifier<T> {
  _CountingNotifier(super.value);

  final List<VoidCallback> listeners = <VoidCallback>[];

  @override
  void addListener(VoidCallback listener) {
    listeners.add(listener);
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    listeners.remove(listener);
    super.removeListener(listener);
  }
}

Widget _list({Key? key}) {
  return ListView.builder(
    key: key,
    itemCount: 30,
    itemExtent: 50,
    itemBuilder: (BuildContext context, int index) => Text('item $index'),
  );
}

void _expectNoBusyText(_Side side) {
  expect(find.text(side.busyText, skipOffstage: false), findsNothing);
}

void main() {
  group('An open run whose PullexRefresh is unmounted', () {
    for (final _Side side in _Side.values) {
      for (final _Outcome outcome in _Outcome.values) {
        testWidgets(
          'mid-${side.name} returns the side to idle with one notification '
          'in the unmount frame, then ignores ${outcome.label}',
          (WidgetTester tester) async {
            final SemanticsHandle semantics = tester.ensureSemantics();
            try {
              final Duration frame = _platformFrames.frame;
              final RefreshController controller = RefreshController();
              addTearDown(controller.dispose);
              final OutsideListener outside = listenOutside(controller);
              final _Runs runs = _Runs();
              final RefreshHarness harness = await runs.pump(
                tester,
                controller: controller,
                configuration: outside.wrap,
              );
              await side.start(tester, controller, step: frame);
              expect(side.asyncCallsOf(harness), 1, reason: harness.describe());
              announcements(tester);
              final int heardBefore = side.heardBy(outside).length;

              await harness.unmount();

              expect(tester.takeException(), isNull);
              expect(
                  side.heardBy(outside).skip(heardBefore), <Object>[side.idle]);
              expect(side.statusOf(controller), side.idle);
              expect(announcements(tester), isEmpty);

              outcome.settle(runs.of(side).single);
              await pumpFor(tester, const Duration(seconds: 1), step: frame);

              expect(tester.takeException(), isNull);
              expect(
                  side.heardBy(outside).skip(heardBefore), <Object>[side.idle]);
              expect(side.statusOf(controller), side.idle);

              await harness.rebuild();
              await pumpFor(tester, const Duration(milliseconds: 500),
                  step: frame);
              expect(controller.headerStatus, RefreshStatus.idle);
              expect(controller.footerStatus, LoadStatus.idle);
              _expectNoBusyText(side);
              expect(side.asyncCallsOf(harness), 1);
            } finally {
              semantics.dispose();
            }
          },
          variant: _platformFrames,
        );
      }

      testWidgets(
        'mid-${side.name} still reports an Error that arrives after the '
        'unmount, once',
        (WidgetTester tester) async {
          final Duration frame = _platformFrames.frame;
          final _Runs runs = _Runs();
          final RefreshHarness harness = await runs.pump(tester);
          final StateError error = StateError('bug after unmount');

          final List<FlutterErrorDetails> reports =
              await captureFlutterErrors(() async {
            await side.start(tester, harness.controller, step: frame);
            expect(side.asyncCallsOf(harness), 1, reason: harness.describe());
            await harness.unmount();
            runs.of(side).single.completeError(error);
            await pumpFor(tester, const Duration(seconds: 1), step: frame);
          });

          expect(reports, hasLength(1), reason: 'reports: $reports');
          expect(reports.single.exception, same(error));
          expect(reports.single.library, 'pullex');
          expect(
            '${reports.single.context}',
            contains('while running PullexRefresh.${side.asyncCallback}'),
          );
          expect(side.statusOf(harness.controller), side.idle);
        },
        variant: _platformFrames,
      );

      testWidgets(
        'mid-${side.name} leaves a controller alone that an ancestor disposes '
        'in the same frame',
        (WidgetTester tester) async {
          final Duration frame = _platformFrames.frame;
          final RefreshController controller = RefreshController();
          final _Runs runs = _Runs();
          final RefreshHarness harness = await runs.pump(
            tester,
            controller: controller,
            configuration: (Widget child) => ControllerOwner(
              controller: controller,
              child: child,
            ),
          );
          await side.start(tester, controller, step: frame);
          expect(side.asyncCallsOf(harness), 1, reason: harness.describe());

          await tester.pumpWidget(const SizedBox());
          expect(tester.takeException(), isNull);
          await tester.pump(frame);
          expect(tester.takeException(), isNull);
          expect(controller.headerMode, isNull,
              reason: 'the owner disposed the controller');

          runs.of(side).single.complete();
          await pumpFor(tester, const Duration(seconds: 1), step: frame);
          expect(tester.takeException(), isNull);
        },
        variant: _platformFrames,
      );
    }

    for (final _Outcome outcome in _Outcome.values) {
      testWidgets(
        'whose controller is disposed afterwards ignores ${outcome.label}',
        (WidgetTester tester) async {
          final RefreshController controller = RefreshController();
          final _Runs runs = _Runs();
          final RefreshHarness harness =
              await runs.pump(tester, controller: controller);
          await startRefresh(tester, controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

          await tester.pumpWidget(const SizedBox());
          controller.dispose();
          outcome.settle(runs.refresh.single);
          await pumpFor(tester, const Duration(milliseconds: 200));

          expect(tester.takeException(), isNull);
          expect(controller.headerStatus, isNull);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'whose controller is disposed afterwards still reports an Error once',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        final _Runs runs = _Runs();
        final RefreshHarness harness =
            await runs.pump(tester, controller: controller);
        final StateError error = StateError('bug after dispose');

        final List<FlutterErrorDetails> reports =
            await captureFlutterErrors(() async {
          await startRefresh(tester, controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
          await tester.pumpWidget(const SizedBox());
          controller.dispose();
          runs.refresh.single.completeError(error);
          await pumpFor(tester, const Duration(milliseconds: 200));
        });

        expect(reports, hasLength(1), reason: 'reports: $reports');
        expect(reports.single.exception, same(error));
        expect(reports.single.library, 'pullex');
      },
    );
  });

  group(
      'An open run whose controller is disposed while the PullexRefresh '
      'stays mounted', () {
    for (final _Side side in _Side.values) {
      for (final _Outcome outcome in _Outcome.values) {
        testWidgets(
          'mid-${side.name} ignores ${outcome.label} and calls nothing again',
          (WidgetTester tester) async {
            final RefreshController controller = RefreshController();
            final _Runs runs = _Runs();
            final RefreshHarness harness =
                await runs.pump(tester, controller: controller);
            await side.start(tester, controller);
            expect(side.asyncCallsOf(harness), 1, reason: harness.describe());

            controller.dispose();
            await tester.pump();
            outcome.settle(runs.of(side).single);
            await pumpFor(tester, const Duration(seconds: 1));

            expect(tester.takeException(), isNull);
            expect(side.statusOf(controller), isNull);
            expect(side.asyncCallsOf(harness), 1);

            await harness.unmount();
            expect(tester.takeException(), isNull);
          },
          variant: bothPlatforms,
        );
      }
    }

    testWidgets(
      'mid-refresh still reports an Error once',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        final _Runs runs = _Runs();
        final RefreshHarness harness =
            await runs.pump(tester, controller: controller);
        final StateError error = StateError('bug after dispose');

        final List<FlutterErrorDetails> reports =
            await captureFlutterErrors(() async {
          await startRefresh(tester, controller);
          expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
          controller.dispose();
          await tester.pump();
          runs.refresh.single.completeError(error);
          await pumpFor(tester, const Duration(milliseconds: 200));
          await harness.unmount();
        });

        expect(reports, hasLength(1), reason: 'reports: $reports');
        expect(reports.single.exception, same(error));
        expect(harness.refreshAsyncCalls, 1);
      },
    );
  });

  group('An open run whose PullexRefresh is re-keyed with the same controller',
      () {
    for (final _Side side in _Side.values) {
      testWidgets(
        'mid-${side.name}, the old future does not settle the next run of '
        'the new refresher',
        (WidgetTester tester) async {
          final _Runs runs = _Runs();
          final RefreshHarness harness = await runs.pump(
            tester,
            refresherKey: const ValueKey<int>(1),
          );
          await side.start(tester, harness.controller);
          expect(side.asyncCallsOf(harness), 1, reason: harness.describe());

          await harness.rebuild(refresherKey: const ValueKey<int>(2));
          await pumpFor(tester, const Duration(milliseconds: 600));
          expect(side.statusOf(harness.controller), side.idle);
          await side.start(tester, harness.controller);
          expect(side.asyncCallsOf(harness), 2, reason: harness.describe());

          runs.of(side)[0].complete();
          await tester.pump();
          await tester.pump();
          expect(side.statusOf(harness.controller), side.busy);

          runs.of(side)[1].complete();
          await tester.pump();
          await tester.pump();
          expect(side.statusOf(harness.controller), isNot(side.busy));
          await pumpFor(tester, kResultSettle);
          expect(side.statusOf(harness.controller), side.idle);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'mid-${side.name} leaves the side idle and the old future changes '
        'nothing',
        (WidgetTester tester) async {
          final SemanticsHandle semantics = tester.ensureSemantics();
          try {
            final Duration frame = _platformFrames.frame;
            final _Runs runs = _Runs();
            final RefreshHarness harness = await runs.pump(
              tester,
              refresherKey: const ValueKey<int>(1),
            );
            await side.start(tester, harness.controller, step: frame);
            expect(side.asyncCallsOf(harness), 1, reason: harness.describe());
            announcements(tester);

            await harness.rebuild(refresherKey: const ValueKey<int>(2));

            expect(tester.takeException(), isNull);
            expect(side.statusOf(harness.controller), side.idle);
            // A new indicator redraws on the next frame, fades the previous
            // status out and drops it on the frame after.
            await pumpFor(tester, frame * 2 + PullexMotion.statusFadeOut,
                step: frame);
            _expectNoBusyText(side);
            expect(harness.refreshAsyncCalls + harness.loadAsyncCalls, 1);
            expect(announcements(tester), isEmpty);

            runs.of(side).single.complete();
            await pumpFor(tester, const Duration(milliseconds: 500),
                step: frame);
            expect(harness.headerStatus, RefreshStatus.idle);
            expect(harness.footerStatus, LoadStatus.idle);
            _expectNoBusyText(side);
          } finally {
            semantics.dispose();
          }
        },
        variant: _platformFrames,
      );

      testWidgets(
        'mid-${side.name} notifies a setState listener outside the refresher '
        'once, after the frame',
        (WidgetTester tester) async {
          final Duration frame = _platformFrames.frame;
          final RefreshController controller = RefreshController();
          addTearDown(controller.dispose);
          final OutsideListener outside = listenOutside(controller);
          final _Runs runs = _Runs();
          final RefreshHarness harness = await runs.pump(
            tester,
            controller: controller,
            configuration: outside.wrap,
            refresherKey: const ValueKey<int>(1),
          );
          await side.start(tester, controller, step: frame);
          expect(side.asyncCallsOf(harness), 1, reason: harness.describe());
          final int heardBefore = side.heardBy(outside).length;

          await harness.rebuild(refresherKey: const ValueKey<int>(2));

          expect(tester.takeException(), isNull);
          expect(side.heardBy(outside).skip(heardBefore), <Object>[side.idle]);
          await pumpFor(tester, const Duration(milliseconds: 500), step: frame);
          expect(side.heardBy(outside).skip(heardBefore), <Object>[side.idle]);
          expect(tester.takeException(), isNull);
        },
        variant: _platformFrames,
      );
    }
  });

  group('An open run whose indicator leaves the tree', () {
    late _Runs runs;
    late RefreshController controller;
    late OutsideListener outside;

    setUp(() {
      runs = _Runs();
      controller = RefreshController();
      outside = listenOutside(controller);
    });

    tearDown(() {
      controller.dispose();
    });

    Future<void> expectIdleOnceThenIgnored(
      WidgetTester tester,
      _Side side,
      int heardBefore,
      Future<void> Function() removeIndicator,
    ) async {
      await removeIndicator();

      expect(tester.takeException(), isNull);
      expect(side.statusOf(controller), side.idle);
      expect(side.heardBy(outside).skip(heardBefore), <Object>[side.idle]);
      await tester.pump(_platformFrames.frame);
      expect(announcements(tester), isEmpty);

      runs.of(side).single.complete();
      await pumpFor(tester, const Duration(seconds: 1),
          step: _platformFrames.frame);
      expect(tester.takeException(), isNull);
      expect(side.statusOf(controller), side.idle);
      expect(side.heardBy(outside).skip(heardBefore), <Object>[side.idle]);
    }

    final Map<String, (_Side, Future<void> Function(RefreshHarness harness))>
        removals =
        <String, (_Side, Future<void> Function(RefreshHarness harness))>{
      'enablePullDown turned off mid-refresh': (
        _Side.refresh,
        (RefreshHarness harness) => harness.rebuild(enablePullDown: false),
      ),
      'enablePullUp turned off mid-load': (
        _Side.load,
        (RefreshHarness harness) => harness.rebuild(enablePullUp: false),
      ),
      'a header of another type mid-refresh': (
        _Side.refresh,
        (RefreshHarness harness) => harness.rebuild(
              header: CustomHeader(
                builder: (BuildContext context, RefreshStatus? mode) =>
                    const SizedBox(height: 60),
              ),
            ),
      ),
      'a footer of another type mid-load': (
        _Side.load,
        (RefreshHarness harness) => harness.rebuild(
              footer: CustomFooter(
                builder: (BuildContext context, LoadStatus? mode) =>
                    const SizedBox(height: 60),
              ),
            ),
      ),
      'a child of another structure mid-load': (
        _Side.load,
        (RefreshHarness harness) =>
            harness.rebuild(child: _list(key: const ValueKey<String>('b'))),
      ),
    };

    for (final MapEntry<String,
            (_Side, Future<void> Function(RefreshHarness harness))> removal
        in removals.entries) {
      final (_Side side, Future<void> Function(RefreshHarness) remove) =
          removal.value;
      testWidgets(
        '${removal.key} returns the side to idle with one notification and '
        'ignores the value',
        (WidgetTester tester) async {
          final SemanticsHandle semantics = tester.ensureSemantics();
          try {
            final RefreshHarness harness = await runs.pump(
              tester,
              controller: controller,
              configuration: outside.wrap,
              header: const BaseHeader(),
              footer: const BaseFooter(),
              child: _list(key: const ValueKey<String>('a')),
            );
            await side.start(tester, controller, step: _platformFrames.frame);
            expect(side.asyncCallsOf(harness), 1, reason: harness.describe());
            announcements(tester);

            await expectIdleOnceThenIgnored(
              tester,
              side,
              side.heardBy(outside).length,
              () => remove(harness),
            );
            expect(side.asyncCallsOf(harness), 1);
          } finally {
            semantics.dispose();
          }
        },
        variant: _platformFrames,
      );
    }

    testWidgets(
      'a footer of another type mid-load, with a new load started in the same '
      'frame, keeps the footer loading for the new load',
      (WidgetTester tester) async {
        final RefreshHarness harness = await runs.pump(
          tester,
          controller: controller,
          footer: const BaseFooter(),
        );
        await startLoad(tester, controller);
        expect(harness.loadAsyncCalls, 1, reason: harness.describe());

        // Registered before the frame that replaces the footer, so it runs
        // ahead of anything that frame schedules.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          controller.footerMode!
            ..value = LoadStatus.idle
            ..value = LoadStatus.loading;
        });
        await harness.rebuild(
          footer: CustomFooter(
            builder: (BuildContext context, LoadStatus? mode) =>
                const SizedBox(height: 60),
          ),
        );
        expect(harness.loadAsyncCalls, 2, reason: harness.describe());
        expect(harness.footerStatus, LoadStatus.loading);

        runs.load[0].complete();
        await tester.pump();
        await tester.pump();
        expect(harness.footerStatus, LoadStatus.loading);

        runs.load[1].complete();
        await tester.pump();
        await tester.pump();
        expect(harness.footerStatus, LoadStatus.idle);
        await pumpFor(tester, kResultSettle);
      },
      variant: bothPlatforms,
    );
  });

  group('An open run whose side leaves the busy status another way', () {
    for (final _Side side in _Side.values) {
      testWidgets(
        'after a direct write to the ${side.name} notifier, the value does '
        'not settle a later silent ${side.name}',
        (WidgetTester tester) async {
          final _Runs runs = _Runs();
          final RefreshHarness harness = await runs.pump(
            tester,
            header: const BaseHeader(),
          );
          await side.start(tester, harness.controller);
          expect(side.asyncCallsOf(harness), 1, reason: harness.describe());

          switch (side) {
            case _Side.refresh:
              harness.controller.headerMode!.value = RefreshStatus.idle;
            case _Side.load:
              harness.controller.footerMode!.value = LoadStatus.idle;
          }
          await pumpFor(tester, const Duration(milliseconds: 600));
          expect(side.statusOf(harness.controller), side.idle);
          await side.start(tester, harness.controller, needCallback: false);
          expect(side.statusOf(harness.controller), side.busy);

          runs.of(side).single.complete();
          await tester.pump();
          await tester.pump();

          expect(side.statusOf(harness.controller), side.busy);
          expect(side.asyncCallsOf(harness), 1);
        },
        variant: bothPlatforms,
      );
    }

    for (final _Side side in _Side.values) {
      testWidgets(
        'after a write to the ${side.name} notifier without a notification, '
        'the value does not settle a later silent ${side.name}',
        (WidgetTester tester) async {
          final _Runs runs = _Runs();
          final RefreshHarness harness = await runs.pump(
            tester,
            header: const BaseHeader(),
          );
          await side.start(tester, harness.controller);
          expect(side.asyncCallsOf(harness), 1, reason: harness.describe());

          switch (side) {
            case _Side.refresh:
              harness.controller.headerMode!
                  .setValueWithNoNotify(RefreshStatus.idle);
            case _Side.load:
              harness.controller.footerMode!
                  .setValueWithNoNotify(LoadStatus.idle);
          }
          await side.start(tester, harness.controller, needCallback: false);
          expect(side.statusOf(harness.controller), side.busy);

          runs.of(side).single.complete();
          await tester.pump();
          await tester.pump();

          expect(side.statusOf(harness.controller), side.busy);
          expect(side.asyncCallsOf(harness), 1);
          expect(tester.takeException(), isNull);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'after the header status leaves refreshing and comes back without a '
      'notification, the value does not settle it',
      (WidgetTester tester) async {
        final _Runs runs = _Runs();
        final RefreshHarness harness = await runs.pump(tester);
        await startRefresh(tester, harness.controller);
        expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

        harness.controller.headerMode!
          ..setValueWithNoNotify(RefreshStatus.idle)
          ..setValueWithNoNotify(RefreshStatus.refreshing);
        runs.refresh.single.complete();
        await tester.pump();

        expect(harness.headerStatus, RefreshStatus.refreshing);
        harness.controller.refreshCompleted();
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.completed);
        await pumpFor(tester, kResultSettle);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'after a header remount, the value does not settle a later silent '
      'refresh',
      (WidgetTester tester) async {
        final _Runs runs = _Runs();
        final RefreshHarness harness = await runs.pump(
          tester,
          header: const BaseHeader(),
        );
        await startRefresh(tester, harness.controller);
        expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

        await harness.rebuild(header: const MaterialHeader());
        await pumpFor(tester, const Duration(milliseconds: 600));
        expect(harness.headerStatus, RefreshStatus.idle);
        await startRefresh(tester, harness.controller, needCallback: false);
        expect(harness.headerStatus, RefreshStatus.refreshing);

        runs.refresh.single.complete();
        await tester.pump();

        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(harness.refreshAsyncCalls, 1);
      },
      variant: bothPlatforms,
    );
  });

  group('An open run whose PullexRefresh gets another controller', () {
    late RefreshController first;
    late RefreshController second;

    setUp(() {
      first = RefreshController();
      second = RefreshController();
    });

    tearDown(() {
      first.dispose();
      second.dispose();
    });

    testWidgets(
      'mid-refresh moves to the new controller with no second call, and the '
      'header shows the result',
      (WidgetTester tester) async {
        final _Runs runs = _Runs();
        final RefreshHarness harness = await runs.pump(
          tester,
          controller: first,
          header: const BaseHeader(),
        );
        await startRefresh(tester, first);
        expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
        final List<RefreshStatus?> heardOnFirst = <RefreshStatus?>[];
        first.headerMode!
            .addListener(() => heardOnFirst.add(first.headerStatus));
        harness.clearLogs();

        await harness.rebuild(controller: second);
        await tester.pump();
        expect(second.headerStatus, RefreshStatus.refreshing);
        expect(harness.refreshAsyncCalls, 1);

        runs.refresh.single.complete();
        await tester.pump();
        expect(second.headerStatus, RefreshStatus.completed);
        expect(find.text('Refresh completed'), findsOneWidget);
        await pumpFor(tester, kResultSettle, step: kSlowFrame);

        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.refreshing,
          RefreshStatus.completed,
          RefreshStatus.idle,
        ]);
        expect(heardOnFirst, isEmpty);
        expect(first.headerStatus, RefreshStatus.refreshing);
        expect(harness.refreshAsyncCalls, 1);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'mid-load moves to the new controller with no second call',
      (WidgetTester tester) async {
        final _Runs runs = _Runs();
        final RefreshHarness harness =
            await runs.pump(tester, controller: first);
        await startLoad(tester, first);
        expect(harness.loadAsyncCalls, 1, reason: harness.describe());
        harness.clearLogs();

        await harness.rebuild(controller: second);
        await tester.pump();
        expect(second.footerStatus, LoadStatus.loading);

        runs.load.single.complete();
        await tester.pump();
        await tester.pump();

        expect(second.footerStatus, LoadStatus.idle);
        harness
            .expectFooterLog(<LoadStatus>[LoadStatus.loading, LoadStatus.idle]);
        expect(first.footerStatus, LoadStatus.loading);
        expect(harness.loadAsyncCalls, 1);
        await pumpFor(tester, kResultSettle, step: kSlowFrame);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a call on the controller captured before the swap does not close the '
      'run, so the value completes the new one',
      (WidgetTester tester) async {
        late final RefreshHarness harness;
        final Completer<void> request = Completer<void>();
        harness = await pumpRefresher(
          tester,
          controller: first,
          onRefreshAsync: () async {
            final RefreshController captured = harness.controller;
            await request.future;
            captured.refreshFailed();
          },
        );
        await startRefresh(tester, first);
        expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

        await harness.rebuild(controller: second);
        await tester.pump();
        request.complete();
        await tester.pump();

        expect(second.headerStatus, RefreshStatus.completed);
        expect(first.headerStatus, RefreshStatus.failed);
        await pumpFor(tester, kResultSettle, step: kSlowFrame);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a completion method on the new controller closes the run, so the later '
      'value changes nothing',
      (WidgetTester tester) async {
        final _Runs runs = _Runs();
        final RefreshHarness harness =
            await runs.pump(tester, controller: first);
        await startRefresh(tester, first);
        expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
        await harness.rebuild(controller: second);
        await tester.pump();
        harness.clearLogs();

        second.refreshFailed();
        runs.refresh.single.complete();
        await pumpFor(tester, kResultSettle, step: kSlowFrame);

        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.failed,
          RefreshStatus.idle,
        ]);
      },
    );

    testWidgets(
      'after the swap a direct write on the new controller closes the run',
      (WidgetTester tester) async {
        final _Runs runs = _Runs();
        final RefreshHarness harness = await runs.pump(
          tester,
          controller: first,
          header: const BaseHeader(),
        );
        await startRefresh(tester, first);
        expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
        await harness.rebuild(controller: second);
        await tester.pump();

        second.headerMode!.value = RefreshStatus.idle;
        await pumpFor(tester, const Duration(milliseconds: 600));
        await startRefresh(tester, second, needCallback: false);
        expect(second.headerStatus, RefreshStatus.refreshing);
        runs.refresh.single.complete();
        await tester.pump();

        expect(second.headerStatus, RefreshStatus.refreshing);
      },
      variant: bothPlatforms,
    );
  });

  group('Async callbacks passed in a rebuild', () {
    for (final _Indicator indicator in _Indicator.values) {
      group('with ${indicator.label} indicators', () {
        testWidgets(
          'a pull calls the onRefreshAsync of the latest build',
          (WidgetTester tester) async {
            final _Rebuilt rebuilt = await _pumpTwice(tester, indicator);

            final TestGesture gesture = await slowPull(tester, kPullToRefresh);
            await release(tester, gesture);
            await rebuilt.waitFor(() => rebuilt.refreshCalls.isNotEmpty,
                'onRefreshAsync was not called after the pull');

            expect(rebuilt.refreshCalls, <String>['second']);
            rebuilt.refreshes.single.complete();
            await tester.pump();
            expect(rebuilt.controller.headerStatus, RefreshStatus.completed);
            await pumpFor(tester, kResultSettle, step: kSlowFrame);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'requestRefresh calls the onRefreshAsync of the latest build',
          (WidgetTester tester) async {
            final _Rebuilt rebuilt = await _pumpTwice(tester, indicator);

            await startRefresh(tester, rebuilt.controller);

            expect(rebuilt.refreshCalls, <String>['second']);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'a drag to the end calls the onLoadingAsync of the latest build',
          (WidgetTester tester) async {
            final _Rebuilt rebuilt = await _pumpTwice(tester, indicator);

            await pullUp(tester, 1500, steps: 30);
            await rebuilt.waitFor(() => rebuilt.loadCalls.isNotEmpty,
                'onLoadingAsync was not called after the drag');

            expect(rebuilt.loadCalls, <String>['second']);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'requestLoading calls the onLoadingAsync of the latest build',
          (WidgetTester tester) async {
            final _Rebuilt rebuilt = await _pumpTwice(tester, indicator);

            await startLoad(tester, rebuilt.controller);

            expect(rebuilt.loadCalls, <String>['second']);
          },
          variant: bothPlatforms,
        );
      });
    }

    testWidgets(
      'a new closure mid-run leaves the run open: its value completes the '
      'header and the next refresh calls the new closure',
      (WidgetTester tester) async {
        final _Rebuilt rebuilt = _Rebuilt(tester);
        await rebuilt.pumpBuild('first');
        await startRefresh(tester, rebuilt.controller);
        expect(rebuilt.refreshCalls, <String>['first']);

        await rebuilt.pumpBuild('second');
        rebuilt.refreshes.single.complete();
        await tester.pump();
        expect(rebuilt.controller.headerStatus, RefreshStatus.completed);
        await pumpFor(tester, kResultSettle, step: kSlowFrame);
        expect(rebuilt.controller.headerStatus, RefreshStatus.idle);

        await startRefresh(tester, rebuilt.controller);
        expect(rebuilt.refreshCalls, <String>['first', 'second']);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'switching to onRefresh mid-run still applies the pending value and the '
      'next refresh calls onRefresh',
      (WidgetTester tester) async {
        final _Rebuilt rebuilt = _Rebuilt(tester);
        await rebuilt.pumpBuild('first');
        await startRefresh(tester, rebuilt.controller);
        expect(rebuilt.refreshCalls, <String>['first']);

        await rebuilt.pumpBuild('second', isAsync: false);
        rebuilt.refreshes.single.complete();
        await tester.pump();
        expect(rebuilt.controller.headerStatus, RefreshStatus.completed);
        await pumpFor(tester, kResultSettle, step: kSlowFrame);

        await startRefresh(tester, rebuilt.controller);
        expect(rebuilt.refreshCalls, <String>['first', 'second (plain)']);
        expect(rebuilt.controller.headerStatus, RefreshStatus.refreshing);
      },
    );

    testWidgets(
      'switching to onRefreshAsync calls it on the next refresh',
      (WidgetTester tester) async {
        final _Rebuilt rebuilt = _Rebuilt(tester);
        await rebuilt.pumpBuild('first', isAsync: false);
        await rebuilt.pumpBuild('second');

        await startRefresh(tester, rebuilt.controller);
        expect(rebuilt.refreshCalls, <String>['second']);
        rebuilt.refreshes.single.complete();
        await tester.pump();

        expect(rebuilt.controller.headerStatus, RefreshStatus.completed);
        await pumpFor(tester, kResultSettle, step: kSlowFrame);
      },
    );
  });
  group('A PullexRefresh that ran an async callback', () {
    for (final _Side side in _Side.values) {
      testWidgets(
        'leaves no listener behind on a controller that outlives it '
        '(${side.name})',
        (WidgetTester tester) async {
          final RefreshController controller = RefreshController();
          addTearDown(controller.dispose);
          final _CountingNotifier<RefreshStatus> header =
              _CountingNotifier<RefreshStatus>(RefreshStatus.idle);
          final _CountingNotifier<LoadStatus> footer =
              _CountingNotifier<LoadStatus>(LoadStatus.idle);
          controller.headerMode!.dispose();
          controller.footerMode!.dispose();
          controller
            ..headerMode = header
            ..footerMode = footer;
          final _Runs runs = _Runs();
          await tester.pumpWidget(Directionality(
            textDirection: TextDirection.ltr,
            child: PullexRefresh(
              controller: controller,
              enablePullUp: true,
              header: const BaseHeader(),
              footer: const BaseFooter(),
              onRefreshAsync: runs.refresh.call,
              onLoadingAsync: runs.load.call,
              child: _list(),
            ),
          ));
          await side.start(tester, controller);
          expect(runs.of(side).count, 1);
          runs.of(side).single.complete();
          await pumpFor(tester, kResultSettle);

          await tester.pumpWidget(const SizedBox());

          expect(header.listeners, isEmpty);
          expect(footer.listeners, isEmpty);
        },
        variant: bothPlatforms,
      );
    }
  });
}

enum _Indicator {
  defaultIndicator('the default'),
  constIndicator('const'),
  freshIndicator('new non-const');

  const _Indicator(this.label);

  final String label;

  Widget? get header {
    return switch (this) {
      _Indicator.defaultIndicator => null,
      _Indicator.constIndicator => const BaseHeader(),
      _Indicator.freshIndicator => BaseHeader(),
    };
  }

  Widget? get footer {
    return switch (this) {
      _Indicator.defaultIndicator => null,
      _Indicator.constIndicator => const BaseFooter(),
      _Indicator.freshIndicator => BaseFooter(),
    };
  }
}

// Builds PullexRefresh directly so each build passes its own closures; the
// harness would pass one stable tear-off and hide a stale callback.
class _Rebuilt {
  _Rebuilt(this.tester) : controller = RefreshController() {
    tester.view.physicalSize = kDefaultSurfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(controller.dispose);
  }

  final WidgetTester tester;
  final RefreshController controller;
  final List<String> refreshCalls = <String>[];
  final List<String> loadCalls = <String>[];
  final List<Completer<void>> refreshes = <Completer<void>>[];
  final List<Completer<void>> loads = <Completer<void>>[];

  String describe() => 'header: ${controller.headerStatus}, '
      'footer: ${controller.footerStatus}, '
      'refresh calls $refreshCalls, load calls $loadCalls';

  Future<void> waitFor(bool Function() condition, String reason) {
    return pumpUntil(tester, condition, reason: '$reason. ${describe()}');
  }

  AsyncCallback _async(
    String build,
    List<String> calls,
    List<Completer<void>> completers,
  ) {
    return () {
      calls.add(build);
      final Completer<void> completer = Completer<void>();
      completers.add(completer);
      return completer.future;
    };
  }

  Future<void> pumpBuild(
    String build, {
    Widget? header,
    Widget? footer,
    bool isAsync = true,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const <LocalizationsDelegate<Object?>>[
          PullexLocalizations.delegate,
        ],
        home: Scaffold(
          body: PullexRefresh(
            controller: controller,
            header: header,
            footer: footer,
            enablePullUp: true,
            onRefreshAsync:
                isAsync ? _async(build, refreshCalls, refreshes) : null,
            onLoadingAsync: isAsync ? _async(build, loadCalls, loads) : null,
            onRefresh:
                isAsync ? null : () => refreshCalls.add('$build (plain)'),
            onLoading: isAsync ? null : () => loadCalls.add('$build (plain)'),
            child: _list(),
          ),
        ),
      ),
    );
  }
}

Future<_Rebuilt> _pumpTwice(WidgetTester tester, _Indicator indicator) async {
  final _Rebuilt rebuilt = _Rebuilt(tester);
  for (final String build in <String>['first', 'second']) {
    await rebuilt.pumpBuild(
      build,
      header: indicator.header,
      footer: indicator.footer,
    );
  }
  return rebuilt;
}
