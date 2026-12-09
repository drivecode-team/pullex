import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// The test header below writes to the controller from initState, which only
// a RefreshIndicator subclass can do while the refresher lays it out.
import 'package:pullex/src/internal/indicator_wrap.dart' as indicators;

import '../../helpers/helpers.dart';

// The semantics layer of PullexRefresh as a whole: it never rebuilds the
// scroll view, follows a new controller, handles statuses written while the
// refresher builds or lays out, and is configured by RefreshConfiguration.

const String _refresh = 'Refresh';

ConfigurationWrapper _flags({required bool action, required bool announce}) {
  return (Widget child) => RefreshConfiguration(
        enableSemanticsRefreshAction: action,
        enableSemanticsAnnouncements: announce,
        child: child,
      );
}

bool _offersRefresh(WidgetTester tester) =>
    customActionLabels(refreshActionNode(tester)).contains(_refresh);

class _Row extends StatefulWidget {
  const _Row({super.key, required this.label});

  final String label;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  @override
  Widget build(BuildContext context) => Text(widget.label);
}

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

/// Counts the notifications of [mode] sent while a frame builds, lays out or
/// paints, which is when a listener must not call `setState` on an ancestor.
int Function() _countNotificationsDuringFrame(
  RefreshNotifier<RefreshStatus> mode,
) {
  int count = 0;
  void listener() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      count++;
    }
  }

  mode.addListener(listener);
  addTearDown(() => mode.removeListener(listener));
  return () => count;
}

Future<void> _expectResetHandledAfterFrame(
  WidgetTester tester,
  RefreshHarness harness,
) async {
  expect(tester.takeException(), isNull);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  expect(tester.takeException(), isNull);
  expect(harness.headerStatus, RefreshStatus.idle, reason: harness.describe());
  expect(_offersRefresh(tester), isTrue,
      reason: 'the idle header must bring the action back');
}

void main() {
  group('Refresh semantics layer keeps the scroll view', () {
    testWidgets(
      'toggling the flags, pull-down and the direction keeps the offset and '
      'the row state',
      (WidgetTester tester) async {
        final GlobalKey<_RowState> rowKey = GlobalKey<_RowState>();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          configuration: _flags(action: true, announce: true),
          child: ListView.builder(
            itemCount: 30,
            itemExtent: 50,
            itemBuilder: (BuildContext context, int index) => index == 10
                ? _Row(key: rowKey, label: 'item $index')
                : Text('item $index'),
          ),
        );
        harness.position.jumpTo(300);
        await tester.pump();
        final _RowState row = rowKey.currentState!;

        Future<void> expectKept(String step) async {
          await tester.pump();
          expect(rowKey.currentState, same(row), reason: step);
          expect(harness.position.pixels, 300, reason: step);
        }

        await harness.rebuild(
            configuration: _flags(action: false, announce: true));
        await expectKept('action off');
        expect(_offersRefresh(tester), isFalse);
        await harness.rebuild(
            configuration: _flags(action: false, announce: false));
        await expectKept('both off');
        await harness.rebuild(
            configuration: _flags(action: true, announce: false));
        await expectKept('action on');
        expect(_offersRefresh(tester), isTrue);
        await harness.rebuild(
            configuration: _flags(action: true, announce: true));
        await expectKept('both on');
        await harness.rebuild(textDirection: TextDirection.rtl);
        await expectKept('right to left');
        await harness.rebuild(textDirection: TextDirection.ltr);
        await harness.rebuild(enablePullDown: false);
        await expectKept('pull-down off');
        expect(_offersRefresh(tester), isFalse);
        await harness.rebuild(enablePullDown: true);
        await expectKept('pull-down on');
        expect(_offersRefresh(tester), isTrue);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'toggling the flags while refreshing keeps the offset and the row state',
      (WidgetTester tester) async {
        final GlobalKey<_RowState> rowKey = GlobalKey<_RowState>();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          configuration: _flags(action: true, announce: true),
          child: ListView.builder(
            itemCount: 30,
            itemExtent: 50,
            itemBuilder: (BuildContext context, int index) => index == 10
                ? _Row(key: rowKey, label: 'item $index')
                : Text('item $index'),
          ),
        );
        harness.position.jumpTo(300);
        await tester.pump();
        harness.controller.requestRefresh(needMove: false);
        await tester.pump();
        await tester.pump(kFrame);
        expect(harness.headerStatus, RefreshStatus.refreshing);
        final _RowState row = rowKey.currentState!;
        final double pixels = harness.position.pixels;

        for (final (bool, bool) flags in <(bool, bool)>[
          (false, true),
          (false, false),
          (true, false),
          (true, true),
        ]) {
          await harness.rebuild(
              configuration: _flags(action: flags.$1, announce: flags.$2));
          await tester.pump();
          expect(rowKey.currentState, same(row), reason: '$flags');
          expect(harness.position.pixels, pixels, reason: '$flags');
        }
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });

  group('Refresh semantics layer follows the controller', () {
    testWidgets(
      'after a controller swap the action refreshes through the new controller',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        final RefreshController previous = harness.controller;
        final RefreshController next = RefreshController();
        addTearDown(next.dispose);

        await harness.rebuild(controller: next);
        await tester.pump();
        performCustomAction(tester, refreshActionNode(tester), _refresh);
        await tester.pump();

        expect(next.headerStatus, RefreshStatus.refreshing);
        expect(previous.headerStatus, RefreshStatus.idle);
        expect(harness.refreshCalls, 1);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a refresh copied into a new controller hides the action until the new '
      'controller is idle again',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        harness.controller.requestRefresh(needMove: false);
        await tester.pump();
        final RefreshController next = RefreshController();
        addTearDown(next.dispose);

        await harness.rebuild(controller: next);
        await tester.pump();
        expect(next.headerStatus, RefreshStatus.refreshing);
        expect(_offersRefresh(tester), isFalse);

        // refreshToIdle rebuilds neither the refresher nor its header, so
        // only the layer's own subscription brings the action back.
        next.refreshToIdle();
        await tester.pump();
        expect(_offersRefresh(tester), isTrue);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'removing the refresher while refreshing throws nothing',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        performCustomAction(tester, refreshActionNode(tester), _refresh);
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.refreshing);

        await harness.unmount();
        harness.controller.refreshCompleted();
        await tester.pump(const Duration(seconds: 1));

        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a controller disposed before the refresher throws nothing on rebuild '
      'or removal',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        final RefreshHarness harness =
            await pumpRefresher(tester, controller: controller);

        controller.dispose();
        await harness.rebuild(textDirection: TextDirection.rtl);
        await tester.pump();
        performTap(tester, refreshActionNode(tester), requireOffered: false);
        await tester.pump();
        await harness.unmount();

        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });

  group('Refresh semantics layer during build and layout', () {
    for (final bool beforeSuper in <bool>[true, false]) {
      testWidgets(
        'a header that resets the status from initState '
        '${beforeSuper ? 'before' : 'after'} super.initState throws nothing '
        'and brings the action back after the frame',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(tester);
          final int Function() notificationsDuringFrame =
              _countNotificationsDuringFrame(harness.controller.headerMode!);
          await _startRefresh(harness);

          await harness.rebuild(
            header: _ResettingHeader(beforeSuper: beforeSuper),
          );

          expect(notificationsDuringFrame(), greaterThan(0),
              reason: 'the header must notify while it is laid out, '
                  'otherwise this test proves nothing');
          await _expectResetHandledAfterFrame(tester, harness);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'turning pull-down off and on while refreshing throws nothing',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        await _startRefresh(harness);

        await harness.rebuild(enablePullDown: false);
        await tester.pump();
        await harness.rebuild(enablePullDown: true);

        await _expectResetHandledAfterFrame(tester, harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'switching the header type while refreshing throws nothing',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        await _startRefresh(harness);

        await harness.rebuild(header: const MaterialHeader());

        await _expectResetHandledAfterFrame(tester, harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a new key on the refresher with the same controller throws nothing',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          refresherKey: const ValueKey<int>(1),
        );
        await _startRefresh(harness);

        await harness.rebuild(refresherKey: const ValueKey<int>(2));

        await _expectResetHandledAfterFrame(tester, harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'returning to a tab that was not kept alive throws nothing',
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
                    onRefresh: () {},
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
        controller.requestRefresh(needMove: false);
        await tester.pump();
        expect(controller.headerStatus, RefreshStatus.refreshing);

        tabs.animateTo(1);
        await pumpFor(tester, const Duration(milliseconds: 500));
        tabs.animateTo(0);
        await pumpFor(tester, const Duration(milliseconds: 500));

        expect(tester.takeException(), isNull);
        expect(controller.headerStatus, RefreshStatus.idle);
        await tester.pump();
        expect(_offersRefresh(tester), isTrue);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'with both flags off the resetting header throws nothing and adds no '
      'node',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          configuration: _flags(action: false, announce: false),
        );
        await _startRefresh(harness);

        await harness.rebuild(
          header: const _ResettingHeader(beforeSuper: true),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expect(
          allSemanticsNodes(tester).where(
              (SemanticsNode node) => customActionLabels(node).isNotEmpty),
          isEmpty,
        );
      },
      variant: bothPlatforms,
    );
  });

  group('RefreshConfiguration semantics flags', () {
    testWidgets(
      'default to true and are inherited and overridden by copyAncestor',
      (WidgetTester tester) async {
        late RefreshConfiguration inherited;
        late RefreshConfiguration overridden;
        await tester.pumpWidget(
          RefreshConfiguration(
            child: Builder(
              builder: (BuildContext context) {
                inherited = RefreshConfiguration.copyAncestor(
                  context: context,
                  child: const SizedBox(),
                );
                overridden = RefreshConfiguration.copyAncestor(
                  context: context,
                  enableSemanticsRefreshAction: false,
                  enableSemanticsAnnouncements: false,
                  child: const SizedBox(),
                );
                return const SizedBox();
              },
            ),
          ),
        );

        const RefreshConfiguration defaults =
            RefreshConfiguration(child: SizedBox());
        expect(defaults.enableSemanticsRefreshAction, isTrue);
        expect(defaults.enableSemanticsAnnouncements, isTrue);
        expect(inherited.enableSemanticsRefreshAction, isTrue);
        expect(inherited.enableSemanticsAnnouncements, isTrue);
        expect(overridden.enableSemanticsRefreshAction, isFalse);
        expect(overridden.enableSemanticsAnnouncements, isFalse);
      },
    );

    testWidgets(
      'copyAncestor without the flags keeps an ancestor that turned them off',
      (WidgetTester tester) async {
        late RefreshConfiguration inherited;
        await tester.pumpWidget(
          RefreshConfiguration(
            enableSemanticsRefreshAction: false,
            enableSemanticsAnnouncements: false,
            child: Builder(
              builder: (BuildContext context) {
                inherited = RefreshConfiguration.copyAncestor(
                  context: context,
                  headerTriggerDistance: 100,
                  child: const SizedBox(),
                );
                return const SizedBox();
              },
            ),
          ),
        );

        expect(inherited.enableSemanticsRefreshAction, isFalse);
        expect(inherited.enableSemanticsAnnouncements, isFalse);
        expect(inherited.headerTriggerDistance, 100);
      },
    );

    test('a change of either flag notifies dependents', () {
      const RefreshConfiguration base = RefreshConfiguration(child: SizedBox());
      expect(
        const RefreshConfiguration(child: SizedBox()).updateShouldNotify(base),
        isFalse,
      );
      expect(
        const RefreshConfiguration(
          enableSemanticsRefreshAction: false,
          child: SizedBox(),
        ).updateShouldNotify(base),
        isTrue,
      );
      expect(
        const RefreshConfiguration(
          enableSemanticsAnnouncements: false,
          child: SizedBox(),
        ).updateShouldNotify(base),
        isTrue,
      );
    });

    testWidgets(
      'turning the action off removes it from a refresher below',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          configuration: _flags(action: true, announce: true),
        );
        expect(_offersRefresh(tester), isTrue);

        await harness.rebuild(
          configuration: _flags(action: false, announce: true),
        );

        expect(_offersRefresh(tester), isFalse);
        expect(refreshActionNode(tester), semanticsWith(hasTapAction: false));
      },
      variant: bothPlatforms,
    );
  });
}

Future<void> _startRefresh(RefreshHarness harness) async {
  harness.controller.requestRefresh(needMove: false);
  await harness.tester.pump();
  await harness.tester.pump(kFrame);
  expect(harness.headerStatus, RefreshStatus.refreshing,
      reason: harness.describe());
}
