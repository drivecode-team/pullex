import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// The physics type is not exported by the barrel; the live position's physics
// is the only way to observe a spring change.
import 'package:pullex/src/internal/refresh_physics.dart';

import '../helpers/helpers.dart';

// A RefreshConfiguration that changes above a mounted PullexRefresh reaches it
// only through the inherited-widget notification when the subtree below the
// configuration is not rebuilt, as with a configuration above MaterialApp.

const Widget _child = SizedBox.shrink();

const SpringDescription _stiffSpring =
    SpringDescription(mass: 1, stiffness: 400, damping: 30);

Widget _firstHeader() => const BaseHeader(idleText: 'first header');

Widget _secondHeader() => const BaseHeader(idleText: 'second header');

Widget _firstFooter() => const BaseFooter(idleText: 'first footer');

Widget _secondFooter() => const BaseFooter(idleText: 'second footer');

bool _followAlways(LoadStatus? status) => true;

Widget _defaults(Widget child) => RefreshConfiguration(child: child);

// Rebuilds only the configuration: the child keeps its identity, so nothing
// below is rebuilt unless the configuration notifies its dependents.
class _ConfigurationHost extends StatefulWidget {
  const _ConfigurationHost({
    super.key,
    required this.initial,
    required this.child,
  });

  final ConfigurationWrapper initial;
  final Widget child;

  @override
  State<_ConfigurationHost> createState() => _ConfigurationHostState();
}

class _ConfigurationHostState extends State<_ConfigurationHost> {
  late ConfigurationWrapper _configuration = widget.initial;

  void configure(ConfigurationWrapper configuration) {
    setState(() {
      _configuration = configuration;
    });
  }

  @override
  Widget build(BuildContext context) => _configuration(widget.child);
}

class _LiveRefresher {
  _LiveRefresher(this.harness, this._host);

  final RefreshHarness harness;
  final GlobalKey<_ConfigurationHostState> _host;

  WidgetTester get tester => harness.tester;

  Future<void> reconfigure(ConfigurationWrapper configuration) async {
    _host.currentState!.configure(configuration);
    await tester.pump();
  }
}

Future<_LiveRefresher> _pumpLive(
  WidgetTester tester, {
  ConfigurationWrapper initial = _defaults,
  bool enablePullUp = false,
  int itemCount = 30,
}) async {
  final GlobalKey<_ConfigurationHostState> host =
      GlobalKey<_ConfigurationHostState>();
  final RefreshHarness harness = await pumpRefresher(
    tester,
    enablePullUp: enablePullUp,
    itemCount: itemCount,
    configuration: (Widget child) =>
        _ConfigurationHost(key: host, initial: initial, child: child),
  );
  return _LiveRefresher(harness, host);
}

// Ends a fling that reaches the end of the list only in its ballistic phase.
Future<void> _flingPastEndAfterShortDrag(RefreshHarness harness) async {
  final WidgetTester tester = harness.tester;
  await tester.fling(harness.scrollable, const Offset(0, -100), 5000);
  await pumpUntil(
    tester,
    () =>
        !harness.position.outOfRange &&
        !harness.position.isScrollingNotifier.value,
    reason: 'the list did not come to rest',
    harness: harness,
  );
}

void main() {
  group('RefreshConfiguration.updateShouldNotify', () {
    test('reports a change of every field the indicators and physics read', () {
      const RefreshConfiguration defaults = RefreshConfiguration(child: _child);
      final Map<String, RefreshConfiguration> changes =
          <String, RefreshConfiguration>{
        'springDescription': const RefreshConfiguration(
            springDescription: _stiffSpring, child: _child),
        'enableBallisticLoad': const RefreshConfiguration(
            enableBallisticLoad: false, child: _child),
        'enableLoadingWhenNoData': const RefreshConfiguration(
            enableLoadingWhenNoData: true, child: _child),
        'shouldFooterFollowWhenNotFull': const RefreshConfiguration(
            shouldFooterFollowWhenNotFull: _followAlways, child: _child),
        'headerBuilder': const RefreshConfiguration(
            headerBuilder: _firstHeader, child: _child),
        'footerBuilder': const RefreshConfiguration(
            footerBuilder: _firstFooter, child: _child),
      };

      changes.forEach((String field, RefreshConfiguration changed) {
        expect(changed.updateShouldNotify(defaults), isTrue, reason: field);
        expect(defaults.updateShouldNotify(changed), isTrue,
            reason: '$field, reversed');
      });
    });

    test('compares builders and callbacks by identity', () {
      const RefreshConfiguration torn = RefreshConfiguration(
        headerBuilder: _firstHeader,
        footerBuilder: _firstFooter,
        shouldFooterFollowWhenNotFull: _followAlways,
        child: _child,
      );
      const RefreshConfiguration sameTearOffs = RefreshConfiguration(
        headerBuilder: _firstHeader,
        footerBuilder: _firstFooter,
        shouldFooterFollowWhenNotFull: _followAlways,
        child: _child,
      );
      final RefreshConfiguration newClosures = RefreshConfiguration(
        headerBuilder: () => _firstHeader(),
        footerBuilder: _firstFooter,
        shouldFooterFollowWhenNotFull: _followAlways,
        child: _child,
      );

      expect(sameTearOffs.updateShouldNotify(torn), isFalse);
      expect(newClosures.updateShouldNotify(torn), isTrue);
    });
  });

  group('changing RefreshConfiguration above a mounted PullexRefresh', () {
    testWidgets(
      'switching enableLoadingWhenNoData on allows loading again from noMore',
      (WidgetTester tester) async {
        final _LiveRefresher live = await _pumpLive(tester, enablePullUp: true);
        final RefreshHarness harness = live.harness;
        await flingToEnd(tester);
        await completeLoad(harness, to: LoadStatus.noMore);

        await live.reconfigure((Widget child) => RefreshConfiguration(
              enableLoadingWhenNoData: true,
              child: child,
            ));
        await pull(tester, 300);
        await pumpFor(tester, const Duration(seconds: 1));
        await flingToEnd(tester);

        expect(harness.footerStatus, LoadStatus.loading,
            reason: harness.describe());
        expect(harness.loadCalls, 2);
        await completeLoad(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'switching enableBallisticLoad off stops a fling from loading',
      (WidgetTester tester) async {
        final _LiveRefresher live = await _pumpLive(tester, enablePullUp: true);
        final RefreshHarness harness = live.harness;

        await live.reconfigure((Widget child) => RefreshConfiguration(
              enableBallisticLoad: false,
              child: child,
            ));
        await _flingPastEndAfterShortDrag(harness);

        expect(
          harness.position.pixels,
          harness.position.maxScrollExtent,
          reason: 'the fling must reach the end for this test',
        );
        expect(harness.footerStatus, LoadStatus.idle,
            reason: harness.describe());
        expect(harness.loadCalls, 0);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'setting shouldFooterFollowWhenNotFull moves the footer of a short list '
      'to the end of the content',
      (WidgetTester tester) async {
        // Five 50 px items end at 250 px on the 800 px surface.
        final _LiveRefresher live =
            await _pumpLive(tester, enablePullUp: true, itemCount: 5);
        expect(footerRect(tester).top, 800);

        await live.reconfigure((Widget child) => RefreshConfiguration(
              shouldFooterFollowWhenNotFull: _followAlways,
              child: child,
            ));

        expect(footerRect(tester).top, 250);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a new headerBuilder replaces the header of a refresher without one',
      (WidgetTester tester) async {
        final _LiveRefresher live = await _pumpLive(
          tester,
          initial: (Widget child) => RefreshConfiguration(
            headerBuilder: _firstHeader,
            child: child,
          ),
        );
        expect(headerText(tester), 'first header');

        await live.reconfigure((Widget child) => RefreshConfiguration(
              headerBuilder: _secondHeader,
              child: child,
            ));

        expect(headerText(tester), 'second header');
      },
    );

    testWidgets(
      'a new footerBuilder replaces the footer of a refresher without one',
      (WidgetTester tester) async {
        final _LiveRefresher live = await _pumpLive(
          tester,
          enablePullUp: true,
          initial: (Widget child) => RefreshConfiguration(
            footerBuilder: _firstFooter,
            child: child,
          ),
        );
        expect(footerText(tester), 'first footer');

        await live.reconfigure((Widget child) => RefreshConfiguration(
              footerBuilder: _secondFooter,
              child: child,
            ));

        expect(footerText(tester), 'second footer');
      },
    );

    testWidgets(
      'a new springDescription reaches the live scroll position',
      (WidgetTester tester) async {
        final _LiveRefresher live = await _pumpLive(tester);

        await live.reconfigure((Widget child) => RefreshConfiguration(
              springDescription: _stiffSpring,
              child: child,
            ));

        expect(
          live.harness.position.physics,
          isA<RefreshPhysics>().having(
            (RefreshPhysics physics) => physics.springDescription,
            'springDescription',
            same(_stiffSpring),
          ),
        );
      },
      variant: bothPlatforms,
    );
  });

  // Inline builder closures differ on every build, so each rebuild of the
  // configuration now notifies the refresher; that must not reset anything.
  group('rebuilding RefreshConfiguration with new builder closures', () {
    late int headerBuilds;
    late int footerBuilds;

    setUp(() {
      headerBuilds = 0;
      footerBuilds = 0;
    });

    Widget inlineBuilders(Widget child) => RefreshConfiguration(
          headerBuilder: () {
            headerBuilds++;
            return const BaseHeader();
          },
          footerBuilder: () {
            footerBuilds++;
            return const BaseFooter();
          },
          child: child,
        );

    testWidgets(
      'keeps a running refresh, its header state and a single onRefresh call',
      (WidgetTester tester) async {
        final _LiveRefresher live =
            await _pumpLive(tester, initial: inlineBuilders);
        final RefreshHarness harness = live.harness;
        await pull(tester, kPullToRefresh);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        final State<StatefulWidget> header = tester.state(findHeader());
        final int buildsBefore = headerBuilds;

        await live.reconfigure(inlineBuilders);
        await live.reconfigure(inlineBuilders);
        await pumpFor(tester, const Duration(milliseconds: 300));

        expect(headerBuilds, greaterThan(buildsBefore),
            reason: 'the refresher must have been notified');
        expect(tester.state(findHeader()), same(header));
        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(visibleHeaderExtent(tester), greaterThan(0));
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.canRefresh,
          RefreshStatus.refreshing,
          RefreshStatus.completed,
          RefreshStatus.idle,
        ]);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'keeps a pull past the trigger armed, so the release refreshes once',
      (WidgetTester tester) async {
        final _LiveRefresher live =
            await _pumpLive(tester, initial: inlineBuilders);
        final RefreshHarness harness = live.harness;
        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        expect(harness.headerStatus, RefreshStatus.canRefresh);
        final int buildsBefore = headerBuilds;

        await live.reconfigure(inlineBuilders);

        expect(headerBuilds, greaterThan(buildsBefore),
            reason: 'the refresher must have been notified');
        expect(harness.headerStatus, RefreshStatus.canRefresh);
        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'keeps a running load, its footer state and a single onLoading call',
      (WidgetTester tester) async {
        final _LiveRefresher live = await _pumpLive(
          tester,
          enablePullUp: true,
          initial: inlineBuilders,
        );
        final RefreshHarness harness = live.harness;
        await flingToEnd(tester);
        expect(harness.footerStatus, LoadStatus.loading);
        final State<StatefulWidget> footer = tester.state(findFooter());
        final int buildsBefore = footerBuilds;

        await live.reconfigure(inlineBuilders);
        await live.reconfigure(inlineBuilders);
        await pumpFor(tester, const Duration(milliseconds: 300));

        expect(footerBuilds, greaterThan(buildsBefore),
            reason: 'the refresher must have been notified');
        expect(tester.state(findFooter()), same(footer));
        expect(harness.footerStatus, LoadStatus.loading);
        expect(harness.loadCalls, 1);
        await completeLoad(harness);
        harness.expectFooterLog(<LoadStatus>[
          LoadStatus.canLoading,
          LoadStatus.loading,
          LoadStatus.idle,
        ]);
      },
      variant: bothPlatforms,
    );
  });
}
