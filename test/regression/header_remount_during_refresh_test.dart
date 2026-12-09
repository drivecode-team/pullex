import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A header mounted again for a controller that is refreshing resets the
// status to idle. That reset happens while the header is being built, so
// notifying listeners there made any listener that calls setState on an
// ancestor fail with "setState() called during build".

/// Mirrors the controller's header status in its own state, the way an app
/// shows a refresh status outside the refresher.
class _StatusMirror extends StatefulWidget {
  const _StatusMirror({required this.controller, required this.child});

  final RefreshController controller;
  final Widget child;

  @override
  State<_StatusMirror> createState() => _StatusMirrorState();
}

class _StatusMirrorState extends State<_StatusMirror> {
  RefreshNotifier<RefreshStatus>? _notifier;
  RefreshStatus? _status;

  @override
  void initState() {
    super.initState();
    _status = widget.controller.headerStatus;
    _notifier = widget.controller.headerMode;
    _notifier?.addListener(_mirror);
  }

  @override
  void dispose() {
    _notifier?.removeListener(_mirror);
    super.dispose();
  }

  void _mirror() {
    setState(() => _status = widget.controller.headerStatus);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text('mirror: $_status'),
        Expanded(child: widget.child),
      ],
    );
  }
}

RefreshController _ownedController() {
  final RefreshController controller = RefreshController();
  addTearDown(controller.dispose);
  return controller;
}

Future<void> _pullToRefreshing(
  WidgetTester tester,
  RefreshController controller,
) async {
  final TestGesture gesture = await slowPull(tester, kPullToRefresh);
  await release(tester, gesture);
  await pumpUntil(
    tester,
    () => controller.headerStatus == RefreshStatus.refreshing,
  );
}

// The remount must not throw, must end idle after its frame with the mirror
// told so, and the refresh still in flight must be able to complete.
Future<void> _expectIdleAndCompletable(
  WidgetTester tester,
  RefreshController controller,
) async {
  expect(tester.takeException(), isNull);
  await tester.pump();
  expect(controller.headerStatus, RefreshStatus.idle);
  expect(find.text('mirror: RefreshStatus.idle'), findsOneWidget);

  controller.refreshCompleted();
  await tester.pump();
  expect(find.text('mirror: RefreshStatus.completed'), findsOneWidget);
  await pumpFor(tester, const Duration(seconds: 2));

  expect(tester.takeException(), isNull);
  expect(controller.headerStatus, RefreshStatus.idle);
  expect(find.text('mirror: RefreshStatus.idle'), findsOneWidget);
}

void main() {
  group('A header mounted again while the controller is refreshing', () {
    testWidgets(
      'returning to a TabBarView tab without keepAlive notifies the reset '
      'to idle after the build',
      (WidgetTester tester) async {
        final RefreshController controller = _ownedController();
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: const <LocalizationsDelegate<Object>>[
              PullexLocalizations.delegate,
              DefaultMaterialLocalizations.delegate,
            ],
            home: DefaultTabController(
              length: 2,
              child: Scaffold(
                body: _StatusMirror(
                  controller: controller,
                  child: TabBarView(
                    children: <Widget>[
                      PullexRefresh(
                        controller: controller,
                        header: const BaseHeader(),
                        onRefresh: () {},
                        child: ListView.builder(
                          itemCount: 30,
                          itemExtent: 50,
                          itemBuilder: (BuildContext context, int index) =>
                              Text('item $index'),
                        ),
                      ),
                      const Center(child: Text('second tab')),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        final TabController tabs =
            DefaultTabController.of(tester.element(find.byType(TabBarView)));
        await _pullToRefreshing(tester, controller);

        tabs.index = 1;
        await pumpFor(tester, const Duration(seconds: 1));
        expect(findRefresher(), findsNothing);
        expect(controller.headerStatus, RefreshStatus.refreshing);

        tabs.index = 0;
        await pumpFor(tester, const Duration(seconds: 1));
        expect(findRefresher(), findsOneWidget);

        await _expectIdleAndCompletable(tester, controller);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'turning enablePullDown off and on notifies the reset to idle after '
      'the build',
      (WidgetTester tester) async {
        final RefreshController controller = _ownedController();
        Widget mirror(Widget child) =>
            _StatusMirror(controller: controller, child: child);
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: controller,
          header: const BaseHeader(),
          configuration: mirror,
        );
        await _pullToRefreshing(tester, controller);

        await harness.rebuild(enablePullDown: false, configuration: mirror);
        expect(findHeader(), findsNothing);
        await harness.rebuild(enablePullDown: true, configuration: mirror);
        expect(findHeader(), findsOneWidget);

        await _expectIdleAndCompletable(tester, controller);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'replacing the header with another header type notifies the reset to '
      'idle after the build',
      (WidgetTester tester) async {
        final RefreshController controller = _ownedController();
        Widget mirror(Widget child) =>
            _StatusMirror(controller: controller, child: child);
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: controller,
          header: const BaseHeader(),
          configuration: mirror,
        );
        await _pullToRefreshing(tester, controller);

        await harness.rebuild(
          header: const WaterDropHeader(),
          configuration: mirror,
        );
        expect(find.byType(WaterDropHeader), findsOneWidget);

        await _expectIdleAndCompletable(tester, controller);
      },
      variant: bothPlatforms,
    );
  });
}
