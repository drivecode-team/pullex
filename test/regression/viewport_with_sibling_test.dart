import 'package:flutter/rendering.dart' show ViewportOffset;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// PullexRefresh.builder hands the physics over as a RefreshPhysics, a type the
// barrel does not export.
import 'package:pullex/src/internal/refresh_physics.dart';

import '../helpers/helpers.dart';

// RefreshPhysics looks up the viewport below the Scrollable to tell whether a
// header or footer can be pulled. A scroll view may lay its viewport out next
// to other widgets, and a sibling after the viewport must not hide it.

/// A scroll view that paints an overlay above its viewport, a sibling laid
/// out after the viewport.
class _OverlaidScrollView extends CustomScrollView {
  const _OverlaidScrollView({super.physics, super.slivers});

  @override
  Widget buildViewport(
    BuildContext context,
    ViewportOffset offset,
    AxisDirection axisDirection,
    List<Widget> slivers,
  ) {
    return Stack(
      children: <Widget>[
        super.buildViewport(context, offset, axisDirection, slivers),
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SizedBox(height: 8),
        ),
      ],
    );
  }
}

void main() {
  group('a scroll view with a widget after its viewport', () {
    testWidgets(
      'pulling past the trigger and releasing starts a refresh',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          builder: (BuildContext context, RefreshPhysics physics) {
            return _OverlaidScrollView(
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
  });
}
