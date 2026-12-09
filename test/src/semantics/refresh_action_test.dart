import 'dart:async';

import 'package:flutter/cupertino.dart'
    show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../../helpers/status_node.dart';
import '../header_cases.dart' show LinkedHeader, LinkedHeaderState;

// The screen reader "Refresh" action of PullexRefresh: node A, the parent of
// the scroll view's node. It carries the label, a semantics tap in every
// header status and the custom action while the header is idle.

const String _refresh = 'Refresh';

List<SemanticsNode> _traversal(WidgetTester tester) =>
    tester.semantics.simulatedAccessibilityTraversal().toList();

List<SemanticsNode> _nodesOffering(WidgetTester tester, String label) =>
    <SemanticsNode>[
      for (final SemanticsNode node in allSemanticsNodes(tester))
        if (customActionLabels(node).contains(label)) node,
    ];

Rect _globalRect(SemanticsNode node) {
  SemanticsNode? current = node;
  Rect rect = node.rect;
  while (current != null) {
    final Matrix4? transform = current.transform;
    if (transform != null) {
      rect = MatrixUtils.transformRect(transform, rect);
    }
    current = current.parent;
  }
  return rect;
}

bool _isDescendantOf(SemanticsNode node, SemanticsNode ancestor) {
  for (SemanticsNode? parent = node.parent;
      parent != null;
      parent = parent.parent) {
    if (identical(parent, ancestor)) {
      return true;
    }
  }
  return false;
}

Widget _tappableList(List<int> taps) {
  return ListView.builder(
    itemCount: taps.length,
    itemExtent: 50,
    itemBuilder: (BuildContext context, int index) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => taps[index]++,
      child: Text('item $index'),
    ),
  );
}

Widget _builderScrollView(BuildContext context, ScrollPhysics physics) {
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
}

ConfigurationWrapper _actionOff({bool announce = true}) {
  return (Widget child) => RefreshConfiguration(
        enableSemanticsRefreshAction: false,
        enableSemanticsAnnouncements: announce,
        child: child,
      );
}

void _expectNoRefreshAction(WidgetTester tester) {
  expect(
    allSemanticsNodes(tester)
        .where((SemanticsNode node) => node.label == _refresh),
    isEmpty,
    reason: 'no node may be labelled "$_refresh" without a refresh callback',
  );
  expect(_nodesOffering(tester, _refresh), isEmpty);
  final SemanticsNode parent = refreshActionNode(tester);
  expect(parent, semanticsWith(hasTapAction: false));
  expect(customActionLabels(parent), isEmpty);
}

void _expectOneRefreshAction(WidgetTester tester) {
  final List<SemanticsNode> offering = _nodesOffering(tester, _refresh);
  expect(offering, hasLength(1));
  expect(offering.single, same(refreshActionNode(tester)));
  expect(
    offering.single,
    semanticsWith(label: _refresh, hasTapAction: true),
  );
}

// Node A turned into the anchor of a right-to-left app: the pullex sort key
// that keeps node S ahead of the list, and nothing a screen reader stops at.
void _expectAnchor(WidgetTester tester) {
  final SemanticsNode wrapper = refreshActionNode(tester);
  expect(hasPullexSortKey(wrapper), isTrue,
      reason: 'a right-to-left app keeps the anchor');
  expect((wrapper.sortKey! as OrdinalSortKey).order, 1);
  final SemanticsData data = wrapper.getSemanticsData();
  expect(data.label, '');
  expect(data.actions, 0);
  expect(customActionLabels(wrapper), isEmpty);
  expect(screenReaderTraversal(tester), isNot(contains(wrapper)));
}

Future<void> _startRefresh(RefreshHarness harness) async {
  harness.controller.requestRefresh(needMove: false);
  await harness.tester.pump();
  expect(harness.headerStatus, RefreshStatus.refreshing,
      reason: harness.describe());
}

// Loads the English Material and Cupertino strings for any locale, so the
// refresher can be built in a language Flutter's defaults do not cover.
class _AnyLocaleDelegate<T> extends LocalizationsDelegate<T> {
  const _AnyLocaleDelegate(this._load);

  final Future<T> Function(Locale locale) _load;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<T> load(Locale locale) => _load(locale);

  @override
  bool shouldReload(_AnyLocaleDelegate<T> old) => false;
}

/// Pumps [refresher] in a `MaterialApp` with [locale] and the ambient
/// [textDirection], loading [PullexLocalizations] only when
/// [pullexLocalizations] is true.
Future<void> _pumpApp(
  WidgetTester tester,
  Widget refresher, {
  Locale locale = const Locale('en'),
  TextDirection textDirection = TextDirection.ltr,
  bool pullexLocalizations = true,
}) {
  return tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: <Locale>[locale],
      localizationsDelegates: <LocalizationsDelegate<Object?>>[
        if (pullexLocalizations) PullexLocalizations.delegate,
        const _AnyLocaleDelegate<MaterialLocalizations>(
          DefaultMaterialLocalizations.load,
        ),
        const _AnyLocaleDelegate<CupertinoLocalizations>(
          DefaultCupertinoLocalizations.load,
        ),
      ],
      home: Scaffold(
        body: Directionality(textDirection: textDirection, child: refresher),
      ),
    ),
  );
}

void main() {
  group('Refresh action node', () {
    testWidgets(
      'an idle list offers exactly one Refresh action, on the parent of the '
      'scroll view node, with a tap and no button flag',
      (WidgetTester tester) async {
        await pumpRefresher(tester);

        final List<SemanticsNode> offering = <SemanticsNode>[
          for (final SemanticsNode node in _traversal(tester))
            if (customActionLabels(node).contains(_refresh)) node,
        ];
        expect(offering, hasLength(1));
        expect(offering.single, same(refreshActionNode(tester)));
        expect(
          offering.single,
          semanticsWith(
            label: _refresh,
            customActions: <String>[_refresh],
            hasTapAction: true,
            isButton: false,
            hasLongPressAction: false,
          ),
        );
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'the label and the action are Ukrainian in a Ukrainian app without '
      'PullexLocalizations, with no language attribute',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          locale: const Locale('uk'),
          pullexLocalizations: false,
        );

        final SemanticsNode node = refreshActionNode(tester);
        expect(node, semanticsWith(label: 'Оновити'));
        expect(customActionLabels(node), <String>['Оновити']);
        expect(node.getSemanticsData().attributedLabel.attributes, isEmpty);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a semantics tap starts the refresh once and taps no list item',
      (WidgetTester tester) async {
        final List<int> taps = List<int>.filled(30, 0);
        final RefreshHarness harness =
            await pumpRefresher(tester, child: _tappableList(taps));

        performTap(tester, refreshActionNode(tester));
        await tester.pump();

        expect(harness.headerStatus, RefreshStatus.refreshing,
            reason: harness.describe());
        expect(harness.refreshCalls, 1);
        expect(taps.every((int count) => count == 0), isTrue,
            reason: 'item taps: $taps');
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'outside idle the node keeps its tap, and a tap changes nothing',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        await _startRefresh(harness);
        expect(harness.refreshCalls, 1);

        expect(refreshActionNode(tester), semanticsWith(hasTapAction: true));
        performTap(tester, refreshActionNode(tester));
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(harness.refreshCalls, 1);

        harness.controller.refreshCompleted();
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.completed);
        expect(refreshActionNode(tester), semanticsWith(hasTapAction: true));
        performTap(tester, refreshActionNode(tester));
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.completed);
        expect(harness.refreshCalls, 1);
        expect(tester.takeException(), isNull);

        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'while the second floor is open the node keeps its tap, and a tap '
      'changes nothing',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const TwoLevelHeader(
            height: 100,
            twoLevelWidget: Text('second floor'),
          ),
          enableTwoLevel: true,
        );
        harness.controller.requestTwoLevel();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.twoLeveling,
          harness: harness,
        );

        expect(refreshActionNode(tester), semanticsWith(hasTapAction: true));
        performTap(tester, refreshActionNode(tester));
        await tester.pump();

        expect(harness.headerStatus, RefreshStatus.twoLeveling);
        expect(harness.refreshCalls, 0);
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'an action from a menu opened while idle does nothing once the header '
      'has turned completed',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        final SemanticsNode node = refreshActionNode(tester);

        harness.controller.refreshCompleted();
        expect(harness.headerStatus, RefreshStatus.completed);
        performCustomAction(tester, node, _refresh);
        performTap(tester, node);
        await tester.pump();

        expect(harness.headerStatus, RefreshStatus.completed);
        expect(harness.refreshCalls, 0);
        expect(tester.takeException(), isNull);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'an action from a menu opened while idle does nothing once the second '
      'floor starts opening',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const TwoLevelHeader(
            height: 100,
            twoLevelWidget: Text('second floor'),
          ),
          enableTwoLevel: true,
        );
        final SemanticsNode node = refreshActionNode(tester);

        harness.controller.requestTwoLevel();
        expect(harness.headerStatus, RefreshStatus.twoLevelOpening);
        performCustomAction(tester, node, _refresh);
        performTap(tester, node);
        await tester.pump();

        expect(harness.headerStatus, isNot(RefreshStatus.refreshing));
        expect(harness.refreshCalls, 0);
        expect(tester.takeException(), isNull);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.twoLeveling,
          harness: harness,
        );
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'two calls before the header turns refreshing call onRefresh once, '
      'even when onRefresh returns the header to idle right away',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: controller,
          onRefresh: controller.refreshToIdle,
        );

        final SemanticsNode node = refreshActionNode(tester);
        performCustomAction(tester, node, _refresh);
        performCustomAction(tester, node, _refresh, requireOffered: false);
        await tester.pump();
        expect(harness.refreshCalls, 1);

        await pumpFor(tester, const Duration(milliseconds: 100));
        expect(harness.headerStatus, RefreshStatus.idle);
        final SemanticsNode again = refreshActionNode(tester);
        performCustomAction(tester, again, _refresh);
        performTap(tester, again);
        await tester.pump();
        expect(harness.refreshCalls, 2);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a refreshing header keeps the label and drops the custom action',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        performCustomAction(tester, refreshActionNode(tester), _refresh);
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.refreshing);
        await tester.pump();

        expect(
          refreshActionNode(tester),
          semanticsWith(
            label: _refresh,
            customActions: const <String>[],
            hasTapAction: true,
          ),
        );
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'pulling, completed, failed and an open second floor keep the label and '
      'the tap but offer no custom action',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const TwoLevelHeader(
            height: 100,
            twoLevelWidget: Text('second floor'),
          ),
          enableTwoLevel: true,
        );
        final Matcher busyNode = semanticsWith(
          label: _refresh,
          customActions: const <String>[],
          hasTapAction: true,
        );

        // The second floor arms further down, so the pull stops as soon as
        // the header is armed for a refresh.
        final TestGesture gesture =
            await tester.startGesture(tester.getCenter(harness.scrollable));
        for (int step = 0;
            step < 100 && harness.headerStatus != RefreshStatus.canRefresh;
            step++) {
          await gesture.moveBy(const Offset(0, 5));
          await tester.pump(kFrame);
        }
        expect(harness.headerStatus, RefreshStatus.canRefresh,
            reason: harness.describe());
        expect(refreshActionNode(tester), busyNode, reason: 'canRefresh');
        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );

        harness.controller.refreshCompleted();
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.completed);
        expect(refreshActionNode(tester), busyNode, reason: 'completed');
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
        await tester.pump();
        expect(customActionLabels(refreshActionNode(tester)), <String>[
          _refresh,
        ]);

        await _startRefresh(harness);
        harness.controller.refreshFailed();
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.failed);
        expect(refreshActionNode(tester), busyNode, reason: 'failed');
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
        await tester.pump();

        harness.controller.requestTwoLevel();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.twoLeveling,
          harness: harness,
        );
        final SemanticsNode actionNode = refreshActionNode(tester);
        expect(actionNode, busyNode, reason: 'twoLeveling');
        final SemanticsNode secondFloor = tester.getSemantics(
          find.text('second floor', skipOffstage: false),
        );
        expect(_isDescendantOf(secondFloor, actionNode), isTrue);
        final List<SemanticsNode> traversal = _traversal(tester);
        expect(traversal.indexOf(actionNode), isNonNegative);
        expect(
          traversal.indexOf(actionNode),
          lessThan(traversal.indexOf(secondFloor)),
        );
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'taps on a list item and on the empty space of a short list leave the '
      'header idle',
      (WidgetTester tester) async {
        final List<int> taps = List<int>.filled(30, 0);
        final RefreshHarness harness =
            await pumpRefresher(tester, child: _tappableList(taps));

        await tester.tap(find.text('item 3'));
        await tester.pump();
        expect(taps[3], 1);
        expect(harness.headerStatus, RefreshStatus.idle);
        expect(harness.refreshCalls, 0);

        final List<int> shortTaps = List<int>.filled(3, 0);
        await harness.rebuild(child: _tappableList(shortTaps));
        await tester.tap(find.text('item 1'));
        await tester.tapAt(const Offset(200, 600));
        await tester.pump();
        expect(shortTaps, <int>[0, 1, 0]);
        expect(harness.headerStatus, RefreshStatus.idle);
        expect(harness.refreshCalls, 0);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a short list refreshes from the action and from a tap',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, itemCount: 3);

        performCustomAction(tester, refreshActionNode(tester), _refresh);
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
        await tester.pump();

        performTap(tester, refreshActionNode(tester));
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(harness.refreshCalls, 2);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'without pull-down there is no action node, even with the second floor',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          header: const TwoLevelHeader(twoLevelWidget: Text('second floor')),
          enablePullDown: false,
          enableTwoLevel: true,
        );

        expect(_nodesOffering(tester, _refresh), isEmpty);
        final SemanticsNode parent = refreshActionNode(tester);
        expect(parent.label, isNot(_refresh));
        expect(parent, semanticsWith(hasTapAction: false));
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a builder with a title above the list labels the node "Refresh" only '
      'and covers what the builder returned',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          builder: (BuildContext context, ScrollPhysics physics) => Column(
            children: <Widget>[
              const Text('Inbox title'),
              Expanded(
                child: CustomScrollView(
                  physics: physics,
                  slivers: <Widget>[
                    const BaseHeader(),
                    SliverFixedExtentList(
                      itemExtent: 50,
                      delegate: SliverChildBuilderDelegate(
                        (BuildContext context, int index) =>
                            Text('item $index'),
                        childCount: 30,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

        final SemanticsNode node = refreshActionNode(tester);
        expect(node.label, _refresh);
        expect(
          _traversal(tester).where(
            (SemanticsNode node) => node.label == 'Inbox title',
          ),
          hasLength(1),
        );
        final Rect column = tester.getRect(
          find.descendant(
            of: find.byType(PullexRefresh),
            matching: find.byType(Column),
          ),
        );
        expect(_globalRect(node), column);
        expect(_globalRect(node), isNot(tester.getRect(find.byType(Viewport))));
      },
      variant: bothPlatforms,
    );

    for (final bool hasFooter in <bool>[true, false]) {
      testWidgets(
        'a builder without a header ${hasFooter ? 'but with a footer' : 'or '
            'footer'} does nothing on the action or a tap',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            enablePullUp: hasFooter,
            builder: (BuildContext context, ScrollPhysics physics) =>
                CustomScrollView(
              physics: physics,
              slivers: <Widget>[
                SliverFixedExtentList(
                  itemExtent: 50,
                  delegate: SliverChildBuilderDelegate(
                    (BuildContext context, int index) => Text('item $index'),
                    childCount: 30,
                  ),
                ),
                if (hasFooter) const BaseFooter(),
              ],
            ),
          );
          expect(harness.controller.position, hasFooter ? isNotNull : isNull);

          performCustomAction(tester, refreshActionNode(tester), _refresh);
          performTap(tester, refreshActionNode(tester));
          await tester.pump();

          expect(tester.takeException(), isNull);
          expect(harness.refreshCalls, 0);
          expect(harness.headerStatus, RefreshStatus.idle);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'a builder that drops its scroll view with a header for one without '
      'does nothing on the action or a tap',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        int refreshCalls = 0;
        Widget app({required bool withHeader}) => MaterialApp(
              home: Scaffold(
                body: PullexRefresh.builder(
                  controller: controller,
                  onRefresh: () => refreshCalls++,
                  builder: (BuildContext context, ScrollPhysics physics) =>
                      withHeader
                          ? CustomScrollView(
                              key: const ValueKey<String>('with header'),
                              physics: physics,
                              slivers: const <Widget>[
                                BaseHeader(),
                                SliverToBoxAdapter(child: Text('item 0')),
                              ],
                            )
                          : ListView(
                              key: const ValueKey<String>('without header'),
                              physics: physics,
                              children: const <Widget>[Text('Nothing here')],
                            ),
                ),
              ),
            );
        await tester.pumpWidget(app(withHeader: true));
        final ScrollPosition? first = controller.position;
        expect(first, isNotNull);

        await tester.pumpWidget(app(withHeader: false));
        expect(controller.position, same(first),
            reason: 'the controller must still hold the disposed position, '
                'otherwise this test checks nothing');
        expect(controller.headerStatus, RefreshStatus.idle);

        performCustomAction(tester, refreshActionNode(tester), _refresh);
        await tester.pump();
        expect(tester.takeException(), isNull);
        performTap(tester, refreshActionNode(tester));
        await tester.pump();
        expect(tester.takeException(), isNull);

        expect(refreshCalls, 0);
        expect(controller.headerStatus, RefreshStatus.idle);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'the action refreshes through a HeaderLinkProxy',
      (WidgetTester tester) async {
        final GlobalKey<LinkedHeaderState> linkKey =
            GlobalKey<LinkedHeaderState>();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: HeaderLinkProxy(linkKey: linkKey),
          configuration: (Widget child) => Column(
            children: <Widget>[
              LinkedHeader(key: linkKey),
              Expanded(child: child),
            ],
          ),
        );

        performCustomAction(tester, refreshActionNode(tester), _refresh);
        await tester.pump();

        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(harness.refreshCalls, 1);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'the action vibrates once with enableRefreshVibrate and not without',
      (WidgetTester tester) async {
        final PlatformCallRecorder recorder = recordPlatformCalls(tester);
        final RefreshHarness harness = await pumpRefresher(
          tester,
          configuration: (Widget child) =>
              RefreshConfiguration(enableRefreshVibrate: true, child: child),
        );
        recorder.clear();

        performCustomAction(tester, refreshActionNode(tester), _refresh);
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(recorder.haptics, hasLength(1));

        await completeRefresh(harness);
        await harness.rebuild(
          configuration: (Widget child) =>
              RefreshConfiguration(enableRefreshVibrate: false, child: child),
        );
        await tester.pump();
        recorder.clear();
        performCustomAction(tester, refreshActionNode(tester), _refresh);
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(recorder.haptics, isEmpty);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'nested refreshers each offer their own action, and the inner one '
      'refreshes only the inner list',
      (WidgetTester tester) async {
        final RefreshController outer = RefreshController();
        final RefreshController inner = RefreshController();
        addTearDown(outer.dispose);
        addTearDown(inner.dispose);
        int outerCalls = 0;
        int innerCalls = 0;
        await _pumpApp(
          tester,
          PullexRefresh(
            controller: outer,
            onRefresh: () => outerCalls++,
            child: ListView(
              children: <Widget>[
                SizedBox(
                  height: 300,
                  child: PullexRefresh(
                    controller: inner,
                    onRefresh: () => innerCalls++,
                    semanticsRefreshActionLabel: 'Refresh comments',
                    child: ListView.builder(
                      itemCount: 20,
                      itemExtent: 50,
                      itemBuilder: (BuildContext context, int index) =>
                          Text('comment $index'),
                    ),
                  ),
                ),
                for (int index = 0; index < 10; index++)
                  SizedBox(height: 50, child: Text('post $index')),
              ],
            ),
          ),
        );

        expect(_nodesOffering(tester, _refresh), hasLength(1));
        expect(_nodesOffering(tester, 'Refresh comments'), hasLength(1));
        final SemanticsNode innerNode =
            refreshActionNode(tester, of: find.byType(PullexRefresh).last);
        expect(innerNode.label, 'Refresh comments');

        performCustomAction(tester, innerNode, 'Refresh comments');
        await tester.pump();

        expect(inner.headerStatus, RefreshStatus.refreshing);
        expect(innerCalls, 1);
        expect(outer.headerStatus, RefreshStatus.idle);
        expect(outerCalls, 0);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'nested refreshers with default labels give two Refresh actions',
      (WidgetTester tester) async {
        final RefreshController outer = RefreshController();
        final RefreshController inner = RefreshController();
        addTearDown(outer.dispose);
        addTearDown(inner.dispose);
        await _pumpApp(
          tester,
          PullexRefresh(
            controller: outer,
            onRefresh: () {},
            child: ListView(
              children: <Widget>[
                SizedBox(
                  height: 300,
                  child: PullexRefresh(
                    controller: inner,
                    onRefresh: () {},
                    child: ListView.builder(
                      itemCount: 20,
                      itemExtent: 50,
                      itemBuilder: (BuildContext context, int index) =>
                          Text('comment $index'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

        expect(_nodesOffering(tester, _refresh), hasLength(2));
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'an app bar inside the scroll view is read after the action node',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          child: CustomScrollView(
            slivers: <Widget>[
              const SliverAppBar(title: Text('Inbox')),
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

        final List<SemanticsNode> traversal = _traversal(tester);
        final int action = traversal.indexOf(refreshActionNode(tester));
        final int title = traversal
            .indexWhere((SemanticsNode node) => node.label.contains('Inbox'));
        final int firstItem = traversal
            .indexWhere((SemanticsNode node) => node.label == 'item 0');
        expect(action, isNonNegative);
        expect(title, greaterThan(action));
        expect(firstItem, greaterThan(title));
      },
      variant: bothPlatforms,
    );
  });

  group('Refresh action label', () {
    // The same locale to label resolution as Flutter's Material localizations,
    // whose `refreshIndicatorSemanticLabel` reads 重新整理 in Traditional
    // Chinese and 刷新 in Simplified Chinese.
    final Map<Locale, String> chineseLabels = <Locale, String>{
      const Locale('zh'): '刷新',
      const Locale('zh', 'CN'): '刷新',
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'): '刷新',
      const Locale.fromSubtags(
        languageCode: 'zh',
        scriptCode: 'Hans',
        countryCode: 'HK',
      ): '刷新',
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'): '重新整理',
      const Locale.fromSubtags(
        languageCode: 'zh',
        scriptCode: 'Hant',
        countryCode: 'TW',
      ): '重新整理',
      const Locale('zh', 'TW'): '重新整理',
      const Locale('zh', 'HK'): '重新整理',
    };
    for (final MapEntry<Locale, String> entry in chineseLabels.entries) {
      testWidgets(
        'the label and the action read ${entry.value} in a ${entry.key} app',
        (WidgetTester tester) async {
          await pumpRefresher(tester, locale: entry.key);

          final SemanticsNode node = refreshActionNode(tester);
          expect(node, semanticsWith(label: entry.value));
          expect(customActionLabels(node), <String>[entry.value]);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'an empty semanticsRefreshActionLabel falls back to "Refresh"',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        await _pumpApp(
          tester,
          PullexRefresh(
            controller: controller,
            semanticsRefreshActionLabel: '',
            onRefresh: () {},
            child: ListView(children: const <Widget>[Text('item 0')]),
          ),
        );

        final SemanticsNode node = refreshActionNode(tester);
        expect(node.label, _refresh);
        expect(customActionLabels(node), <String>[_refresh]);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'semanticsRefreshActionLabel names the node and the action, and that '
      'action refreshes',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        int calls = 0;
        await _pumpApp(
          tester,
          PullexRefresh(
            controller: controller,
            semanticsRefreshActionLabel: 'Refresh inbox',
            onRefresh: () => calls++,
            child: ListView(children: const <Widget>[Text('item 0')]),
          ),
        );

        final SemanticsNode node = refreshActionNode(tester);
        expect(node.label, 'Refresh inbox');
        expect(customActionLabels(node), <String>['Refresh inbox']);
        performCustomAction(tester, node, 'Refresh inbox');
        await tester.pump();

        expect(controller.headerStatus, RefreshStatus.refreshing);
        expect(calls, 1);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'PullexRefresh.builder accepts semanticsRefreshActionLabel',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        await _pumpApp(
          tester,
          PullexRefresh.builder(
            controller: controller,
            semanticsRefreshActionLabel: 'Refresh inbox',
            onRefresh: () {},
            builder: (BuildContext context, ScrollPhysics physics) =>
                CustomScrollView(
              physics: physics,
              slivers: const <Widget>[
                BaseHeader(),
                SliverToBoxAdapter(child: Text('item 0')),
              ],
            ),
          ),
        );

        expect(refreshActionNode(tester).label, 'Refresh inbox');
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'in an Arabic app the English fallback is tagged as English and read '
      'left to right',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          locale: const Locale('ar'),
          pullexLocalizations: false,
          textDirection: TextDirection.rtl,
        );

        final SemanticsData data = refreshActionNode(tester).getSemanticsData();
        expect(data.label, _refresh);
        expect(data.textDirection, TextDirection.ltr);
        final List<StringAttribute> attributes =
            data.attributedLabel.attributes;
        expect(attributes, hasLength(1));
        final StringAttribute attribute = attributes.single;
        expect(attribute, isA<LocaleStringAttribute>());
        expect((attribute as LocaleStringAttribute).locale, const Locale('en'));
        expect(attribute.range, const TextRange(start: 0, end: 7));
      },
      variant: bothPlatforms,
    );

    testWidgets(
      "an app's own label is read in the app's direction with no language "
      'attribute',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        await _pumpApp(
          tester,
          PullexRefresh(
            controller: controller,
            semanticsRefreshActionLabel: 'تحديث',
            onRefresh: () {},
            child: ListView(children: const <Widget>[Text('item 0')]),
          ),
          locale: const Locale('ar'),
          textDirection: TextDirection.rtl,
          pullexLocalizations: false,
        );

        final SemanticsData data = refreshActionNode(tester).getSemanticsData();
        expect(data.label, 'تحديث');
        expect(data.textDirection, TextDirection.rtl);
        expect(data.attributedLabel.attributes, isEmpty);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a builder that brings its own Directionality builds without one above '
      'and without Localizations, labelled "Refresh" left to right',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          PullexRefresh.builder(
            controller: controller,
            onRefresh: () {},
            builder: (BuildContext context, ScrollPhysics physics) =>
                Directionality(
              textDirection: TextDirection.ltr,
              child: CustomScrollView(
                physics: physics,
                slivers: const <Widget>[
                  BaseHeader(),
                  SliverToBoxAdapter(child: Text('item 0')),
                ],
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        final SemanticsData data = refreshActionNode(tester).getSemanticsData();
        expect(data.label, _refresh);
        expect(data.textDirection, TextDirection.ltr);
        expect(data.attributedLabel.attributes, isEmpty);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'switching the app language relabels the node right away, also while '
      'refreshing',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        Widget refresher() => PullexRefresh(
              controller: controller,
              onRefresh: () {},
              child: ListView(children: const <Widget>[Text('item 0')]),
            );
        await _pumpApp(tester, refresher(), locale: const Locale('uk'));
        expect(refreshActionNode(tester).label, 'Оновити');
        controller.requestRefresh(needMove: false);
        await tester.pump();
        expect(controller.headerStatus, RefreshStatus.refreshing);

        await _pumpApp(tester, refresher());
        await tester.pump();

        expect(refreshActionNode(tester).label, _refresh);
      },
      variant: bothPlatforms,
    );
  });

  group('Refresh action without a refresh callback', () {
    for (final bool isBuilder in <bool>[false, true]) {
      final String constructor =
          isBuilder ? 'PullexRefresh.builder' : 'PullexRefresh';
      for (final TextDirection direction in TextDirection.values) {
        final bool isRightToLeft = direction == TextDirection.rtl;
        testWidgets(
          '$constructor without onRefresh or onRefreshAsync offers no Refresh '
          'action in a ${direction.name} app, the same tree as with the '
          'action turned off${isRightToLeft ? ', anchor included' : ''}',
          (WidgetTester tester) async {
            Future<RefreshHarness> pump({ConfigurationWrapper? configuration}) {
              return pumpRefresher(
                tester,
                countCallbacks: false,
                builder: isBuilder ? _builderScrollView : null,
                textDirection: direction,
                configuration: configuration,
              );
            }

            final RefreshHarness harness = await pump();
            _expectNoRefreshAction(tester);
            if (isRightToLeft) {
              _expectAnchor(tester);
            } else {
              expect(hasPullexSortKey(refreshActionNode(tester)), isFalse,
                  reason: 'a left-to-right app needs no anchor');
            }
            expect(requireStatusNode(tester).label, '');
            final String withoutCallback = normalizedSemanticsSkeleton(
                tester, find.byKey(refresherBoundaryKey));
            expect(harness.headerStatus, RefreshStatus.idle);

            await pump(configuration: _actionOff());
            final String actionOff = normalizedSemanticsSkeleton(
                tester, find.byKey(refresherBoundaryKey));

            expect(withoutCallback, actionOff);
          },
          variant: bothPlatforms,
        );
      }
    }

    testWidgets(
      'a Refresh replayed from a stale menu, or a tap, starts no refresh that '
      'nothing would complete',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, countCallbacks: false);
        _expectNoRefreshAction(tester);

        final SemanticsNode parent = refreshActionNode(tester);
        performCustomAction(tester, parent, _refresh, requireOffered: false);
        performTap(tester, parent, requireOffered: false);
        await tester.pump(Duration.zero);
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(harness.headerStatus, RefreshStatus.idle,
            reason: harness.describe());
        expect(harness.headerLog, isEmpty, reason: harness.describe());
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'without a refresh callback node S still announces a refresh the app '
      'runs through the controller',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, countCallbacks: false);
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        harness.controller.requestRefresh(needMove: false);
        await tester.pump(Duration.zero);
        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(statusLabel(tester), 'Refreshing…');
        await completeRefresh(harness);
        await pumpFor(tester, kStatusResultHold, step: kSlowFrame);

        expect(journal.spoken, <String>['Refreshing…', 'Refresh completed']);
        expect(statusLabel(tester), '');
      },
      variant: bothPlatforms,
    );

    for (final bool isAsync in <bool>[false, true]) {
      final String callback = isAsync ? 'onRefreshAsync' : 'onRefresh';
      for (final TextDirection direction in TextDirection.values) {
        testWidgets(
          'adding and removing $callback in a ${direction.name} app adds and '
          'removes the action on the same scroll position, and the action '
          'then refreshes and is announced',
          (WidgetTester tester) async {
            final RefreshController controller = RefreshController();
            addTearDown(controller.dispose);
            int calls = 0;
            Completer<void>? pending;
            Future<void> pumpWith({required bool hasCallback}) {
              return _pumpApp(
                tester,
                PullexRefresh(
                  controller: controller,
                  onRefresh: hasCallback && !isAsync ? () => calls++ : null,
                  onRefreshAsync: hasCallback && isAsync
                      ? () {
                          calls++;
                          pending = Completer<void>();
                          return pending!.future;
                        }
                      : null,
                  child: ListView.builder(
                    itemCount: 30,
                    itemExtent: 50,
                    itemBuilder: (BuildContext context, int index) =>
                        Text('item $index'),
                  ),
                ),
                textDirection: direction,
              );
            }

            void expectNoAction() {
              _expectNoRefreshAction(tester);
              if (direction == TextDirection.rtl) {
                _expectAnchor(tester);
              }
            }

            await pumpWith(hasCallback: false);
            expectNoAction();
            final ScrollPosition? position = controller.position;
            expect(position, isNotNull);
            final ScrollableState scrollable =
                tester.state<ScrollableState>(refresherScrollable());
            position!.jumpTo(120);
            await tester.pump();

            void expectSameScrollView() {
              expect(controller.position, same(position));
              expect(tester.state<ScrollableState>(refresherScrollable()),
                  same(scrollable));
              expect(controller.position!.pixels, 120);
            }

            await pumpWith(hasCallback: true);
            _expectOneRefreshAction(tester);
            expectSameScrollView();

            await pumpWith(hasCallback: false);
            expectNoAction();
            expectSameScrollView();

            position.jumpTo(0);
            await pumpWith(hasCallback: true);
            _expectOneRefreshAction(tester);
            expect(controller.position, same(position));
            final StatusLabelJournal journal =
                StatusLabelJournal.attach(tester);

            performCustomAction(tester, refreshActionNode(tester), _refresh);
            await tester.pump(Duration.zero);
            expect(controller.headerStatus, RefreshStatus.refreshing);
            expect(calls, 1);
            expect(statusLabel(tester), 'Refreshing…');
            if (isAsync) {
              pending!.complete();
            } else {
              controller.refreshCompleted();
            }
            await pumpUntil(
              tester,
              () => controller.headerStatus == RefreshStatus.idle,
              reason: 'the header did not return to idle',
            );
            await pumpFor(tester, kStatusResultHold, step: kSlowFrame);
            expect(
                journal.spoken, <String>['Refreshing…', 'Refresh completed']);

            // The end of a refresh replaces the physics and with them the
            // position (RefreshController reads it again then).
            final ScrollPosition? afterRefresh = controller.position;
            await pumpWith(hasCallback: false);
            expectNoAction();
            expect(controller.position, same(afterRefresh));
            expect(calls, 1);
          },
          variant: bothPlatforms,
        );
      }
    }

    testWidgets(
      'with announcements off, adding onRefresh brings the action, which '
      'follows the header status, and removing it takes the action away',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        int calls = 0;
        Future<void> pumpWith({required bool hasCallback}) {
          return _pumpApp(
            tester,
            RefreshConfiguration(
              enableSemanticsAnnouncements: false,
              child: PullexRefresh(
                controller: controller,
                onRefresh: hasCallback ? () => calls++ : null,
                child: ListView.builder(
                  itemCount: 30,
                  itemExtent: 50,
                  itemBuilder: (BuildContext context, int index) =>
                      Text('item $index'),
                ),
              ),
            ),
          );
        }

        await pumpWith(hasCallback: false);
        _expectNoRefreshAction(tester);
        expect(liveRegionNodes(tester), isEmpty);

        await pumpWith(hasCallback: true);
        _expectOneRefreshAction(tester);

        performCustomAction(tester, refreshActionNode(tester), _refresh);
        await tester.pump(Duration.zero);
        await tester.pump();
        expect(controller.headerStatus, RefreshStatus.refreshing);
        expect(calls, 1);
        expect(customActionLabels(refreshActionNode(tester)), isEmpty,
            reason: 'the custom action is offered only while idle, so the '
                'layer must hear the header status once onRefresh is added');

        controller.refreshCompleted();
        await pumpUntil(
          tester,
          () => controller.headerStatus == RefreshStatus.idle,
          reason: 'the header did not return to idle',
        );
        await tester.pump();
        _expectOneRefreshAction(tester);

        await pumpWith(hasCallback: false);
        _expectNoRefreshAction(tester);
        expect(liveRegionNodes(tester), isEmpty);
      },
      variant: bothPlatforms,
    );

    for (final bool isAsync in <bool>[false, true]) {
      final String callback = isAsync ? 'onRefreshAsync' : 'onRefresh';
      testWidgets(
        'removing $callback while refreshing takes the action away, and the '
        'refresh already running still ends and is announced',
        (WidgetTester tester) async {
          final RefreshController controller = RefreshController();
          addTearDown(controller.dispose);
          final Completer<void> pending = Completer<void>();
          Future<void> pumpWith({required bool hasCallback}) {
            return _pumpApp(
              tester,
              PullexRefresh(
                controller: controller,
                onRefresh: hasCallback && !isAsync ? () {} : null,
                onRefreshAsync:
                    hasCallback && isAsync ? () => pending.future : null,
                child: ListView.builder(
                  itemCount: 30,
                  itemExtent: 50,
                  itemBuilder: (BuildContext context, int index) =>
                      Text('item $index'),
                ),
              ),
            );
          }

          await pumpWith(hasCallback: true);
          final StatusLabelJournal journal = StatusLabelJournal.attach(tester);
          performCustomAction(tester, refreshActionNode(tester), _refresh);
          await tester.pump(Duration.zero);
          expect(controller.headerStatus, RefreshStatus.refreshing);

          await pumpWith(hasCallback: false);
          expect(tester.takeException(), isNull);
          // The Material header's spinner is labelled "Refresh" while it
          // runs, so node A is checked on its own here.
          final SemanticsNode wrapper = refreshActionNode(tester);
          expect(wrapper, semanticsWith(hasTapAction: false));
          expect(wrapper.getSemanticsData().label, '');
          expect(_nodesOffering(tester, _refresh), isEmpty);
          expect(controller.headerStatus, RefreshStatus.refreshing);
          expect(statusLabel(tester), 'Refreshing…');

          if (isAsync) {
            pending.complete();
          } else {
            controller.refreshCompleted();
          }
          await pumpUntil(
            tester,
            () => controller.headerStatus == RefreshStatus.idle,
            reason: 'the refresh started before the removal did not end',
          );
          await pumpFor(tester, kStatusResultHold, step: kSlowFrame);
          expect(journal.spoken, <String>['Refreshing…', 'Refresh completed']);
          _expectNoRefreshAction(tester);
          expect(tester.takeException(), isNull);
        },
        variant: bothPlatforms,
      );
    }
  });
}
