import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';

// The semantics trees of a refresher without its own screen reader nodes:
// desktop platforms, and mobile platforms with both semantics flags off. The
// trees without a footer are those 1.0.x builds. The footer is the one part
// that differs from 1.0.x on every platform, so it has trees of its own.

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

const String _footerPrompt = 'Pull up to load more';

// Scrolled to the end, so the idle footer is on screen. It is one node the
// size of the footer, so it takes one place in the list; with onClick that
// node is also a button with a tap.
const String _footerButtonSkeleton = r'''
"host" @0,0 400x400
  "" @0,0 400x400
    "" [implicitScrolling] {scrollDown} @0,0 400x400
      "Pull up to load more" [button] {tap} @0,340 400x60
      "item 0" [hidden] @0,-250 400x40
      "item 1" [hidden] @0,-210 400x50
      "item 2" [hidden] @0,-160 400x50
      "item 3" [hidden] @0,-110 400x50
      "item 4" [hidden] @0,-60 400x50
      "item 5" @0,0 400x40
      "item 6" @0,40 400x50
      "item 7" @0,90 400x50
      "item 8" @0,140 400x50
      "item 9" @0,190 400x50
      "item 10" @0,240 400x50
      "item 11" @0,290 400x50
''';

const String _footerWithoutOnClickSkeleton = r'''
"host" @0,0 400x400
  "" @0,0 400x400
    "" [implicitScrolling] {scrollDown} @0,0 400x400
      "Pull up to load more" @0,340 400x60
      "item 0" [hidden] @0,-250 400x40
      "item 1" [hidden] @0,-210 400x50
      "item 2" [hidden] @0,-160 400x50
      "item 3" [hidden] @0,-110 400x50
      "item 4" [hidden] @0,-60 400x50
      "item 5" @0,0 400x40
      "item 6" @0,40 400x50
      "item 7" @0,90 400x50
      "item 8" @0,140 400x50
      "item 9" @0,190 400x50
      "item 10" @0,240 400x50
      "item 11" @0,290 400x50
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
/// [RefreshConfiguration]. A [footer] turns on pull-up for the [ListView]
/// child.
Future<RefreshController> _pumpBaseline(
  WidgetTester tester, {
  required bool useBuilder,
  Widget Function(Widget refresher)? wrap,
  Widget? footer,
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
          footer: footer,
          enablePullUp: footer != null,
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

// Android and iOS add the refresher's own semantics unless both flags are
// off; desktop platforms add none whatever the flags.
Widget Function(Widget refresher)? _baselineWrap(
  TargetPlatformVariant platforms,
) {
  if (!identical(platforms, bothPlatforms)) {
    return null;
  }
  return (Widget refresher) => RefreshConfiguration(
        enableSemanticsRefreshAction: false,
        enableSemanticsAnnouncements: false,
        child: refresher,
      );
}

void main() {
  group('Semantics baseline', () {
    for (final TargetPlatformVariant platforms in <TargetPlatformVariant>[
      bothPlatforms,
      desktopPlatforms,
    ]) {
      final Widget Function(Widget refresher)? wrap = _baselineWrap(platforms);

      testWidgets(
        'a ListView child adds no node between the host and the scroll view',
        (WidgetTester tester) async {
          await _pumpBaseline(tester, useBuilder: false, wrap: wrap);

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
          await _pumpBaseline(tester, useBuilder: true, wrap: wrap);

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
              await _pumpBaseline(tester, useBuilder: false, wrap: wrap);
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

      for (final bool hasOnClick in <bool>[true, false]) {
        testWidgets(
          'a footer ${hasOnClick ? 'with' : 'without'} onClick is '
          '${hasOnClick ? 'one labelled button' : 'a label without a tap'}',
          (WidgetTester tester) async {
            int clicks = 0;
            final RefreshController controller = await _pumpBaseline(
              tester,
              useBuilder: false,
              wrap: wrap,
              footer: BaseFooter(onClick: hasOnClick ? () => clicks++ : null),
            );
            final ScrollPosition position = controller.position!;
            position.jumpTo(position.maxScrollExtent);
            await tester.pump();
            expect(controller.footerStatus, LoadStatus.idle);

            expect(
              normalizedSemanticsSkeleton(tester, find.byKey(_hostKey)),
              hasOnClick
                  ? _footerButtonSkeleton
                  : _footerWithoutOnClickSkeleton,
            );
            _expectNoRefresherSemantics(tester);
            final SemanticsNode footer =
                tester.getSemantics(find.text(_footerPrompt));
            expect(
              footer,
              semanticsWith(
                label: _footerPrompt,
                isButton: hasOnClick,
                hasTapAction: hasOnClick,
              ),
            );
            if (hasOnClick) {
              performTap(tester, footer);
              expect(clicks, 1);
            }
          },
          variant: platforms,
        );
      }
    }
  });
}
