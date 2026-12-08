import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';

// The semantics trees of a refresher without a footer, as 1.0.x builds them.
// Builds that must not change the semantics compare against these: desktop
// platforms, and mobile platforms with the refresher's own semantics turned
// off. The footer is left out on purpose: its semantics are expected to
// change on every platform, so a snapshot with it would not be a baseline.

const Key _hostKey = ValueKey<String>('semantics-baseline-host');

const Size _surfaceSize = Size(400, 400);

const String _listViewSkeleton = r'''
"host" @0,0 400x400
  "" @0,0 400x400
    "" [implicitScrolling] {scrollUp} @0,0 400x400
      "item 0" @0,0 400x50
      "item 1" @0,50 400x50
      "item 2" @0,100 400x50
      "item 3" @0,150 400x50
      "item 4" @0,200 400x50
      "item 5" @0,250 400x50
      "item 6" @0,300 400x50
      "item 7" @0,350 400x50
      "item 8" [hidden] @0,400 400x50
      "item 9" [hidden] @0,450 400x50
      "item 10" [hidden] @0,500 400x50
      "item 11" [hidden] @0,550 400x50
''';

// The title is not a node of its own: it merges into the host label.
const String _builderSkeleton = r'''
"host\nInbox title" @0,0 400x400
  "" @0,20 400x380
    "" [implicitScrolling] {scrollUp} @0,20 400x380
      "item 0" @0,20 400x50
      "item 1" @0,70 400x50
      "item 2" @0,120 400x50
      "item 3" @0,170 400x50
      "item 4" @0,220 400x50
      "item 5" @0,270 400x50
      "item 6" @0,320 400x50
      "item 7" @0,370 400x30
      "item 8" [hidden] @0,420 400x50
      "item 9" [hidden] @0,470 400x50
      "item 10" [hidden] @0,520 400x50
      "item 11" [hidden] @0,570 400x50
''';

Widget _list(ScrollPhysics? physics) {
  return ListView.builder(
    physics: physics,
    itemCount: 12,
    itemExtent: 50,
    itemBuilder: (BuildContext context, int index) => Text('item $index'),
  );
}

/// Pumps a refresher with the default header and no footer under a
/// `Semantics(container: true, label: 'host')` node.
///
/// With [useBuilder] it is a [PullexRefresh.builder] whose body is a title
/// above the list; [wrap] wraps the refresher, typically in a
/// [RefreshConfiguration].
Future<RefreshController> _pumpBaseline(
  WidgetTester tester, {
  required bool useBuilder,
  Widget Function(Widget refresher)? wrap,
}) async {
  tester.view.physicalSize = _surfaceSize;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final RefreshController controller = RefreshController();
  addTearDown(controller.dispose);

  final Widget refresher = useBuilder
      ? PullexRefresh.builder(
          controller: controller,
          onRefresh: () {},
          // RefreshPhysics is not exported; a builder taking any
          // ScrollPhysics is still a RefresherBuilder.
          builder: (BuildContext context, ScrollPhysics physics) => Column(
            children: <Widget>[
              const Text('Inbox title'),
              Expanded(child: _list(physics)),
            ],
          ),
        )
      : PullexRefresh(
          controller: controller,
          onRefresh: () {},
          child: _list(null),
        );
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: const <LocalizationsDelegate<Object?>>[
        PullexLocalizations.delegate,
      ],
      home: Scaffold(
        body: Semantics(
          key: _hostKey,
          container: true,
          label: 'host',
          child: wrap == null ? refresher : wrap(refresher),
        ),
      ),
    ),
  );
  return controller;
}

void _expectNoRefresherSemantics(WidgetTester tester) {
  final SemanticsNode host = tester.getSemantics(find.byKey(_hostKey));
  expect(refreshActionNode(tester), same(host),
      reason: 'the host must be the nearest node above the scroll view');
  expect(liveRegionNodes(tester), isEmpty);
  expect(
    allSemanticsNodes(tester).where(
      (SemanticsNode node) => customActionLabels(node).isNotEmpty,
    ),
    isEmpty,
  );
}

void main() {
  group('Semantics baseline without a footer', () {
    for (final TargetPlatformVariant platforms in <TargetPlatformVariant>[
      bothPlatforms,
      desktopPlatforms,
    ]) {
      testWidgets(
        'a ListView child adds no node between the host and the scroll view',
        (WidgetTester tester) async {
          await _pumpBaseline(tester, useBuilder: false);

          expect(
            normalizedSemanticsSkeleton(tester, find.byKey(_hostKey)),
            _listViewSkeleton,
          );
          _expectNoRefresherSemantics(tester);
        },
        variant: platforms,
      );

      testWidgets(
        'a builder with a title above the list merges the title into the '
        'host and adds no node',
        (WidgetTester tester) async {
          await _pumpBaseline(tester, useBuilder: true);

          expect(
            normalizedSemanticsSkeleton(tester, find.byKey(_hostKey)),
            _builderSkeleton,
          );
          _expectNoRefresherSemantics(tester);
        },
        variant: platforms,
      );

      testWidgets(
        'a refresh and a load cycle announce nothing and add no live region',
        (WidgetTester tester) async {
          final RefreshController controller =
              await _pumpBaseline(tester, useBuilder: false);
          final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

          controller.requestRefresh(needMove: false);
          await tester.pump();
          await tester.pump(kFrame);
          expect(controller.headerStatus, RefreshStatus.refreshing);
          controller.refreshCompleted();
          await pumpUntil(
            tester,
            () => controller.headerStatus == RefreshStatus.idle,
            step: const Duration(milliseconds: 50),
          );
          controller.requestLoading(needMove: false);
          await tester.pump();
          controller.loadNoData();
          await tester.pump();
          await tester.pump();

          expect(journal.labels, <String?>[null]);
          expect(journal.updates, greaterThan(0),
              reason: 'the cycle must reach the semantics owner, otherwise '
                  'the journal proves nothing');
          expect(announcements(tester), isEmpty);
          expect(tester.takeException(), isNull);
        },
        variant: platforms,
      );
    }
  });
}
