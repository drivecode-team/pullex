import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../../helpers/status_node.dart';
import '../header_cases.dart' show LinkedHeader, LinkedHeaderState;

// Where the status live region of PullexRefresh, node S, sits in the
// semantics tree: under the list with the rect of the action node, read just
// before it or before the list in both text directions, labelled in the
// language of the app, and absent where announcements are off.

const String _refresh = 'Refresh';
const String _refreshing = 'Refreshing…';
const String _refreshCompleted = 'Refresh completed';
const String _loading = 'Loading…';

// requestRefresh(needMove: false) and the refresh action set the status in a
// microtask, which pump() without a duration runs only after the frame it
// builds; a zero duration runs it first.
const Duration _afterMicrotasks = Duration.zero;

ConfigurationWrapper _flags({required bool action, required bool announce}) {
  return (Widget child) => RefreshConfiguration(
        enableSemanticsRefreshAction: action,
        enableSemanticsAnnouncements: announce,
        child: child,
      );
}

Future<void> _startRefresh(RefreshHarness harness) async {
  harness.controller.requestRefresh(needMove: false);
  await harness.tester.pump(_afterMicrotasks);
  expect(harness.headerStatus, RefreshStatus.refreshing,
      reason: harness.describe());
}

Widget _list({int itemCount = 30, List<int>? taps}) {
  return ListView.builder(
    itemCount: taps?.length ?? itemCount,
    itemExtent: 50,
    itemBuilder: (BuildContext context, int index) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: taps == null ? null : () => taps[index]++,
      child: Text('item $index'),
    ),
  );
}

void _expectPullexKey(SemanticsNode node, double order) {
  final SemanticsSortKey? key = node.sortKey;
  expect(key, isA<OrdinalSortKey>(),
      reason: 'node #${node.id} "${node.label}" has sort key $key');
  final OrdinalSortKey ordinal = key! as OrdinalSortKey;
  expect(ordinal.name, kPullexSortKeyName);
  expect(ordinal.order, order);
}

void _expectEnglishFallback(SemanticsData data, String text) {
  expect(data.label, text);
  expect(data.textDirection, TextDirection.ltr);
  final List<StringAttribute> attributes = data.attributedLabel.attributes;
  expect(attributes, hasLength(1));
  final StringAttribute attribute = attributes.single;
  expect(attribute, isA<LocaleStringAttribute>());
  expect((attribute as LocaleStringAttribute).locale, const Locale('en'));
  expect(attribute.range, TextRange(start: 0, end: text.length));
}

void main() {
  group('Status node in the tree', () {
    testWidgets(
      'is a sibling read before the action node, with the same rect, while '
      'rows still take taps',
      (WidgetTester tester) async {
        final List<int> taps = List<int>.filled(30, 0);
        final RefreshHarness harness =
            await pumpRefresher(tester, child: _list(taps: taps));
        await _startRefresh(harness);

        final SemanticsNode status = requireStatusNode(tester);
        final SemanticsNode action = refreshActionNode(tester);
        expect(status.label, _refreshing);
        expect(status.parent, same(action.parent));
        final List<SemanticsNode> siblings = <SemanticsNode>[];
        action.parent!.visitChildren((SemanticsNode node) {
          siblings.add(node);
          return true;
        });
        expect(siblings.indexOf(status), lessThan(siblings.indexOf(action)));
        expect(nodeRectInRoot(status).isEmpty, isFalse);
        expect(nodeRectInRoot(status), nodeRectInRoot(action));
        _expectPullexKey(status, 0);
        _expectPullexKey(action, 1);

        await tester.tap(find.text('item 3'));
        await tester.pump();
        expect(taps[3], 1);
        expect(taps.fold<int>(0, (int sum, int count) => sum + count), 1);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'is a focus stop only while it has a label',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        expect(isFocusStop(tester, requireStatusNode(tester)), isFalse);

        await _startRefresh(harness);
        expect(isFocusStop(tester, requireStatusNode(tester)), isTrue);

        harness.controller.refreshToIdle();
        await tester.pump();
        final SemanticsNode status = requireStatusNode(tester);
        expect(status.label, '');
        expect(isFocusStop(tester, status), isFalse);
        expect(status.getSemanticsData().actions, 0);
      },
      variant: bothPlatforms,
    );

    for (final TextDirection direction in TextDirection.values) {
      testWidgets(
        'is read just before the action node in a ${direction.name} app',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, textDirection: direction);
          await _startRefresh(harness);

          final List<SemanticsNode> traversal = screenReaderTraversal(tester);
          final SemanticsNode status = requireStatusNode(tester);
          final int statusIndex = traversal.indexOf(status);
          expect(statusIndex, isNonNegative);
          expect(traversal[statusIndex + 1], same(refreshActionNode(tester)));
        },
        variant: bothPlatforms,
      );

      final bool isRightToLeft = direction == TextDirection.rtl;
      final Map<String, Future<RefreshHarness> Function(WidgetTester)>
          withoutAction =
          <String, Future<RefreshHarness> Function(WidgetTester)>{
        'the action turned off': (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            textDirection: direction,
            configuration: _flags(action: false, announce: true),
          );
          await _startRefresh(harness);
          expect(statusLabel(tester), _refreshing);
          return harness;
        },
        'pull-down turned off': (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            textDirection: direction,
            enablePullDown: false,
            enablePullUp: true,
          );
          harness.controller.requestLoading(needMove: false);
          await tester.pump(_afterMicrotasks);
          expect(statusLabel(tester), _loading);
          return harness;
        },
      };
      withoutAction.forEach(
          (String name, Future<RefreshHarness> Function(WidgetTester) pump) {
        testWidgets(
          'with $name it is read just before the list in a ${direction.name} '
          'app, ${isRightToLeft ? 'kept there by an anchor that is no focus '
              'stop' : 'with no anchor'}',
          (WidgetTester tester) async {
            await pump(tester);

            final SemanticsNode scrollView = scrollViewNode(tester);
            final SemanticsNode wrapper = scrollView.parent!;
            final List<SemanticsNode> traversal = screenReaderTraversal(tester);
            if (isRightToLeft) {
              _expectPullexKey(wrapper, 1);
              final SemanticsData data = wrapper.getSemanticsData();
              expect(data.label, '');
              expect(data.actions, 0);
              expect(customActionLabels(wrapper), isEmpty);
              expect(traversal, isNot(contains(wrapper)));
            } else {
              expect(hasPullexSortKey(wrapper), isFalse,
                  reason: 'a left-to-right app needs no anchor');
            }

            bool isOfList(SemanticsNode node) =>
                identical(node, scrollView) || isInsideNode(node, scrollView);
            final SemanticsNode status = requireStatusNode(tester);
            final int statusIndex = traversal.indexOf(status);
            expect(statusIndex, isNonNegative);
            expect(traversal.take(statusIndex).where(isOfList), isEmpty,
                reason: 'a node of the list is read before the status');
            expect(isOfList(traversal[statusIndex + 1]), isTrue,
                reason: 'the status must be read just before the list');
          },
          variant: bothPlatforms,
        );
      });
    }

    testWidgets(
      'with an app bar inside the scroll view and initialRefresh, the status '
      'is read first, then the action node, then the app bar',
      (WidgetTester tester) async {
        final RefreshController controller =
            RefreshController(initialRefresh: true);
        addTearDown(controller.dispose);
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: controller,
          header: const BaseHeader(),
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
        await pumpUntil(
          tester,
          () => controller.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        await tester.pump();

        final List<SemanticsNode> traversal = screenReaderTraversal(tester);
        final int status = traversal.indexOf(requireStatusNode(tester));
        final int action = traversal.indexOf(refreshActionNode(tester));
        final int title = traversal
            .indexWhere((SemanticsNode node) => node.label.contains('Inbox'));
        final int firstItem = traversal
            .indexWhere((SemanticsNode node) => node.label == 'item 0');
        expect(requireStatusNode(tester).label, _refreshing);
        expect(status, 0, reason: 'the status is the first stop');
        expect(action, status + 1);
        expect(title, greaterThan(action));
        expect(firstItem, greaterThan(title));
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'nested refreshers each have their own status, and the inner action '
      'labels only the inner one',
      (WidgetTester tester) async {
        final RefreshController outer = RefreshController();
        final RefreshController inner = RefreshController();
        addTearDown(outer.dispose);
        addTearDown(inner.dispose);
        int outerCalls = 0;
        int innerCalls = 0;
        await pumpLocalizedApp(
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
        final Finder innerRefresher = find.byType(PullexRefresh).last;
        expect(liveRegionNodes(tester), hasLength(2));

        performCustomAction(
          tester,
          refreshActionNode(tester, of: innerRefresher),
          'Refresh comments',
        );
        await tester.pump(_afterMicrotasks);

        expect(inner.headerStatus, RefreshStatus.refreshing);
        expect(innerCalls, 1);
        expect(outer.headerStatus, RefreshStatus.idle);
        expect(outerCalls, 0);
        final SemanticsNode outerScrollView = scrollViewNode(tester);
        final List<SemanticsNode> regions = liveRegionNodes(tester);
        final SemanticsNode innerStatus = regions.singleWhere(
            (SemanticsNode node) => isInsideNode(node, outerScrollView));
        final SemanticsNode outerStatus = regions.singleWhere(
            (SemanticsNode node) => !isInsideNode(node, outerScrollView));
        expect(innerStatus.label, _refreshing);
        expect(outerStatus.label, '');
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'the action through a HeaderLinkProxy reads Refreshing…',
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
        await tester.pump(_afterMicrotasks);

        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(harness.refreshCalls, 1);
        expect(statusLabel(tester), _refreshing);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node language', () {
    testWidgets(
      'in an Arabic app the English fallback is tagged as English and read '
      'left to right',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          locale: const Locale('ar'),
          pullexLocalizations: false,
          textDirection: TextDirection.rtl,
        );
        await _startRefresh(harness);

        _expectEnglishFallback(
            requireStatusNode(tester).getSemanticsData(), _refreshing);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      "in an Arabic app an app's subclass of the English strings is tagged "
      "as English and read in the app's direction",
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        await pumpLocalizedApp(
          tester,
          PullexRefresh(controller: controller, child: _list()),
          locale: const Locale('ar'),
          textDirection: TextDirection.rtl,
          delegates: <LocalizationsDelegate<Object?>>[
            FixedStringsDelegate(_AppEnglishStrings()),
          ],
        );
        controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);

        final SemanticsData data = requireStatusNode(tester).getSemanticsData();
        expect(data.label, _refreshing);
        expect(data.textDirection, TextDirection.rtl);
        final List<StringAttribute> attributes =
            data.attributedLabel.attributes;
        expect(attributes, hasLength(1));
        expect((attributes.single as LocaleStringAttribute).locale,
            const Locale('en'));
      },
      variant: bothPlatforms,
    );

    testWidgets(
      "in an Arabic app the app's own translation has no language attribute "
      "and is read in the app's direction",
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        await pumpLocalizedApp(
          tester,
          PullexRefresh(
            controller: controller,
            // The translation has the refreshing text only, which the
            // built-in headers would not cope with.
            header: CustomHeader(
              builder: (BuildContext context, RefreshStatus? mode) =>
                  const SizedBox(height: 60),
            ),
            child: _list(),
          ),
          locale: const Locale('ar'),
          textDirection: TextDirection.rtl,
          delegates: <LocalizationsDelegate<Object?>>[
            FixedStringsDelegate(_ArabicStrings()),
          ],
        );
        controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);

        final SemanticsData data = requireStatusNode(tester).getSemanticsData();
        expect(data.label, _ArabicStrings.refreshing);
        expect(data.textDirection, TextDirection.rtl);
        expect(data.attributedLabel.attributes, isEmpty);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'in a Ukrainian app the status is Ukrainian, left to right, with no '
      'language attribute',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, locale: const Locale('uk'));
        await _startRefresh(harness);

        final SemanticsData data = requireStatusNode(tester).getSemanticsData();
        expect(data.label, 'Оновлюється…');
        expect(data.textDirection, TextDirection.ltr);
        expect(data.attributedLabel.attributes, isEmpty);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'switching the app language relabels the action node at once, keeps '
      'the status already shown and uses the new language from the next '
      'status',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        Widget refresher() => PullexRefresh(
              controller: controller,
              onRefresh: () {},
              child: _list(),
            );
        await pumpLocalizedApp(tester, refresher(), locale: const Locale('uk'));
        controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        expect(statusLabel(tester), 'Оновлюється…');
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        await pumpLocalizedApp(tester, refresher());
        await tester.pump();
        expect(refreshActionNode(tester).label, _refresh);
        expect(statusLabel(tester), 'Оновлюється…');

        controller.refreshCompleted();
        await tester.pump();

        expect(statusLabel(tester), _refreshCompleted);
        expect(journal.labels, <String?>['Оновлюється…', _refreshCompleted]);
        await pumpFor(tester, const Duration(seconds: 1), step: kSlowFrame);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node where announcements are off', () {
    testWidgets(
      'with announcements turned off no node is a live region or follows '
      'screen reader focus during a refresh and a load',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          enablePullUp: true,
          configuration: _flags(action: true, announce: false),
        );

        await _startRefresh(harness);
        expect(liveRegionNodes(tester), isEmpty);
        expect(nodesWithFocusActions(tester), isEmpty);
        harness.controller.refreshCompleted();
        await tester.pump();
        expect(nodesWithFocusActions(tester), isEmpty);
        await completeRefresh(harness);
        harness.controller.requestLoading(needMove: false);
        await tester.pump(_afterMicrotasks);
        harness.controller.loadNoData();
        await tester.pump();
        await tester.pump();

        expect(liveRegionNodes(tester), isEmpty);
        expect(nodesWithFocusActions(tester), isEmpty);
        expect(announcements(tester), isEmpty);
        await pumpFor(tester, const Duration(seconds: 1), step: kSlowFrame);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'on desktop no node is a live region or follows screen reader focus '
      'during a refresh',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);

        await _startRefresh(harness);
        expect(liveRegionNodes(tester), isEmpty);
        harness.controller.refreshCompleted();
        await tester.pump();

        expect(liveRegionNodes(tester), isEmpty);
        expect(nodesWithFocusActions(tester), isEmpty);
        expect(
          allSemanticsNodes(tester).where(hasPullexSortKey),
          isEmpty,
          reason: 'desktop gets neither node S nor the anchor',
        );
        await completeRefresh(harness);
      },
      variant: desktopPlatforms,
    );
  });
}

// An app's own English strings, as a subclass of the built-in ones.
class _AppEnglishStrings extends EnRefreshString {}

// An app's own translation that implements the strings from scratch.
class _ArabicStrings with RefreshString {
  _ArabicStrings() {
    refreshingText = refreshing;
  }

  static const String refreshing = 'جارٍ التحديث…';
}
