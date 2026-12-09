import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ViewportOffset;
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// PullexRefresh.builder hands the physics over as a RefreshPhysics, a type the
// barrel does not export.
import 'package:pullex/src/internal/refresh_physics.dart';

import '../../helpers/helpers.dart';

/// The slivers of the refresher's own viewport.
List<Widget> _viewportSlivers(WidgetTester tester) {
  return tester
      .widget<Viewport>(
        find
            .descendant(of: findRefresher(), matching: find.byType(Viewport))
            .first,
      )
      .children;
}

/// Pulls past the trigger, releases and completes the refresh.
Future<void> _refreshByPull(RefreshHarness harness) async {
  final WidgetTester tester = harness.tester;
  final TestGesture gesture = await slowPull(tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh);
  await release(tester, gesture);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    harness: harness,
  );
  await completeRefresh(harness);
}

void main() {
  group('PullexRefresh', () {
    group('default indicators', () {
      testWidgets(
        'the default header is BaseHeader on iOS and MaterialHeader on '
        'Android',
        (WidgetTester tester) async {
          await pumpRefresher(tester, enablePullUp: true);

          final Widget header = tester.widget(findHeader());
          if (defaultTargetPlatform == TargetPlatform.iOS) {
            expect(header, isA<BaseHeader>());
          } else {
            expect(header, isA<MaterialHeader>());
          }
          expect(tester.widget(findFooter()), isA<BaseFooter>());
        },
        variant: bothPlatforms,
      );
    });

    group('child kinds', () {
      testWidgets(
        'a CustomScrollView child keeps its slivers with the header first and '
        'the footer last',
        (WidgetTester tester) async {
          const Widget first = SliverToBoxAdapter(
            key: ValueKey<String>('first'),
            child: SizedBox(height: 100),
          );
          final Widget list = SliverFixedExtentList(
            key: const ValueKey<String>('list'),
            itemExtent: 50,
            delegate: SliverChildBuilderDelegate(
              (BuildContext context, int index) => Text('item $index'),
              childCount: 30,
            ),
          );
          const Widget last = SliverToBoxAdapter(
            key: ValueKey<String>('last'),
            child: SizedBox(height: 100),
          );
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: const BaseFooter(),
            enablePullUp: true,
            child: CustomScrollView(slivers: <Widget>[first, list, last]),
          );

          final List<Widget> slivers = _viewportSlivers(tester);
          expect(slivers, hasLength(5));
          expect(slivers.first, isA<BaseHeader>());
          expect(slivers[1], same(first));
          expect(slivers[2], same(list));
          expect(slivers[3], same(last));
          expect(slivers.last, isA<BaseFooter>());
          await _refreshByPull(harness);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'a BoxScrollView padding is kept as a SliverPadding',
        (WidgetTester tester) async {
          const EdgeInsets padding = EdgeInsets.fromLTRB(8, 12, 16, 20);
          await pumpRefresher(
            tester,
            header: const BaseHeader(),
            child: ListView.builder(
              padding: padding,
              itemCount: 30,
              itemExtent: 50,
              itemBuilder: (BuildContext context, int index) =>
                  Text('item $index'),
            ),
          );

          final List<Widget> slivers = _viewportSlivers(tester);
          expect(slivers, hasLength(2));
          expect(
            slivers[1],
            isA<SliverPadding>().having(
              (SliverPadding sliver) => sliver.padding,
              'padding',
              padding,
            ),
          );
          expect(tester.getTopLeft(find.text('item 0')), const Offset(8, 12));
        },
      );

      testWidgets(
        'a non-scrollable child is wrapped and can be refreshed',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            child: const Center(child: Text('No items')),
          );

          expect(_viewportSlivers(tester), hasLength(2));
          expect(find.text('No items'), findsOneWidget);
          expect(tester.getCenter(find.text('No items')).dy, 400);

          await _refreshByPull(harness);
          expect(harness.refreshCalls, 1);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'a Scrollable child with a growable slivers list gets the header and '
        'footer inserted',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: const BaseFooter(),
            enablePullUp: true,
            child: Scrollable(
              viewportBuilder: (BuildContext context, ViewportOffset offset) {
                return Viewport(
                  offset: offset,
                  slivers: <Widget>[
                    SliverFixedExtentList(
                      itemExtent: 50,
                      delegate: SliverChildBuilderDelegate(
                        (BuildContext context, int index) =>
                            Text('item $index'),
                        childCount: 30,
                      ),
                    ),
                  ],
                );
              },
            ),
          );

          final List<Widget> slivers = _viewportSlivers(tester);
          expect(slivers, hasLength(3));
          expect(slivers.first, isA<BaseHeader>());
          expect(slivers[1], isA<SliverFixedExtentList>());
          expect(slivers.last, isA<BaseFooter>());

          await _refreshByPull(harness);
          await flingToEnd(tester);
          expect(harness.footerStatus, LoadStatus.loading);
          expect(harness.loadCalls, 1);
          await completeLoad(harness);
        },
        variant: bothPlatforms,
      );
    });

    group('builder', () {
      testWidgets(
        'PullexRefresh.builder hands RefreshPhysics to a custom '
        'CustomScrollView and refresh works',
        (WidgetTester tester) async {
          final List<ScrollPhysics> handedPhysics = <ScrollPhysics>[];
          final RefreshHarness harness = await pumpRefresher(
            tester,
            builder: (BuildContext context, RefreshPhysics physics) {
              handedPhysics.add(physics);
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

          expect(handedPhysics, isNotEmpty);
          expect(handedPhysics.last, isA<RefreshPhysics>());
          expect(
            handedPhysics.last.parent,
            isA<AlwaysScrollableScrollPhysics>(),
          );
          await _refreshByPull(harness);
          expect(harness.refreshCalls, 1);
        },
        variant: bothPlatforms,
      );
    });

    group('of and ofState', () {
      testWidgets(
        'PullexRefresh.of and ofState find the nearest ancestor',
        (WidgetTester tester) async {
          final RefreshController inner = RefreshController();
          addTearDown(inner.dispose);
          late BuildContext innerContext;
          late BuildContext outsideContext;
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            configuration: (Widget child) => Builder(
              builder: (BuildContext context) {
                outsideContext = context;
                return child;
              },
            ),
            child: SizedBox(
              height: 400,
              child: PullexRefresh(
                controller: inner,
                header: const BaseHeader(),
                child: Builder(
                  builder: (BuildContext context) {
                    innerContext = context;
                    return const SizedBox(height: 200);
                  },
                ),
              ),
            ),
          );
          final Finder innerRefresher = find.byWidgetPredicate(
            (Widget widget) =>
                widget is PullexRefresh && identical(widget.controller, inner),
          );

          expect(PullexRefresh.of(innerContext)?.controller, same(inner));
          expect(
            PullexRefresh.ofState(innerContext),
            same(tester.state<PullexRefreshState>(innerRefresher)),
          );
          expect(
            PullexRefresh.of(tester.element(innerRefresher))?.controller,
            same(harness.controller),
          );
          expect(PullexRefresh.of(outsideContext), isNull);
          expect(PullexRefresh.ofState(outsideContext), isNull);
        },
      );
    });
  });
}
