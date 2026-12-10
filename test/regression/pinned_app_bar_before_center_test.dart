import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// PullexRefresh.builder hands the physics over as a RefreshPhysics, a type the
// barrel does not export.
import 'package:pullex/src/internal/refresh_physics.dart';

import '../helpers/helpers.dart';

// In a CustomScrollView with a center, the slivers before the center grow in
// reverse, so a pinned app bar there sits at the far end of the older items,
// not at the top of the viewport. RefreshPhysics must not take a header next
// to it for one that shows at offset 0: on clamping physics (Android, Windows,
// Linux) a fling towards the older items would stop at 0, and the next one
// could exceed the viewport's layout cycles.

const Key _center = ValueKey<String>('center');

const double _kStartOffset = 500;

const double _kOlderItemsExtent = 60 * 50;

Widget _pinnedAppBar() {
  return const SliverAppBar(
    pinned: true,
    expandedHeight: 200,
    title: Text('Chat'),
  );
}

Widget _items(String name, {required int count, Key? key}) {
  return SliverFixedExtentList(
    key: key,
    itemExtent: 50,
    delegate: SliverChildBuilderDelegate(
      (BuildContext context, int index) => Text('$name $index'),
      childCount: count,
    ),
  );
}

// Each layout with the header, or with an empty sliver in its place.
final Map<String, List<Widget> Function({required bool withHeader})> _layouts =
    <String, List<Widget> Function({required bool withHeader})>{
  'the header and older items before the center': ({
    required bool withHeader,
  }) =>
      <Widget>[
        _pinnedAppBar(),
        if (withHeader) const BaseHeader(),
        _items('older', count: 60),
        _items('newer', count: 40, key: _center),
      ],
  'the header before the center and no older items': ({
    required bool withHeader,
  }) =>
      <Widget>[
        _pinnedAppBar(),
        if (withHeader) const BaseHeader(),
        _items('newer', count: 40, key: _center),
      ],
  'the header as the center': ({required bool withHeader}) => <Widget>[
        _pinnedAppBar(),
        if (withHeader)
          const BaseHeader(key: _center)
        else
          const SliverToBoxAdapter(key: _center),
        _items('newer', count: 40),
      ],
};

Future<void> _pumpRefresher(
  WidgetTester tester,
  List<Widget> slivers, {
  bool reverse = false,
}) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    builder: (BuildContext context, RefreshPhysics physics) {
      return CustomScrollView(
        physics: physics,
        reverse: reverse,
        center: _center,
        slivers: slivers,
      );
    },
  );
  expect(harness.headerStatus, RefreshStatus.idle);
}

Future<void> _pumpWithoutRefresher(
  WidgetTester tester,
  List<Widget> slivers, {
  bool reverse = false,
}) {
  tester.view.physicalSize = kDefaultSurfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: CustomScrollView(
          reverse: reverse,
          center: _center,
          slivers: slivers,
        ),
      ),
    ),
  );
}

ScrollPosition _position(WidgetTester tester) {
  return tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        ),
      )
      .position;
}

Future<void> _flingTowardsOlderItems(
  WidgetTester tester, {
  bool reverse = false,
}) async {
  await tester.fling(
    find.byType(CustomScrollView),
    towardsHeader(200, reverse: reverse),
    4000,
  );
  await pumpFor(tester, const Duration(seconds: 3));
}

Future<double> _offsetAfterFling(
  WidgetTester tester, {
  bool reverse = false,
}) async {
  _position(tester).jumpTo(_kStartOffset);
  await tester.pump();
  await _flingTowardsOlderItems(tester, reverse: reverse);
  return _position(tester).pixels;
}

void main() {
  group('a pinned SliverAppBar before the center of a CustomScrollView', () {
    _layouts.forEach((
      String name,
      List<Widget> Function({required bool withHeader}) slivers,
    ) {
      for (final bool reverse in <bool>[false, true]) {
        testWidgets(
          'with $name${reverse ? ', reversed' : ''}, a fling towards the '
          'older items passes offset 0 and ends where it does without a '
          'refresher',
          (WidgetTester tester) async {
            await _pumpWithoutRefresher(
              tester,
              slivers(withHeader: false),
              reverse: reverse,
            );
            final double expected =
                await _offsetAfterFling(tester, reverse: reverse);
            expect(expected, lessThan(0));

            await _pumpRefresher(
              tester,
              slivers(withHeader: true),
              reverse: reverse,
            );
            final double actual =
                await _offsetAfterFling(tester, reverse: reverse);

            expect(actual, moreOrLessEquals(expected, epsilon: 0.01));
            expect(tester.takeException(), isNull);
          },
          variant: mobileAndDesktopPlatforms,
        );
      }
    });

    testWidgets(
      'flinging on through the older items reaches the far end without a '
      'framework error',
      (WidgetTester tester) async {
        await _pumpRefresher(
          tester,
          _layouts['the header and older items before the center']!(
            withHeader: true,
          ),
        );
        final ScrollPosition position = _position(tester);
        position.jumpTo(_kStartOffset);
        await tester.pump();

        for (int fling = 1; fling <= 3; fling++) {
          await _flingTowardsOlderItems(tester);
          expect(tester.takeException(), isNull, reason: 'after fling $fling');
        }

        expect(position.pixels, position.minScrollExtent);
        expect(position.pixels, lessThan(-_kOlderItemsExtent));
      },
      variant: mobileAndDesktopPlatforms,
    );
  });
}
