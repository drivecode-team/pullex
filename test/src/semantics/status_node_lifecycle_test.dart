import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// The test header below writes to the controller from initState, which only
// a RefreshIndicator subclass can do while the refresher lays it out.
import 'package:pullex/src/internal/indicator_wrap.dart' as indicators;

import '../../helpers/helpers.dart';
import '../../helpers/status_node.dart';

// The status live region of PullexRefresh, node S, as the refresher around
// it changes: a header or footer that goes away, a new controller, a header
// mounted again while refreshing, a refresher that leaves the tree, and a
// run of onRefreshAsync or onLoadingAsync that a rebuild closes.

const String _refreshing = 'Refreshing…';
const String _refreshCompleted = 'Refresh completed';
const String _refreshFailed = 'Refresh failed';
const String _loading = 'Loading…';
const String _loadFailed = 'Load failed';

// requestRefresh(needMove: false) and requestLoading(needMove: false) set the
// status in a microtask, which pump() without a duration runs only after the
// frame it builds; a zero duration runs it first.
const Duration _afterMicrotasks = Duration.zero;

ConfigurationWrapper _flags({required bool action, required bool announce}) {
  return (Widget child) => RefreshConfiguration(
        enableSemanticsRefreshAction: action,
        enableSemanticsAnnouncements: announce,
        child: child,
      );
}

Future<void> _startRefresh(RefreshHarness harness) async {
  harness.controller.requestRefresh(needMove: false);
  await harness.tester.pump(_afterMicrotasks);
  expect(harness.headerStatus, RefreshStatus.refreshing,
      reason: harness.describe());
  expect(statusLabel(harness.tester), _refreshing);
}

Future<void> _startLoad(RefreshHarness harness) async {
  harness.controller.requestLoading(needMove: false);
  await harness.tester.pump(_afterMicrotasks);
  expect(harness.footerStatus, LoadStatus.loading, reason: harness.describe());
  expect(statusLabel(harness.tester), _loading);
}

// A list whose key decides whether a rebuild keeps the scroll view, and with
// it the footer, or creates new ones.
Widget _keyedList(String key) {
  return ListView.builder(
    key: ValueKey<String>(key),
    itemCount: 30,
    itemExtent: 50,
    itemBuilder: (BuildContext context, int index) => Text('item $index'),
  );
}

Future<void> _settle(WidgetTester tester) =>
    pumpFor(tester, const Duration(seconds: 1), step: kSlowFrame);

/// A header whose state writes `idle` to the controller's header notifier
/// from `initState`, while the refresher lays it out.
///
/// With [beforeSuper] it writes before `super.initState()`; otherwise after
/// it, where the mixin has already reset the status without notifying, so it
/// first puts `refreshing` back silently.
class _ResettingHeader extends indicators.RefreshIndicator {
  const _ResettingHeader({required this.beforeSuper});

  final bool beforeSuper;

  @override
  State<StatefulWidget> createState() => _ResettingHeaderState();
}

class _ResettingHeaderState
    extends indicators.RefreshIndicatorState<_ResettingHeader> {
  @override
  void initState() {
    final RefreshNotifier<RefreshStatus> mode =
        PullexRefresh.of(context)!.controller.headerMode!;
    if (widget.beforeSuper) {
      mode.value = RefreshStatus.idle;
      super.initState();
    } else {
      super.initState();
      mode.setValueWithNoNotify(RefreshStatus.refreshing);
      mode.value = RefreshStatus.idle;
    }
  }

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) =>
      const SizedBox(height: 60);
}

/// After a header was mounted again while refreshing: no error, the label is
/// empty without a second Refreshing…, and the late result stays silent.
Future<void> _expectRemountSilenced(
  WidgetTester tester,
  RefreshController controller,
  StatusLabelJournal journal,
) async {
  final List<FlutterErrorDetails> errors = await captureFlutterErrors(() async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  });
  expect(errors, isEmpty);
  expect(tester.takeException(), isNull);
  expect(controller.headerStatus, RefreshStatus.idle);
  expect(statusLabel(tester), '');

  controller.refreshCompleted();
  expect(await statusLabelsOverFrames(tester, 3), everyElement(''));
  expect(journal.spoken, <String>[_refreshing],
      reason: 'Refreshing… must not be read a second time, and the result '
          'of a refresh the remount reset must stay silent');
  await _settle(tester);
}

void main() {
  group('Status node when the footer goes away', () {
    testWidgets(
      'turning pull-up off during a load clears Loading… in the next frame',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true);
        await _startLoad(harness);

        await harness.rebuild(enablePullUp: false);
        await tester.pump();

        expect(statusLabel(tester), '');
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'turning pull-up off while Load failed is held clears it and its hold',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true);
        await _startLoad(harness);
        harness.controller.loadFailed();
        await tester.pump();
        await tester.pump();
        expect(statusLabel(tester), _loadFailed);
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        await harness.rebuild(enablePullUp: false);
        await tester.pump();
        expect(statusLabel(tester), '');
        await tester.pump(kStatusResultHold);

        expect(statusLabel(tester), '');
        expect(journal.labels, <String?>[_loadFailed, '']);
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'turning pull-up off during a refresh and a load keeps Refreshing…',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true);
        await _startLoad(harness);
        await _startRefresh(harness);

        await harness.rebuild(enablePullUp: false);
        await tester.pump();

        expect(statusLabel(tester), _refreshing);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a new controller during a load keeps Loading… and reads nothing new',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true);
        await _startLoad(harness);
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);
        final RefreshController next = RefreshController();
        addTearDown(next.dispose);

        await harness.rebuild(controller: next);
        await tester.pump();

        expect(next.footerStatus, LoadStatus.loading);
        expect(statusLabel(tester), _loading);
        expect(journal.labels, <String?>[_loading]);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a controller disposed during a load clears Loading… once the refresher '
      'rebuilds, and removing the refresher throws nothing',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: controller,
          enablePullUp: true,
        );
        await _startLoad(harness);

        controller.dispose();
        await harness.rebuild(textDirection: TextDirection.ltr);
        await tester.pump();
        expect(statusLabel(tester), '');
        expect(tester.takeException(), isNull);

        await harness.unmount();
        await tester.pump(kStatusResultHold);
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node when the header goes away', () {
    testWidgets(
      'turning pull-down off during a refresh clears Refreshing… in the next '
      'frame',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        await _startRefresh(harness);

        await harness.rebuild(enablePullDown: false);
        await tester.pump();

        expect(statusLabel(tester), '');
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    for (final bool failed in <bool>[false, true]) {
      final String result = failed ? _refreshFailed : _refreshCompleted;
      testWidgets(
        'turning pull-down off while $result is held clears it and its hold',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(tester);
          await _startRefresh(harness);
          if (failed) {
            harness.controller.refreshFailed();
          } else {
            harness.controller.refreshCompleted();
          }
          await tester.pump();
          expect(statusLabel(tester), result);
          final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

          await harness.rebuild(enablePullDown: false);
          await tester.pump();
          expect(statusLabel(tester), '');
          await tester.pump(kStatusResultHold);

          expect(journal.labels, <String?>[result, '']);
          expect(tester.takeException(), isNull);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'turning pull-down off during a load keeps Loading…',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true);
        await _startLoad(harness);

        await harness.rebuild(enablePullDown: false);
        await tester.pump();

        expect(statusLabel(tester), _loading);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a new controller during a refresh keeps Refreshing…, and its result '
      'is read because the refresh was seen on the old controller',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        await _startRefresh(harness);
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);
        final RefreshController next = RefreshController();
        addTearDown(next.dispose);

        await harness.rebuild(controller: next);
        await tester.pump();
        expect(next.headerStatus, RefreshStatus.refreshing);
        expect(statusLabel(tester), _refreshing);
        expect(journal.labels, <String?>[_refreshing],
            reason: 'copying the statuses into the new controller is no news');

        next.refreshCompleted();
        await tester.pump();

        expect(statusLabel(tester), _refreshCompleted);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'with the second floor enabled, turning pull-down off keeps the header '
      'and Refreshing…, and turning the second floor off too clears it',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enableTwoLevel: true);
        await _startRefresh(harness);

        await harness.rebuild(enablePullDown: false);
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(statusLabel(tester), _refreshing);

        await harness.rebuild(enableTwoLevel: false);
        await tester.pump();
        expect(statusLabel(tester), '');
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    for (final bool failed in <bool>[false, true]) {
      testWidgets(
        'without a header ${failed ? 'refreshFailed' : 'refreshCompleted'} '
        'stays silent',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, enablePullDown: false);
          final StatusLabelJournal journal = StatusLabelJournal.attach(tester);
          expect(statusLabel(tester), '');

          if (failed) {
            harness.controller.refreshFailed();
          } else {
            harness.controller.refreshCompleted();
          }
          expect(await statusLabelsOverFrames(tester, 3), everyElement(''));
          await tester.pump(kStatusResultHold);

          expect(journal.labels, <String?>['']);
        },
        variant: bothPlatforms,
      );
    }
  });

  group('Status node when the header is mounted again while refreshing', () {
    testWidgets(
      'turning pull-down off and on reads nothing more',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);
        await _startRefresh(harness);

        await harness.rebuild(enablePullDown: false);
        await tester.pump();
        await harness.rebuild(enablePullDown: true);

        await _expectRemountSilenced(tester, harness.controller, journal);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'switching the header type reads nothing more',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);
        await _startRefresh(harness);

        await harness.rebuild(header: const MaterialHeader());

        await _expectRemountSilenced(tester, harness.controller, journal);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a new key on the refresher with the same controller reads nothing more',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          refresherKey: const ValueKey<int>(1),
        );
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);
        await _startRefresh(harness);

        await harness.rebuild(refresherKey: const ValueKey<int>(2));

        await _expectRemountSilenced(tester, harness.controller, journal);
      },
      variant: bothPlatforms,
    );

    for (final bool beforeSuper in <bool>[true, false]) {
      testWidgets(
        'a header that resets the status from initState '
        '${beforeSuper ? 'before' : 'after'} super.initState reads nothing '
        'more',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(tester);
          final StatusLabelJournal journal = StatusLabelJournal.attach(tester);
          await _startRefresh(harness);
          int notificationsDuringFrame = 0;
          void countDuringFrame() {
            if (tester.binding.schedulerPhase ==
                SchedulerPhase.persistentCallbacks) {
              notificationsDuringFrame++;
            }
          }

          harness.controller.headerMode!.addListener(countDuringFrame);
          addTearDown(() =>
              harness.controller.headerMode?.removeListener(countDuringFrame));

          await harness.rebuild(
            header: _ResettingHeader(beforeSuper: beforeSuper),
          );

          expect(notificationsDuringFrame, greaterThan(0),
              reason: 'the header must notify while it is laid out, '
                  'otherwise this test proves nothing');
          await _expectRemountSilenced(tester, harness.controller, journal);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'returning to a tab that was not kept alive reads nothing more',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        final TabController tabs =
            TabController(length: 2, vsync: const TestVSync());
        addTearDown(tabs.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TabBarView(
                controller: tabs,
                children: <Widget>[
                  PullexRefresh(
                    controller: controller,
                    child: ListView.builder(
                      itemCount: 30,
                      itemExtent: 50,
                      itemBuilder: (BuildContext context, int index) =>
                          Text('item $index'),
                    ),
                  ),
                  const Text('second tab'),
                ],
              ),
            ),
          ),
        );
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);
        controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        expect(controller.headerStatus, RefreshStatus.refreshing);
        expect(statusLabel(tester), _refreshing);

        tabs.animateTo(1);
        await pumpFor(tester, const Duration(milliseconds: 500));
        tabs.animateTo(0);
        await pumpFor(tester, const Duration(milliseconds: 500));

        await _expectRemountSilenced(tester, controller, journal);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node when the refresher leaves the tree', () {
    testWidgets(
      'removing it while refreshing throws nothing and leaves no timer',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        await _startRefresh(harness);

        await harness.unmount();
        harness.controller.refreshCompleted();
        await tester.pump(kStatusResultHold);

        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    for (final bool failed in <bool>[false, true]) {
      final String result = failed ? _refreshFailed : _refreshCompleted;
      testWidgets(
        'removing it while $result is held throws nothing and leaves no '
        'timer',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(tester);
          await _startRefresh(harness);
          if (failed) {
            harness.controller.refreshFailed();
          } else {
            harness.controller.refreshCompleted();
          }
          await tester.pump();
          expect(statusLabel(tester), result);

          // Past the header's own 600 ms delay before it closes, so the only
          // timer left to the removal is the hold of the result.
          await tester.pump(const Duration(milliseconds: 700));
          expect(statusLabel(tester), result);
          await harness.unmount();

          expect(tester.takeException(), isNull);
        },
        variant: bothPlatforms,
      );
    }
  });

  group('Status node when an async run is closed', () {
    testWidgets(
      'a refresh run pending while the refresher is removed announces '
      'nothing, and a new refresher with the same controller starts empty',
      (WidgetTester tester) async {
        final ControlledCallback onRefreshAsync = ControlledCallback();
        final RefreshHarness harness =
            await pumpRefresher(tester, onRefreshAsync: onRefreshAsync.call);
        await _startRefresh(harness);
        expect(onRefreshAsync.count, 1);

        await harness.unmount();
        expect(tester.takeException(), isNull);
        expect(harness.headerStatus, RefreshStatus.idle);
        onRefreshAsync.single.complete();
        await tester.pump();
        await harness.rebuild();
        await tester.pump();

        expect(statusLabel(tester), '');
        expect(announcements(tester), isEmpty);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a load run pending while the refresher is removed announces nothing, '
      'and a new refresher with the same controller starts empty',
      (WidgetTester tester) async {
        final ControlledCallback onLoadingAsync = ControlledCallback();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          enablePullUp: true,
          onLoadingAsync: onLoadingAsync.call,
        );
        await _startLoad(harness);

        await harness.unmount();
        expect(tester.takeException(), isNull);
        onLoadingAsync.single.complete();
        await tester.pump();
        await harness.rebuild();
        await tester.pump();

        expect(statusLabel(tester), '');
        expect(announcements(tester), isEmpty);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    for (final bool isLoad in <bool>[true, false]) {
      testWidgets(
        'a ${isLoad ? 'load' : 'refresh'} run pending while the controller '
        'moves to a refresher with a new key leaves the new status node '
        'empty, also after the old future completes',
        (WidgetTester tester) async {
          final ControlledCallback callback = ControlledCallback();
          final RefreshHarness harness = await pumpRefresher(
            tester,
            enablePullUp: isLoad,
            refresherKey: const ValueKey<int>(1),
            onRefreshAsync: isLoad ? null : callback.call,
            onLoadingAsync: isLoad ? callback.call : null,
          );
          if (isLoad) {
            await _startLoad(harness);
          } else {
            await _startRefresh(harness);
          }

          await harness.rebuild(refresherKey: const ValueKey<int>(2));
          await tester.pump();
          expect(statusLabel(tester), '');
          callback.single.complete();
          await tester.pump();
          await tester.pump();

          expect(statusLabel(tester), '');
          expect(callback.count, 1);
          expect(announcements(tester), isEmpty);
          expect(tester.takeException(), isNull);
          await _settle(tester);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'a refresh run pending while pull-down is turned off clears '
      'Refreshing…, and the late future changes nothing',
      (WidgetTester tester) async {
        final ControlledCallback onRefreshAsync = ControlledCallback();
        final RefreshHarness harness =
            await pumpRefresher(tester, onRefreshAsync: onRefreshAsync.call);
        await _startRefresh(harness);

        await harness.rebuild(enablePullDown: false);
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.idle);
        expect(statusLabel(tester), '');
        onRefreshAsync.single.complete();
        await tester.pump();
        await tester.pump();

        expect(statusLabel(tester), '');
        expect(announcements(tester), isEmpty);
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a load run pending while pull-up is turned off clears Loading…, and '
      'the late future changes nothing',
      (WidgetTester tester) async {
        final ControlledCallback onLoadingAsync = ControlledCallback();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          enablePullUp: true,
          onLoadingAsync: onLoadingAsync.call,
        );
        await _startLoad(harness);

        await harness.rebuild(enablePullUp: false);
        await tester.pump();
        expect(statusLabel(tester), '');
        onLoadingAsync.single.complete();
        await tester.pump();
        await tester.pump();

        expect(statusLabel(tester), '');
        expect(announcements(tester), isEmpty);
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a load run pending while a new child scroll view re-creates the '
      'footer clears Loading…',
      (WidgetTester tester) async {
        final ControlledCallback onLoadingAsync = ControlledCallback();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          enablePullUp: true,
          onLoadingAsync: onLoadingAsync.call,
          child: _keyedList('a'),
        );
        await _startLoad(harness);

        await harness.rebuild(child: _keyedList('b'));
        await tester.pump();
        await tester.pump();
        expect(harness.footerStatus, LoadStatus.idle,
            reason: 'the footer must be re-created, otherwise this test '
                'proves nothing');

        expect(statusLabel(tester), '');
        onLoadingAsync.single.complete();
        await tester.pump();
        expect(statusLabel(tester), '');
        expect(announcements(tester), isEmpty);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node with announcements turned off', () {
    testWidgets(
      'turning announcements off while Refreshing… is shown removes the live '
      'region and throws nothing',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          configuration: _flags(action: true, announce: true),
        );
        await _startRefresh(harness);

        await harness.rebuild(
            configuration: _flags(action: true, announce: false));
        await tester.pump();

        expect(liveRegionNodes(tester), isEmpty);
        harness.controller.refreshCompleted();
        await tester.pump();
        expect(liveRegionNodes(tester), isEmpty);
        expect(tester.takeException(), isNull);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );
  });
}
