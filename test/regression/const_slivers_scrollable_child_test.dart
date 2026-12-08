import 'package:flutter/rendering.dart' show ViewportOffset;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A Scrollable child keeps its own viewportBuilder. PullexRefresh must add
// the header and footer without mutating a const slivers list, without
// assuming a Viewport, and with the same header condition as other children.

const List<Widget> _constSlivers = <Widget>[
  SliverToBoxAdapter(child: SizedBox(height: 2000, child: Text('content'))),
];

List<Widget> _growableSlivers() => <Widget>[
      const SliverToBoxAdapter(
        child: SizedBox(height: 2000, child: Text('content')),
      ),
    ];

Widget _scrollable(Widget Function(ViewportOffset offset) viewport) {
  return Scrollable(
    viewportBuilder: (BuildContext context, ViewportOffset offset) =>
        viewport(offset),
  );
}

void main() {
  group('a Scrollable child with its own viewport', () {
    testWidgets(
      'a Scrollable child whose viewport has a const slivers list builds and '
      'refreshes',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          child: _scrollable(
            (ViewportOffset offset) =>
                Viewport(offset: offset, slivers: _constSlivers),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(findHeader(), findsOneWidget);
        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        expect(harness.headerStatus, RefreshStatus.canRefresh,
            reason: harness.describe());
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
      'a Scrollable child whose viewport has a const slivers list gets a '
      'footer',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
          child: _scrollable(
            (ViewportOffset offset) =>
                Viewport(offset: offset, slivers: _constSlivers),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(findHeader(), findsOneWidget);
        expect(findFooter(), findsOneWidget);
      },
    );

    testWidgets(
      'a Scrollable child with a ShrinkWrappingViewport builds',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          header: const BaseHeader(),
          child: _scrollable(
            (ViewportOffset offset) => ShrinkWrappingViewport(
              offset: offset,
              slivers: _growableSlivers(),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(findHeader(), findsOneWidget);
        expect(find.text('content'), findsOneWidget);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a Scrollable child with a ShrinkWrappingViewport and a footer builds',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
          child: _scrollable(
            (ViewportOffset offset) => ShrinkWrappingViewport(
              offset: offset,
              slivers: _growableSlivers(),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(findFooter(), findsOneWidget);
      },
    );

    testWidgets(
      'a Scrollable child with enableTwoLevel and no pull-down gets a header',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          header: const BaseHeader(),
          enablePullDown: false,
          enableTwoLevel: true,
          child: _scrollable(
            (ViewportOffset offset) =>
                Viewport(offset: offset, slivers: _growableSlivers()),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(findHeader(), findsOneWidget);
      },
    );

    testWidgets(
      'a Scrollable child with a growable slivers list gets the header and '
      'footer inserted',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
          child: _scrollable(
            (ViewportOffset offset) =>
                Viewport(offset: offset, slivers: _growableSlivers()),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(findHeader(), findsOneWidget);
        expect(findFooter(), findsOneWidget);
      },
    );

    testWidgets(
      'a Scrollable child with a ShrinkWrappingViewport and a const slivers '
      'list gets the header and footer',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
          child: _scrollable(
            (ViewportOffset offset) => ShrinkWrappingViewport(
              offset: offset,
              slivers: _constSlivers,
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(findHeader(), findsOneWidget);
        expect(findFooter(), findsOneWidget);
        expect(find.text('content'), findsOneWidget);
        expect(_constSlivers, hasLength(1));
      },
    );

    testWidgets(
      'a Scrollable child whose viewportBuilder returns neither a Viewport '
      'nor a ShrinkWrappingViewport asserts in debug',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          header: const BaseHeader(),
          child: _scrollable(
            (ViewportOffset offset) => KeyedSubtree(
              child: Viewport(offset: offset, slivers: _growableSlivers()),
            ),
          ),
        );

        final Object? error = tester.takeException();
        expect(error, isA<AssertionError>());
        expect(error.toString(), contains('got KeyedSubtree'));
      },
    );
  });
}
