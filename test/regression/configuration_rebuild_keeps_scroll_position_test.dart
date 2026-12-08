import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// The physics type is not exported by the barrel; the live position's physics
// is the only way to observe which configuration it was built from.
import 'package:pullex/src/internal/refresh_physics.dart';

import '../helpers/helpers.dart';

// A configuration that notifies its dependents without changing any physics
// field must not replace the ScrollPosition: a new position drops the user's
// scroll activity and makes every indicator resubscribe.

const SpringDescription _stiffSpring =
    SpringDescription(mass: 1, stiffness: 400, damping: 30);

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

  ScrollPosition get position =>
      tester.state<ScrollableState>(harness.scrollable).position;

  RefreshPhysics get physics => position.physics as RefreshPhysics;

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

void main() {
  group('rebuilding RefreshConfiguration above a mounted PullexRefresh', () {
    Widget inlineBuilders(Widget child) => RefreshConfiguration(
          headerBuilder: () => const BaseHeader(),
          footerBuilder: () => const BaseFooter(),
          child: child,
        );

    testWidgets(
      'with new builder closures and default physics fields keeps the '
      'scroll position',
      (WidgetTester tester) async {
        final _LiveRefresher live =
            await _pumpLive(tester, initial: inlineBuilders);
        final ScrollPosition before = live.position;

        await live.reconfigure(inlineBuilders);
        await live.reconfigure(inlineBuilders);

        expect(live.position, same(before));
      },
      variant: bothPlatforms,
    );

    // Physics that read the configuration through the Scrollable's context
    // must not subscribe it: Scrollable replaces its position whenever one of
    // its dependencies notifies.
    testWidgets(
      'after a pull at the top keeps the scroll position',
      (WidgetTester tester) async {
        final _LiveRefresher live = await _pumpLive(tester);
        await pull(tester, kPullBelowTrigger);
        await pumpFor(tester, const Duration(seconds: 1));
        final ScrollPosition before = live.position;

        await live.reconfigure(inlineBuilders);

        expect(live.position, same(before));
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'after a pull on a list shorter than the viewport keeps the scroll '
      'position',
      (WidgetTester tester) async {
        final _LiveRefresher live =
            await _pumpLive(tester, enablePullUp: true, itemCount: 5);
        await pull(tester, kPullBelowTrigger);
        await pumpFor(tester, const Duration(seconds: 1));
        final ScrollPosition before = live.position;

        await live.reconfigure(inlineBuilders);

        expect(live.position, same(before));
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'with a new headerTriggerDistance keeps the scroll position',
      (WidgetTester tester) async {
        final _LiveRefresher live = await _pumpLive(tester);
        final ScrollPosition before = live.position;

        await live.reconfigure((Widget child) => RefreshConfiguration(
              headerTriggerDistance: 120,
              child: child,
            ));

        expect(live.position, same(before));
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'with an equal spring built on every rebuild keeps the scroll position',
      (WidgetTester tester) async {
        Widget inlineSpring(Widget child) => RefreshConfiguration(
              springDescription:
                  SpringDescription(mass: 1, stiffness: 400, damping: 30),
              child: child,
            );
        final _LiveRefresher live =
            await _pumpLive(tester, initial: inlineSpring);
        final ScrollPosition before = live.position;

        await live.reconfigure(inlineSpring);

        expect(live.position, same(before));
      },
      variant: bothPlatforms,
    );
  });

  group('changing a physics field of RefreshConfiguration', () {
    testWidgets(
      'springDescription reaches the live scroll physics',
      (WidgetTester tester) async {
        final _LiveRefresher live = await _pumpLive(tester);

        await live.reconfigure((Widget child) => RefreshConfiguration(
              springDescription: _stiffSpring,
              child: child,
            ));

        expect(live.physics.springDescription, same(_stiffSpring));
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'maxOverScrollExtent reaches the live scroll physics',
      (WidgetTester tester) async {
        final _LiveRefresher live = await _pumpLive(tester);

        await live.reconfigure((Widget child) => RefreshConfiguration(
              maxOverScrollExtent: 30,
              child: child,
            ));

        expect(live.physics.maxOverScrollExtent, 30);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'dragSpeedRatio reaches the live scroll physics',
      (WidgetTester tester) async {
        final _LiveRefresher live = await _pumpLive(tester);

        await live.reconfigure((Widget child) => RefreshConfiguration(
              dragSpeedRatio: 2,
              child: child,
            ));

        expect(live.physics.dragSpeedRatio, 2);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'back to the default keeps reaching the live scroll physics',
      (WidgetTester tester) async {
        final _LiveRefresher live = await _pumpLive(
          tester,
          initial: (Widget child) => RefreshConfiguration(
            maxOverScrollExtent: 30,
            child: child,
          ),
        );

        await live.reconfigure(_defaults);

        expect(
          live.physics.maxOverScrollExtent,
          defaultTargetPlatform == TargetPlatform.iOS ? double.infinity : 60,
        );
      },
      variant: bothPlatforms,
    );
  });
}
