import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A screen reader scrolls a list by most of a viewport per action, which
// Flutter runs as a drag that starts, moves and ends in one call. Near the top
// that drag goes far past the edge, but the user asked to scroll: it must not
// refresh or open the second floor.

// Long enough for every header to get back out of view, however slowly.
const Duration _settle = Duration(seconds: 4);

// The scroll action that brings back the content before the visible part.
SemanticsAction _backAction(AxisDirection direction) {
  switch (direction) {
    case AxisDirection.down:
      return SemanticsAction.scrollDown;
    case AxisDirection.up:
      return SemanticsAction.scrollUp;
    case AxisDirection.right:
      return SemanticsAction.scrollRight;
    case AxisDirection.left:
      return SemanticsAction.scrollLeft;
  }
}

void _performScroll(WidgetTester tester, SemanticsAction action) {
  final List<SemanticsNode> nodes = <SemanticsNode>[
    for (final SemanticsNode node in allSemanticsNodes(tester))
      if (node.getSemanticsData().hasAction(action)) node,
  ];
  expect(nodes, hasLength(1), reason: 'Exactly one node must offer $action.');
  semanticsOwnerOf(tester).performAction(nodes.single.id, action);
}

Future<void> _scrollFrom(RefreshHarness harness, double offset) async {
  harness.position.jumpTo(offset);
  await harness.tester.pump();
  expect(harness.position.pixels, offset);
  harness.clearLogs();
}

// Scrolls back with the screen reader action from [offset] and lets the list
// settle.
Future<void> _screenReaderBack(RefreshHarness harness, double offset) async {
  final WidgetTester tester = harness.tester;
  await _scrollFrom(harness, offset);
  _performScroll(tester, _backAction(scrollAxisDirection(tester)));
  await pumpFor(tester, _settle);
}

void _expectOnlyScrolled(RefreshHarness harness) {
  expect(harness.refreshCalls, 0,
      reason: 'A screen reader scroll started a refresh.\n'
          '${harness.describe()}');
  expect(harness.twoLevelCalls, isEmpty,
      reason: 'A screen reader scroll opened the second floor.\n'
          '${harness.describe()}');
  expect(harness.position.pixels, 0);
  expect(harness.headerStatus, RefreshStatus.idle);
}

ConfigurationWrapper _configuration({
  bool skipCanRefresh = false,
  bool enableBallisticRefresh = false,
}) {
  return (Widget child) => RefreshConfiguration(
        skipCanRefresh: skipCanRefresh,
        enableBallisticRefresh: enableBallisticRefresh,
        child: child,
      );
}

final Map<String, ConfigurationWrapper?> _configurations =
    <String, ConfigurationWrapper?>{
  'by default': null,
  'with skipCanRefresh': _configuration(skipCanRefresh: true),
  'with enableBallisticRefresh': _configuration(enableBallisticRefresh: true),
};

void main() {
  group('a screen reader scroll back to the top', () {
    _configurations.forEach((String name, ConfigurationWrapper? configuration) {
      for (final double offset in <double>[20, 60, 150, 400]) {
        testWidgets(
          'from $offset px does not refresh $name',
          (WidgetTester tester) async {
            final SemanticsHandle semantics = tester.ensureSemantics();
            final RefreshHarness harness =
                await pumpRefresher(tester, configuration: configuration);

            await _screenReaderBack(harness, offset);

            _expectOnlyScrolled(harness);
            semantics.dispose();
          },
          variant: bothPlatforms,
        );
      }
    });

    testWidgets(
      'in two actions does not refresh',
      (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        final RefreshHarness harness = await pumpRefresher(tester);

        await _screenReaderBack(harness, 700);
        expect(harness.position.pixels, inExclusiveRange(0, 100));
        _performScroll(tester, SemanticsAction.scrollDown);
        await pumpFor(tester, _settle);

        _expectOnlyScrolled(harness);
        semantics.dispose();
      },
      variant: bothPlatforms,
    );

    for (final bool enablePullDown in <bool>[true, false]) {
      for (final double offset in <double>[20, 60, 150, 400]) {
        testWidgets(
          'from $offset px keeps the second floor closed '
          '(enablePullDown: $enablePullDown)',
          (WidgetTester tester) async {
            final SemanticsHandle semantics = tester.ensureSemantics();
            final RefreshHarness harness = await pumpRefresher(
              tester,
              header: const TwoLevelHeader(
                twoLevelWidget: Text('second floor'),
              ),
              enablePullDown: enablePullDown,
              enableTwoLevel: true,
            );

            await _screenReaderBack(harness, offset);

            _expectOnlyScrolled(harness);
            expect(find.text('second floor'), findsNothing);
            semantics.dispose();
          },
          variant: bothPlatforms,
        );
      }
    }

    const Map<String, (Axis, bool, TextDirection)> directions =
        <String, (Axis, bool, TextDirection)>{
      'a reversed list': (Axis.vertical, true, TextDirection.ltr),
      'a horizontal list': (Axis.horizontal, false, TextDirection.ltr),
      'a reversed horizontal list': (Axis.horizontal, true, TextDirection.ltr),
      'a right-to-left list': (Axis.horizontal, false, TextDirection.rtl),
    };
    directions.forEach((String name, (Axis, bool, TextDirection) direction) {
      final (Axis axis, bool reverse, TextDirection textDirection) = direction;
      for (final double offset in <double>[60, 150]) {
        testWidgets(
          'from $offset px does not refresh $name',
          (WidgetTester tester) async {
            final SemanticsHandle semantics = tester.ensureSemantics();
            final RefreshHarness harness = await pumpRefresher(
              tester,
              scrollDirection: axis,
              reverse: reverse,
              textDirection: textDirection,
            );

            await _screenReaderBack(harness, offset);

            _expectOnlyScrolled(harness);
            semantics.dispose();
          },
          variant: bothPlatforms,
        );
      }
    });

    testWidgets(
      'does not refresh a scroll view from PullexRefresh.builder',
      (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          builder: (BuildContext context, ScrollPhysics physics) =>
              CustomScrollView(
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
          ),
        );

        await _screenReaderBack(harness, 60);

        _expectOnlyScrolled(harness);
        semantics.dispose();
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'does not refresh a list inside a NestedScrollView',
      (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          configuration: (Widget child) => NestedScrollView(
            headerSliverBuilder: (BuildContext context, bool isScrolled) =>
                const <Widget>[
              SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
            body: child,
          ),
        );

        await _screenReaderBack(harness, 60);

        _expectOnlyScrolled(harness);
        semantics.dispose();
      },
      variant: bothPlatforms,
    );
  });

  group('what still refreshes and loads', () {
    testWidgets(
      'a finger pull right after a screen reader scroll refreshes once',
      (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        final RefreshHarness harness = await pumpRefresher(tester);
        await _screenReaderBack(harness, 60);
        // This test is about the pull alone: a refresh the scroll started is
        // ended first, so that it cannot swallow the pull.
        final int before = harness.refreshCalls;
        if (before > 0) await completeRefresh(harness);
        await pumpFor(tester, _settle);

        await pull(tester, kPullToRefresh);
        await pumpFor(tester, _settle);

        expect(harness.refreshCalls - before, 1, reason: harness.describe());
        semantics.dispose();
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a finger pull delivered in one batch of events refreshes once',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        final TestPointer finger = TestPointer();
        Offset location = tester.getCenter(harness.scrollable);
        Duration timeStamp = Duration.zero;

        // After a long frame the engine delivers all events since then in one
        // call, like the start, move and end of a screen reader scroll.
        tester.binding
            .handlePointerEvent(finger.down(location, timeStamp: timeStamp));
        for (int i = 0; i < 10; i++) {
          location += const Offset(0, 20);
          timeStamp += kFrame;
          tester.binding
              .handlePointerEvent(finger.move(location, timeStamp: timeStamp));
        }
        tester.binding.handlePointerEvent(
            finger.up(timeStamp: timeStamp + const Duration(seconds: 1)));
        await pumpFor(tester, _settle);

        expect(harness.refreshCalls, 1, reason: harness.describe());
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a trackpad pull refreshes once',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        final Offset center = tester.getCenter(harness.scrollable);
        final TestGesture trackpad =
            await tester.createGesture(kind: PointerDeviceKind.trackpad);
        await trackpad.panZoomStart(center);
        for (int i = 1; i <= 10; i++) {
          await trackpad.panZoomUpdate(center, pan: Offset(0, 20.0 * i));
          await tester.pump();
        }
        expect(harness.headerStatus, RefreshStatus.canRefresh);

        await trackpad.panZoomEnd();
        await pumpFor(tester, _settle);

        expect(harness.refreshCalls, 1, reason: harness.describe());
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a screen reader scroll to the end loads more once',
      (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true);
        await _scrollFrom(harness, harness.position.maxScrollExtent - 100);

        _performScroll(tester, SemanticsAction.scrollUp);
        await pumpFor(tester, _settle);

        expect(harness.loadCalls, 1, reason: harness.describe());
        expect(harness.refreshCalls, 0);
        semantics.dispose();
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a drag the app drives itself without event details refreshes once',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);

        final Drag drag = harness.position.drag(DragStartDetails(), () {});
        for (int i = 0; i < 10; i++) {
          await tester.pump(kFrame);
          drag.update(DragUpdateDetails(
            globalPosition: Offset.zero,
            delta: const Offset(0, 20),
            primaryDelta: 20,
          ));
        }
        await tester.pump(kFrame);
        expect(harness.headerStatus, RefreshStatus.canRefresh);
        drag.end(DragEndDetails(primaryVelocity: 0));
        await pumpFor(tester, _settle);

        expect(harness.refreshCalls, 1, reason: harness.describe());
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'the refresh action of the screen reader refreshes once',
      (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        final RefreshHarness harness = await pumpRefresher(tester);

        semanticsOwnerOf(tester).performAction(
          refreshActionNode(tester).id,
          SemanticsAction.tap,
        );
        await pumpFor(tester, _settle);

        expect(harness.refreshCalls, 1, reason: harness.describe());
        semantics.dispose();
      },
      variant: bothPlatforms,
    );
  });
}
