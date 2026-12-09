import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';

// The scroll view node reports scrollChildCount and scrollIndex, and its
// children report indexInParent. TalkBack announces "In list, <count> items"
// and numbers the visible children of the node in order ("<n> of <count>").
// The Android embedder counts every child that is not hidden as an item and
// logs "Scroll index is out of bounds" when scrollIndex plus that number
// exceeds scrollChildCount. Whatever the header and the footer add to the
// node, the count has to cover it, and the items keep their own indexes.

const String _footerPrompt = 'Pull up to load more';

ConfigurationWrapper _footerFollowsContent({bool refreshAction = true}) =>
    (Widget child) => RefreshConfiguration(
          shouldFooterFollowWhenNotFull: (_) => true,
          enableSemanticsRefreshAction: refreshAction,
          child: child,
        );

// The node with the scroll actions and the counts. The node of the Viewport
// is the Scrollable's outer node, which holds it.
SemanticsNode _scrollNode(WidgetTester tester) {
  final Matcher scrolls = semanticsWith(hasImplicitScrolling: true);
  SemanticsNode? found;
  void search(SemanticsNode node) {
    if (found != null) {
      return;
    }
    if (scrolls.matches(node, <Object?, Object?>{})) {
      found = node;
      return;
    }
    _childrenOf(node).forEach(search);
  }

  final SemanticsNode outer = scrollViewNode(tester);
  search(outer);
  return found ?? fail('No node with implicit scrolling under #${outer.id}.');
}

bool _isHidden(SemanticsNode node) =>
    semanticsWith(isHidden: true).matches(node, <Object?, Object?>{});

List<SemanticsNode> _childrenOf(SemanticsNode node) {
  final List<SemanticsNode> children = <SemanticsNode>[];
  node.visitChildren((SemanticsNode child) {
    if (!child.isMergedIntoParent) {
      children.add(child);
    }
    return true;
  });
  return children;
}

String _describeScrollView(SemanticsNode scrollView) {
  final SemanticsData data = scrollView.getSemanticsData();
  return <String>[
    'scroll view #${scrollView.id}: scrollIndex=${data.scrollIndex} '
        'scrollChildCount=${data.scrollChildCount}',
    for (final SemanticsNode child in _childrenOf(scrollView))
      '  #${child.id} "${child.label.replaceAll('\n', r'\n')}" '
          'indexInParent=${child.indexInParent}'
          '${_isHidden(child) ? ' hidden' : ''}',
  ].join('\n');
}

final RegExp _itemLabel = RegExp(r'^item (\d+)$');

// [items] is the item count of the content. The count may be larger when the
// refresher reserves places for its own nodes, but never unknown.
void _expectConsistentIndexes(WidgetTester tester, {required int items}) {
  final SemanticsNode scrollView = _scrollNode(tester);
  final SemanticsData data = scrollView.getSemanticsData();
  final String tree = _describeScrollView(scrollView);
  final int? count = data.scrollChildCount;
  expect(count, isNotNull,
      reason: 'the scroll view must keep reporting its items\n$tree');
  expect(count, greaterThanOrEqualTo(items),
      reason: 'the count must cover every item of the content\n$tree');
  final List<SemanticsNode> children = _childrenOf(scrollView);
  final int visibleChildren =
      children.where((SemanticsNode child) => !_isHidden(child)).length;
  expect((data.scrollIndex ?? 0) + visibleChildren, lessThanOrEqualTo(count!),
      reason: 'every visible child of the scroll view is an item to TalkBack, '
          'so scrollIndex plus the visible children must not exceed '
          'scrollChildCount\n$tree');
  for (final SemanticsNode child in children) {
    final int? index = child.indexInParent;
    if (index != null) {
      expect(index, inInclusiveRange(0, count - 1),
          reason: 'indexInParent of #${child.id} is outside the count\n$tree');
    }
    final RegExpMatch? item = _itemLabel.firstMatch(child.label);
    if (item != null) {
      expect(index, int.parse(item.group(1)!),
          reason: 'an item must keep its own index\n$tree');
    }
  }
}

// The header is not under the scroll view, so every child that is not an
// item belongs to the footer.
void _expectFooterTakesOnePlace(
  WidgetTester tester, {
  required Set<String> footerLabels,
}) {
  final SemanticsNode scrollView = _scrollNode(tester);
  final String tree = _describeScrollView(scrollView);
  final List<SemanticsNode> footerNodes = _childrenOf(scrollView)
      .where((SemanticsNode child) => !_itemLabel.hasMatch(child.label))
      .toList();
  expect(footerNodes, hasLength(1),
      reason: 'the footer has one place in the count, so it must be one '
          'child of the scroll view\n$tree');
  expect(_reads(footerNodes.single).toSet(), containsAll(footerLabels),
      reason: 'the footer node must read all of its content\n$tree');
  _expectConsistentIndexes(tester, items: 4);
}

// The labels of [node] and of its descendants with nodes of their own.
Iterable<String> _reads(SemanticsNode node) sync* {
  yield* node.getSemanticsData().label.split('\n');
  for (final SemanticsNode child in _childrenOf(node)) {
    yield* _reads(child);
  }
}

void _expectReadBefore(
  WidgetTester tester, {
  required String first,
  required String then,
}) {
  final List<String> labels = tester.semantics
      .simulatedAccessibilityTraversal()
      .map((SemanticsNode node) => node.label)
      .toList();
  expect(labels, containsAll(<String>[first, then]),
      reason: 'both must stay reachable by a screen reader: $labels');
  expect(labels.indexOf(first), lessThan(labels.indexOf(then)),
      reason: '"$first" must be read before "$then": $labels');
}

Future<void> _withSemantics(
  WidgetTester tester,
  Future<void> Function() body,
) async {
  final SemanticsHandle semantics = tester.ensureSemantics();
  try {
    await body();
  } finally {
    semantics.dispose();
  }
}

Widget _sliverItems(int count) => SliverFixedExtentList(
      itemExtent: 50,
      delegate: SliverChildBuilderDelegate(
        (BuildContext context, int index) => Text('item $index'),
        childCount: count,
      ),
    );

void main() {
  group('PullexRefresh semantic child count', () {
    group('a 4-item ListView', () {
      for (final bool footerButton in <bool>[false, true]) {
        for (final bool refreshAction in <bool>[true, false]) {
          final String setup = '${footerButton ? 'a footer button' : 'a '
                  'footer without onClick'}, refresh action '
              '${refreshAction ? 'on' : 'off'}';
          testWidgets(
              'keeps the indexes consistent with the footer on screen ($setup)',
              (WidgetTester tester) async {
            await _withSemantics(tester, () async {
              await pumpRefresher(
                tester,
                itemCount: 4,
                header: const BaseHeader(),
                footer: BaseFooter(onClick: footerButton ? () {} : null),
                enablePullUp: true,
                configuration:
                    _footerFollowsContent(refreshAction: refreshAction),
              );
              expect(visibleFooterExtent(tester), greaterThan(0),
                  reason: 'the footer must be on screen, otherwise this '
                      'test checks nothing');

              _expectConsistentIndexes(tester, items: 4);
              _expectReadBefore(tester, first: 'item 3', then: _footerPrompt);
            });
          }, variant: bothPlatforms);
        }
      }

      testWidgets('keeps the indexes consistent while the header is refreshing',
          (WidgetTester tester) async {
        await _withSemantics(tester, () async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            itemCount: 4,
            header: const BaseHeader(),
          );
          await pull(tester, 200);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.refreshing,
            harness: harness,
          );
          expect(visibleHeaderExtent(tester), greaterThan(0),
              reason: 'the header must be on screen, otherwise this test '
                  'checks nothing');

          _expectConsistentIndexes(tester, items: 4);
          _expectReadBefore(tester, first: 'Refreshing…', then: 'item 0');

          await completeRefresh(harness);
          await pumpFor(tester, const Duration(seconds: 1));
        });
      }, variant: bothPlatforms);

      testWidgets('reports 4 items while the footer is off the tree',
          (WidgetTester tester) async {
        await _withSemantics(tester, () async {
          await pumpRefresher(
            tester,
            itemCount: 4,
            header: const BaseHeader(),
          );

          _expectConsistentIndexes(tester, items: 4);
        });
      }, variant: bothPlatforms);
    });

    testWidgets(
        'a long ListView scrolled to the end keeps the indexes consistent '
        'with the footer on screen', (WidgetTester tester) async {
      await _withSemantics(tester, () async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          itemCount: 30,
          header: const BaseHeader(),
          footer: BaseFooter(onClick: () {}),
          enablePullUp: true,
        );
        harness.position.jumpTo(harness.position.maxScrollExtent);
        await tester.pump();
        expect(harness.footerStatus, LoadStatus.idle,
            reason: harness.describe());
        expect(visibleFooterExtent(tester), greaterThan(0),
            reason: 'the footer must be on screen, otherwise this test '
                'checks nothing');

        _expectConsistentIndexes(tester, items: 30);
        _expectReadBefore(tester, first: 'item 29', then: _footerPrompt);
      });
    }, variant: bothPlatforms);

    group('a footer without onClick in a 4-item ListView', () {
      testWidgets('takes one place when its content has several texts',
          (WidgetTester tester) async {
        await _withSemantics(tester, () async {
          await pumpRefresher(
            tester,
            itemCount: 4,
            header: const BaseHeader(),
            footer: CustomFooter(
              builder: (BuildContext context, LoadStatus? mode) =>
                  const Row(children: <Widget>[Text('a'), Text('b')]),
            ),
            enablePullUp: true,
            configuration: _footerFollowsContent(),
          );
          expect(visibleFooterExtent(tester), greaterThan(0),
              reason: 'the footer must be on screen, otherwise this test '
                  'checks nothing');

          _expectFooterTakesOnePlace(tester, footerLabels: <String>{'a', 'b'});
        });
      }, variant: bothPlatforms);

      // The Android spinner has a node of its own next to the text. The icons
      // of the other statuses have no label, so they add no node today.
      for (final LoadStatus status in <LoadStatus>[
        LoadStatus.loading,
        LoadStatus.failed,
        LoadStatus.noMore,
      ]) {
        testWidgets('takes one place as a BaseFooter in ${status.name}',
            (WidgetTester tester) async {
          await _withSemantics(tester, () async {
            final RefreshController controller =
                RefreshController(initialLoadStatus: status);
            addTearDown(controller.dispose);
            await pumpRefresher(
              tester,
              controller: controller,
              itemCount: 4,
              header: const BaseHeader(),
              footer: const BaseFooter(),
              enablePullUp: true,
              configuration: _footerFollowsContent(),
            );
            expect(controller.footerStatus, status);
            expect(visibleFooterExtent(tester), greaterThan(0),
                reason: 'the footer must be on screen, otherwise this test '
                    'checks nothing');

            final String text = footerText(tester) ?? fail('no footer text');
            _expectFooterTakesOnePlace(tester, footerLabels: <String>{text});
          });
        }, variant: bothPlatforms);
      }
    });

    // A screen reader reads the header where it is drawn, as it did while the
    // header was one of the items: before the items at the top or the left
    // edge, after them at the bottom or the right edge. Flutter reads a
    // horizontal right-to-left list from its left end too.
    group('the refreshing header', () {
      const List<String> headerFirst = <String>[
        'Refreshing…',
        'item 0',
        'item 1',
        'item 2',
        'item 3',
      ];
      const List<String> headerLast = <String>[
        'item 3',
        'item 2',
        'item 1',
        'item 0',
        'Refreshing…',
      ];
      for (final (String name, Axis axis, bool reverse, TextDirection direction)
          in <(String, Axis, bool, TextDirection)>[
        ('vertical', Axis.vertical, false, TextDirection.ltr),
        ('reversed vertical', Axis.vertical, true, TextDirection.ltr),
        ('horizontal', Axis.horizontal, false, TextDirection.ltr),
        ('reversed horizontal', Axis.horizontal, true, TextDirection.ltr),
        ('right-to-left horizontal', Axis.horizontal, false, TextDirection.rtl),
      ]) {
        final bool readFirst = !reverse && direction == TextDirection.ltr;
        testWidgets(
            'is read ${readFirst ? 'before' : 'after'} the items of a $name '
            'list and stays out of the count', (WidgetTester tester) async {
          await _withSemantics(tester, () async {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              itemCount: 4,
              header: const BaseHeader(),
              scrollDirection: axis,
              reverse: reverse,
              textDirection: direction,
            );
            await pull(tester, 200);
            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.refreshing,
              harness: harness,
            );
            expect(visibleHeaderExtent(tester), greaterThan(0),
                reason: 'the header must be on screen, otherwise this test '
                    'checks nothing');

            final List<String> order = tester.semantics
                .simulatedAccessibilityTraversal()
                .where((SemanticsNode node) => !isLiveRegionNode(node))
                .map((SemanticsNode node) => node.label)
                .where((String label) =>
                    label == 'Refreshing…' || _itemLabel.hasMatch(label))
                .toList();
            expect(order, readFirst ? headerFirst : headerLast);
            _expectConsistentIndexes(tester, items: 4);

            await completeRefresh(harness);
            await pumpFor(tester, const Duration(seconds: 1));
          });
        }, variant: bothPlatforms);
      }
    });

    group('an explicit semanticChildCount', () {
      testWidgets('of the CustomScrollView child is kept and stays consistent',
          (WidgetTester tester) async {
        await _withSemantics(tester, () async {
          await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: BaseFooter(onClick: () {}),
            enablePullUp: true,
            configuration: _footerFollowsContent(),
            child: CustomScrollView(
              semanticChildCount: 4,
              slivers: <Widget>[_sliverItems(4)],
            ),
          );
          expect(visibleFooterExtent(tester), greaterThan(0),
              reason: 'the footer must be on screen, otherwise this test '
                  'checks nothing');

          _expectConsistentIndexes(tester, items: 4);
        });
      }, variant: bothPlatforms);

      testWidgets('of PullexRefresh wins over the one of the ListView child',
          (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        await _withSemantics(tester, () async {
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: const <LocalizationsDelegate<Object>>[
                PullexLocalizations.delegate,
              ],
              home: Scaffold(
                body: RefreshConfiguration(
                  shouldFooterFollowWhenNotFull: (_) => true,
                  child: PullexRefresh(
                    controller: controller,
                    enablePullUp: true,
                    semanticChildCount: 10,
                    header: const BaseHeader(),
                    footer: BaseFooter(onClick: () {}),
                    child: ListView.builder(
                      itemCount: 4,
                      itemExtent: 50,
                      itemBuilder: (BuildContext context, int index) =>
                          Text('item $index'),
                    ),
                  ),
                ),
              ),
            ),
          );

          _expectConsistentIndexes(tester, items: 10);
        });
      }, variant: bothPlatforms);

      testWidgets('left unset on a CustomScrollView reports no count',
          (WidgetTester tester) async {
        await _withSemantics(tester, () async {
          await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: BaseFooter(onClick: () {}),
            enablePullUp: true,
            configuration: _footerFollowsContent(),
            child: CustomScrollView(slivers: <Widget>[_sliverItems(4)]),
          );

          final SemanticsNode scrollView = _scrollNode(tester);
          expect(scrollView.getSemanticsData().scrollChildCount, isNull,
              reason: _describeScrollView(scrollView));
        });
      }, variant: bothPlatforms);
    });

    group('the place for the footer', () {
      int? countOf(WidgetTester tester) =>
          _scrollNode(tester).getSemanticsData().scrollChildCount;

      testWidgets(
          'is added to the count of the child only while enablePullUp is on',
          (WidgetTester tester) async {
        await _withSemantics(tester, () async {
          final RefreshController controller = RefreshController();
          addTearDown(controller.dispose);
          Future<void> pumpWithPullUp(bool enablePullUp) => pumpRefresher(
                tester,
                controller: controller,
                itemCount: 4,
                header: const BaseHeader(),
                footer: const BaseFooter(),
                enablePullUp: enablePullUp,
              );

          await pumpWithPullUp(true);
          expect(countOf(tester), 5);
          await pumpWithPullUp(false);
          expect(countOf(tester), 4);
          _expectConsistentIndexes(tester, items: 4);
          await pumpWithPullUp(true);
          expect(countOf(tester), 5);
        });
      }, variant: bothPlatforms);

      testWidgets('is added to the count of a Scrollable child',
          (WidgetTester tester) async {
        await _withSemantics(tester, () async {
          await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: BaseFooter(onClick: () {}),
            enablePullUp: true,
            configuration: _footerFollowsContent(),
            child: Scrollable(
              semanticChildCount: 4,
              viewportBuilder: (BuildContext context, ViewportOffset offset) =>
                  Viewport(
                offset: offset,
                slivers: <Widget>[
                  SliverFixedExtentList(
                    itemExtent: 50,
                    delegate: SliverChildBuilderDelegate(
                      (BuildContext context, int index) => IndexedSemantics(
                        index: index,
                        child: Text('item $index'),
                      ),
                      childCount: 4,
                    ),
                  ),
                ],
              ),
            ),
          );
          expect(visibleFooterExtent(tester), greaterThan(0),
              reason: 'the footer must be on screen, otherwise this test '
                  'checks nothing');

          expect(countOf(tester), 5);
          _expectConsistentIndexes(tester, items: 4);
          _expectReadBefore(tester, first: 'item 3', then: _footerPrompt);
        });
      }, variant: bothPlatforms);

      testWidgets('is not added to an explicit count of PullexRefresh',
          (WidgetTester tester) async {
        await _withSemantics(tester, () async {
          final RefreshController controller = RefreshController();
          addTearDown(controller.dispose);
          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: PullexRefresh(
                controller: controller,
                enablePullUp: true,
                semanticChildCount: 5,
                footer: const BaseFooter(),
                child: ListView.builder(
                  itemCount: 4,
                  itemExtent: 50,
                  itemBuilder: (BuildContext context, int index) =>
                      Text('item $index'),
                ),
              ),
            ),
          );

          expect(countOf(tester), 5);
        });
      }, variant: bothPlatforms);
    });
  });
}
