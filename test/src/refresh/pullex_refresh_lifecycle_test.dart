import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../../helpers/indicator_visuals.dart' show kStatusFadeSettle;

/// Pulls past the trigger, releases and waits for `refreshing`.
Future<void> _startRefreshByPull(RefreshHarness harness) async {
  final TestGesture gesture = await slowPull(harness.tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh);
  await release(harness.tester, gesture);
  await pumpUntil(
    harness.tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    harness: harness,
  );
}

void main() {
  group('PullexRefresh lifecycle', () {
    group('dispose', () {
      testWidgets(
        'disposing PullexRefresh while refreshing does not throw',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());
          await _startRefreshByPull(harness);

          await harness.unmount();
          await pumpFor(tester, const Duration(seconds: 1));
          harness.controller.refreshCompleted();
          await pumpFor(tester, const Duration(seconds: 1));

          expect(tester.takeException(), isNull);
          expect(findRefresher(), findsNothing);
          expect(harness.refreshCalls, 1);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'disposing PullexRefresh while loading does not throw',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: const BaseFooter(),
            enablePullUp: true,
          );
          await flingToEnd(tester);
          expect(harness.footerStatus, LoadStatus.loading);

          await harness.unmount();
          await pumpFor(tester, const Duration(seconds: 1));
          harness.controller.loadComplete();
          await pumpFor(tester, const Duration(seconds: 1));

          expect(tester.takeException(), isNull);
          expect(findRefresher(), findsNothing);
          expect(harness.footerStatus, LoadStatus.idle);
          expect(harness.loadCalls, 1);
        },
        variant: bothPlatforms,
      );
    });

    group('re-creation', () {
      testWidgets(
        'a header re-created for the same controller inside TabBarView '
        'starts idle',
        (WidgetTester tester) async {
          final RefreshController controller = RefreshController();
          addTearDown(controller.dispose);
          int refreshCalls = 0;
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: const <LocalizationsDelegate<Object>>[
                PullexLocalizations.delegate,
                DefaultMaterialLocalizations.delegate,
              ],
              home: DefaultTabController(
                length: 2,
                child: Scaffold(
                  body: TabBarView(
                    children: <Widget>[
                      PullexRefresh(
                        controller: controller,
                        header: const BaseHeader(),
                        onRefresh: () => refreshCalls++,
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
          );
          final TabController tabs =
              DefaultTabController.of(tester.element(find.byType(TabBarView)));
          final TestGesture gesture = await slowPull(tester, kPullToRefresh);
          await release(tester, gesture);
          await pumpUntil(
            tester,
            () => controller.headerStatus == RefreshStatus.refreshing,
          );
          controller.refreshCompleted();
          await tester.pump();
          expect(controller.headerStatus, RefreshStatus.completed);

          tabs.index = 1;
          await pumpFor(tester, const Duration(seconds: 1));
          expect(findRefresher(), findsNothing);
          expect(controller.headerStatus, RefreshStatus.completed);

          tabs.index = 0;
          await pumpFor(tester, const Duration(seconds: 1));

          expect(findRefresher(), findsOneWidget);
          expect(controller.headerStatus, RefreshStatus.idle);
          expect(headerText(tester), 'Pull down to refresh');
          expect(refreshCalls, 1);
          expect(tester.takeException(), isNull);
        },
        variant: bothPlatforms,
      );
    });

    group('rebuild', () {
      testWidgets(
        'rebuilding the parent with a new header instance keeps the current '
        'status',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());
          await _startRefreshByPull(harness);
          harness.clearLogs();

          await harness.rebuild(
            header: const BaseHeader(refreshingText: 'Still refreshing'),
          );
          await tester.pump();
          await tester.pump(kStatusFadeSettle);

          expect(harness.headerStatus, RefreshStatus.refreshing);
          expect(headerText(tester), 'Still refreshing');
          harness.expectHeaderLog(<RefreshStatus>[]);
          expect(harness.refreshCalls, 1);
          await completeRefresh(harness);
          expect(harness.refreshCalls, 1);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'toggling enablePullUp and enablePullDown at runtime adds and removes '
        'the indicators and updates physics',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: const BaseFooter(),
          );
          expect(findHeader(), findsOneWidget);
          expect(findFooter(), findsNothing);

          await harness.rebuild(enablePullUp: true);
          expect(findFooter(), findsOneWidget);
          await flingToEnd(tester);
          expect(harness.footerStatus, LoadStatus.loading);
          await completeLoad(harness);
          harness.position.jumpTo(0);
          await tester.pump();

          await harness.rebuild(enablePullDown: false);
          expect(findHeader(), findsNothing);
          final TestGesture gesture = await slowPull(tester, kPullToRefresh);
          if (defaultTargetPlatform == TargetPlatform.android) {
            expect(harness.position.pixels, 0);
          } else {
            expect(harness.position.pixels, lessThan(0));
          }
          await release(tester, gesture);
          await pumpFor(tester, const Duration(seconds: 1));
          expect(harness.headerStatus, RefreshStatus.idle);
          expect(harness.refreshCalls, 0);

          await harness.rebuild(enablePullDown: true, enablePullUp: false);
          expect(findHeader(), findsOneWidget);
          expect(findFooter(), findsNothing);
          final TestGesture again = await slowPull(tester, kPullToRefresh);
          expect(harness.headerStatus, RefreshStatus.canRefresh);
          await release(tester, again);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.refreshing,
            harness: harness,
          );
          await completeRefresh(harness);
          expect(harness.refreshCalls, 1);
          expect(harness.loadCalls, 1);
        },
        variant: bothPlatforms,
      );
    });
  });
}
