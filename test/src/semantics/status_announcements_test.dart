import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../../helpers/status_node.dart';

// The status live region of PullexRefresh, node S: which label it carries
// frame by frame as the header and the footer change status, how long a
// result stays, and which results stay silent. A screen reader announces a
// live region when its label changes between two frames, so the labels are
// read after every frame.

const String _refresh = 'Refresh';
const String _refreshing = 'Refreshing…';
const String _refreshCompleted = 'Refresh completed';
const String _refreshFailed = 'Refresh failed';
const String _loading = 'Loading…';
const String _loadFailed = 'Load failed';
const String _noMore = 'No more data';

const Duration _justBeforeHoldEnds = Duration(milliseconds: 1999);
const Duration _lastMillisecond = Duration(milliseconds: 1);

ConfigurationWrapper _flags({required bool action, required bool announce}) {
  return (Widget child) => RefreshConfiguration(
        enableSemanticsRefreshAction: action,
        enableSemanticsAnnouncements: announce,
        child: child,
      );
}

// requestRefresh(needMove: false), requestLoading(needMove: false) and the
// refresh action set the status in a microtask. pump() without a duration
// runs microtasks only after the frame it builds, so the status would reach
// node S a frame late; a zero duration runs them first.
const Duration _afterMicrotasks = Duration.zero;

Future<void> _startRefresh(RefreshHarness harness) async {
  harness.controller.requestRefresh(needMove: false);
  await harness.tester.pump(_afterMicrotasks);
  expect(harness.headerStatus, RefreshStatus.refreshing,
      reason: harness.describe());
}

Future<void> _startLoad(RefreshHarness harness) async {
  harness.controller.requestLoading(needMove: false);
  await harness.tester.pump(_afterMicrotasks);
  expect(harness.footerStatus, LoadStatus.loading, reason: harness.describe());
}

// The controller applies load results after the frame, so node S changes in
// the frame after that.
Future<void> _pumpLoadResult(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

Future<void> _expectHeldThenCleared(WidgetTester tester, String label) async {
  expect(statusLabel(tester), label);
  await tester.pump(_justBeforeHoldEnds);
  expect(statusLabel(tester), label,
      reason: 'a result must stay for 2000 ms after it was set');
  await tester.pump(_lastMillisecond);
  expect(statusLabel(tester), '',
      reason: 'a result must be cleared 2000 ms after it was set');
}

Future<void> _settle(WidgetTester tester) =>
    pumpFor(tester, const Duration(seconds: 1), step: kSlowFrame);

void main() {
  group('Status node', () {
    testWidgets(
      'exists from the first frame as one empty live region that is no focus '
      'stop and offers no action',
      (WidgetTester tester) async {
        await pumpRefresher(tester);

        expect(liveRegionNodes(tester), hasLength(1));
        final SemanticsNode node = requireStatusNode(tester);
        expect(node, semanticsWith(isLiveRegion: true, label: ''));
        expect(node.getSemanticsData().actions, 0,
            reason: 'an empty status node must offer no action at all');
        expect(isFocusStop(tester, node), isFalse);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a refresh reads empty, Refreshing… and Refresh completed frame by '
      'frame, stays a live region throughout and clears the result 2000 ms '
      'after it was set',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);
        expect(requireStatusNode(tester),
            semanticsWith(isLiveRegion: true, label: ''));

        await _startRefresh(harness);
        expect(requireStatusNode(tester),
            semanticsWith(isLiveRegion: true, label: _refreshing));

        harness.controller.refreshCompleted();
        await tester.pump();
        expect(requireStatusNode(tester),
            semanticsWith(isLiveRegion: true, label: _refreshCompleted));

        await tester.pump(_justBeforeHoldEnds);
        expect(requireStatusNode(tester),
            semanticsWith(isLiveRegion: true, label: _refreshCompleted));
        await tester.pump(_lastMillisecond);
        expect(requireStatusNode(tester),
            semanticsWith(isLiveRegion: true, label: ''));

        expect(
            journal.labels, <String?>['', _refreshing, _refreshCompleted, '']);
        expect(announcements(tester), isEmpty,
            reason: 'the status must reach screen readers through the live '
                'region only, never through SemanticsService.announce');
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a failed refresh reads Refresh failed, clears it after 2000 ms and '
      'offers the action again once the header is idle',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        await _startRefresh(harness);
        harness.controller.refreshFailed();
        await tester.pump();

        await _expectHeldThenCleared(tester, _refreshFailed);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
        await tester.pump();
        expect(
            customActionLabels(refreshActionNode(tester)), <String>[_refresh]);
        expect(journal.labels, <String?>['', _refreshing, _refreshFailed, '']);
        expect(announcements(tester), isEmpty);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'pulling past the trigger and dragging back below it before the '
      'release announces nothing',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        expect(harness.headerStatus, RefreshStatus.canRefresh,
            reason: harness.describe());
        expect(statusLabel(tester), '');
        for (int step = 0; step < 10; step++) {
          await gesture.moveBy(towardsHeader(-20));
          await tester.pump();
          expect(statusLabel(tester), '');
        }
        expect(harness.headerStatus, RefreshStatus.idle,
            reason: harness.describe());
        await gesture.up();
        await _settle(tester);

        expect(statusLabel(tester), '');
        expect(journal.labels, <String?>['']);
        expect(harness.refreshCalls, 0);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node for the footer', () {
    final Map<String, (void Function(RefreshController), String, LoadStatus)>
        results =
        <String, (void Function(RefreshController), String, LoadStatus)>{
      'loadNoData': (
        (RefreshController controller) => controller.loadNoData(),
        _noMore,
        LoadStatus.noMore,
      ),
      'loadFailed': (
        (RefreshController controller) => controller.loadFailed(),
        _loadFailed,
        LoadStatus.failed,
      ),
    };
    results.forEach((String name,
        (void Function(RefreshController), String, LoadStatus) result) {
      testWidgets(
        'a load ended by $name reads Loading… and then ${result.$2}, and '
        'clears the result after 2000 ms while the footer stays '
        '${result.$3.name}',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, enablePullUp: true);
          final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

          await _startLoad(harness);
          expect(statusLabel(tester), _loading);
          result.$1(harness.controller);
          await _pumpLoadResult(tester);

          await _expectHeldThenCleared(tester, result.$2);
          expect(harness.footerStatus, result.$3);
          expect(journal.labels, <String?>['', _loading, result.$2, '']);
          expect(announcements(tester), isEmpty);
          await _settle(tester);
        },
        variant: bothPlatforms,
      );
    });

    testWidgets(
      'a load ended by loadComplete clears Loading… at once without a result',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true);
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        await _startLoad(harness);
        harness.controller.loadComplete();
        await tester.pump();
        expect(statusLabel(tester), _loading,
            reason: 'the footer is still loading until after this frame');
        await tester.pump();

        expect(harness.footerStatus, LoadStatus.idle);
        expect(statusLabel(tester), '');
        expect(journal.labels, <String?>['', _loading, '']);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'loadComplete during a refresh leaves Refreshing… in place',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true);

        await _startLoad(harness);
        expect(statusLabel(tester), _loading);
        await _startRefresh(harness);
        expect(statusLabel(tester), _refreshing,
            reason: 'the latest event wins the one status node');
        harness.controller.loadComplete();
        await _pumpLoadResult(tester);

        expect(harness.footerStatus, LoadStatus.idle);
        expect(statusLabel(tester), _refreshing);
        harness.controller.refreshCompleted();
        await tester.pump();
        expect(statusLabel(tester), _refreshCompleted);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'the refresh action during a load refreshes and reads Refreshing…',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true);
        await _startLoad(harness);
        expect(harness.headerStatus, RefreshStatus.idle);

        performCustomAction(tester, refreshActionNode(tester), _refresh);
        await tester.pump(_afterMicrotasks);

        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(harness.footerStatus, LoadStatus.loading);
        expect(statusLabel(tester), _refreshing);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node results without a refresh or load it saw', () {
    for (final bool failed in <bool>[false, true]) {
      testWidgets(
        'a refresh started without notifying while scrolling to the header '
        'stays silent, also after ${failed ? 'refreshFailed' : 'refreshCompleted'}',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());
          final StatusLabelJournal journal = StatusLabelJournal.attach(tester);
          harness.position.jumpTo(600);
          await tester.pump();

          harness.controller.requestRefresh(needCallback: false);
          await pumpFor(tester, kRequestRefreshSettle + kFrame * 4);
          expect(harness.headerStatus, RefreshStatus.refreshing,
              reason: harness.describe());
          expect(harness.refreshCalls, 0);
          if (failed) {
            harness.controller.refreshFailed();
          } else {
            harness.controller.refreshCompleted();
          }
          expect(await statusLabelsOverFrames(tester, 3), everyElement(''));
          await tester.pump(kStatusResultHold);

          expect(statusLabel(tester), '');
          expect(journal.labels, <String?>['']);
          await _settle(tester);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'a load started without notifying while scrolling to the footer stays '
      'silent after loadFailed',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true);
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        harness.controller.requestLoading(needCallback: false);
        await pumpFor(tester, kRequestLoadingSettle + kFrame * 4);
        expect(harness.footerStatus, LoadStatus.loading,
            reason: harness.describe());
        expect(harness.loadCalls, 0);
        harness.controller.loadFailed();
        expect(await statusLabelsOverFrames(tester, 3), everyElement(''));
        await tester.pump(kStatusResultHold);

        expect(harness.footerStatus, LoadStatus.failed);
        expect(journal.labels, <String?>['']);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a load requested without callback but also without scrolling '
      'notifies, so it reads Loading… and then Load failed',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true);

        harness.controller.requestLoading(needMove: false, needCallback: false);
        await tester.pump(_afterMicrotasks);
        expect(harness.loadCalls, 1,
            reason: 'without scrolling the controller ignores needCallback');
        expect(statusLabel(tester), _loading);
        harness.controller.loadFailed();
        await _pumpLoadResult(tester);

        expect(statusLabel(tester), _loadFailed);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'loadNoData right after the first frame of a short list stays silent',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true, itemCount: 3);
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        harness.controller.loadNoData();
        expect(await statusLabelsOverFrames(tester, 3), everyElement(''));
        await tester.pump(kStatusResultHold);

        expect(harness.footerStatus, LoadStatus.noMore);
        expect(statusLabel(tester), '');
        expect(journal.labels, <String?>['']);
      },
      variant: bothPlatforms,
    );

    for (final bool failed in <bool>[false, true]) {
      testWidgets(
        '${failed ? 'refreshFailed' : 'refreshCompleted'} on an idle header '
        'in the middle of the list stays silent',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(tester);
          harness.position.jumpTo(600);
          await tester.pump();
          final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

          if (failed) {
            harness.controller.refreshFailed();
          } else {
            harness.controller.refreshCompleted();
          }
          expect(await statusLabelsOverFrames(tester, 3), everyElement(''));
          await tester.pump(kStatusResultHold);

          expect(statusLabel(tester), '');
          expect(journal.labels, <String?>['']);
          await _settle(tester);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'refreshToIdle ends Refreshing… with an empty label the next frame and '
      'announces no result',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);
        await _startRefresh(harness);
        expect(statusLabel(tester), _refreshing);

        harness.controller.refreshToIdle();
        await tester.pump();
        expect(statusLabel(tester), '');
        await tester.pump(kStatusResultHold);

        expect(journal.labels, <String?>['', _refreshing, '']);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node from the first frame', () {
    testWidgets(
      'a header refreshing from the first frame stays silent until its '
      'result, which is announced',
      (WidgetTester tester) async {
        final RefreshController controller =
            RefreshController(initialRefreshStatus: RefreshStatus.refreshing);
        addTearDown(controller.dispose);
        await pumpRefresher(tester, controller: controller);
        expect(statusLabel(tester), '');
        await tester.pump();
        expect(statusLabel(tester), '');

        controller.refreshCompleted();
        await tester.pump();

        expect(statusLabel(tester), _refreshCompleted);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a footer with no more data from the first frame stays silent',
      (WidgetTester tester) async {
        final RefreshController controller =
            RefreshController(initialLoadStatus: LoadStatus.noMore);
        addTearDown(controller.dispose);
        await pumpRefresher(tester, controller: controller, enablePullUp: true);
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        await tester.pump(kStatusResultHold);

        expect(statusLabel(tester), '');
        expect(journal.labels, <String?>['']);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'initialRefresh reads Refreshing… once the header refreshes',
      (WidgetTester tester) async {
        final RefreshController controller =
            RefreshController(initialRefresh: true);
        addTearDown(controller.dispose);
        final RefreshHarness harness =
            await pumpRefresher(tester, controller: controller);
        expect(statusLabel(tester), '');

        await pumpUntil(
          tester,
          () => controller.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        await tester.pump();

        expect(statusLabel(tester), _refreshing);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node texts', () {
    testWidgets(
      'an app translation with no refreshing text and an empty completed text '
      'leaves the label empty for the whole refresh',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        await pumpLocalizedApp(
          tester,
          PullexRefresh(
            controller: controller,
            header: CustomHeader(
              builder: (BuildContext context, RefreshStatus? mode) =>
                  const SizedBox(height: 60),
            ),
            child: ListView.builder(
              itemCount: 30,
              itemExtent: 50,
              itemBuilder: (BuildContext context, int index) =>
                  Text('item $index'),
            ),
          ),
          delegates: <LocalizationsDelegate<Object?>>[
            FixedStringsDelegate(_SilentStrings()),
          ],
        );
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);
        expect(statusLabel(tester), '');

        controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        expect(controller.headerStatus, RefreshStatus.refreshing);
        expect(statusLabel(tester), '');
        controller.refreshCompleted();
        await tester.pump();
        expect(statusLabel(tester), '');
        await tester.pump(kStatusResultHold);

        expect(journal.labels, <String?>['']);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node when the footer ends in the frame it turned idle', () {
    Future<RefreshHarness> pumpLoading(WidgetTester tester) async {
      final RefreshHarness harness =
          await pumpRefresher(tester, enablePullUp: true);
      await _startLoad(harness);
      expect(statusLabel(tester), _loading);
      return harness;
    }

    testWidgets(
      'loadComplete and loadNoData called together read No more data and '
      'clear it after 2000 ms',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpLoading(tester);

        harness.controller
          ..loadComplete()
          ..loadNoData();
        final List<String> frames = await statusLabelsOverFrames(tester, 2);

        expect(harness.footerStatus, LoadStatus.noMore);
        expect(frames, contains(_noMore));
        await _expectHeldThenCleared(tester, _noMore);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'loadNoData two frames after loadComplete stays silent',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpLoading(tester);
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        harness.controller.loadComplete();
        await tester.pump();
        await tester.pump();
        harness.controller.loadNoData();
        final List<String> frames = await statusLabelsOverFrames(tester, 3);
        await tester.pump(kStatusResultHold);

        expect(harness.footerStatus, LoadStatus.noMore);
        expect(frames, everyElement(''));
        expect(journal.spoken, <String>[_loading]);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'after loadComplete and loadNoData together, a later loadFailed is '
      'still the end of the load seen and reads Load failed',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpLoading(tester);
        harness.controller
          ..loadComplete()
          ..loadNoData();
        await statusLabelsOverFrames(tester, 2);
        await tester.pump(kStatusResultHold);
        expect(harness.footerStatus, LoadStatus.noMore);
        expect(statusLabel(tester), '');

        harness.controller.loadFailed();
        await _pumpLoadResult(tester);

        expect(harness.footerStatus, LoadStatus.failed);
        expect(statusLabel(tester), _loadFailed);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node when the same result comes again', () {
    for (final bool failed in <bool>[false, true]) {
      final String result = failed ? _refreshFailed : _refreshCompleted;
      testWidgets(
        '"$result" from an onRefresh that settles at once is read again '
        'after one empty frame and held 2000 ms from then',
        (WidgetTester tester) async {
          final RefreshController controller = RefreshController();
          addTearDown(controller.dispose);
          void settle() => failed
              ? controller.refreshFailed()
              : controller.refreshCompleted();
          bool settleAtOnce = false;
          final RefreshHarness harness = await pumpRefresher(
            tester,
            controller: controller,
            header: const BaseHeader(),
            onRefresh: () {
              if (settleAtOnce) {
                settle();
              }
            },
          );
          await _startRefresh(harness);
          settle();
          await tester.pump();
          await pumpUntil(
            tester,
            () => controller.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
          // The custom action comes back a frame after the header is idle.
          await tester.pump();
          expect(statusLabel(tester), result,
              reason: 'the first result must still be held');
          final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

          settleAtOnce = true;
          performCustomAction(tester, refreshActionNode(tester), _refresh);
          final List<String> frames = await statusLabelsOverFrames(tester, 2);

          expect(harness.refreshCalls, 2);
          expect(frames, <String>['', result],
              reason: 'the repeated result needs exactly one empty frame '
                  'before it, or the platform hears no change');
          await _expectHeldThenCleared(tester, result);
          expect(journal.labels, <String?>[result, '', result, '']);
          await _settle(tester);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'an action while a result is held starts Refreshing… the next frame, '
      'without an empty frame',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        await _startRefresh(harness);
        harness.controller.refreshCompleted();
        await tester.pump();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
        await tester.pump();
        expect(statusLabel(tester), _refreshCompleted);
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        performCustomAction(tester, refreshActionNode(tester), _refresh);
        await tester.pump(_afterMicrotasks);

        expect(statusLabel(tester), _refreshing);
        expect(journal.labels, <String?>[_refreshCompleted, _refreshing]);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node when announcements are turned on while running', () {
    for (final bool async in <bool>[false, true]) {
      testWidgets(
        'an action with an onRefresh that ${async ? 'settles later' : 'settles at once'} '
        '${async ? 'reads Refreshing… and then Refresh completed' : 'stays silent, as documented'}',
        (WidgetTester tester) async {
          final RefreshController controller = RefreshController();
          addTearDown(controller.dispose);
          final RefreshHarness harness = await pumpRefresher(
            tester,
            controller: controller,
            configuration: _flags(action: false, announce: false),
            onRefresh: async ? null : controller.refreshCompleted,
          );
          await harness.rebuild(
              configuration: _flags(action: true, announce: true));
          await tester.pump();
          expect(statusLabel(tester), '');
          final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

          performCustomAction(tester, refreshActionNode(tester), _refresh);
          await tester.pump(_afterMicrotasks);
          if (async) {
            expect(statusLabel(tester), _refreshing);
            controller.refreshCompleted();
            await tester.pump();
            expect(statusLabel(tester), _refreshCompleted);
          } else {
            await pumpFor(tester, kStatusResultHold + kFrame);
            expect(journal.labels, <String?>['']);
          }

          expect(harness.refreshCalls, 1);
          expect(tester.takeException(), isNull);
          await _settle(tester);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'with announcements on from the first build, an onRefresh that settles '
      'at once reads Refresh completed',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        await pumpRefresher(
          tester,
          controller: controller,
          onRefresh: controller.refreshCompleted,
        );
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        performCustomAction(tester, refreshActionNode(tester), _refresh);
        await tester.pump(_afterMicrotasks);

        expect(statusLabel(tester), _refreshCompleted);
        expect(journal.spoken, <String>[_refreshCompleted]);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );
  });
}

// An app translation whose refreshing text is missing and whose completed
// text is empty.
class _SilentStrings with RefreshString {
  _SilentStrings() {
    refreshCompleteText = '';
  }
}
