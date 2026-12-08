@TestOn('browser')
@Tags(<String>['web'])
library;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/platforms.dart';
import '../helpers/pump_refresher.dart';
import '../helpers/pump_until.dart';
import '../helpers/semantics.dart';
import '../helpers/status_node.dart';

// The web engine passes live regions to screen readers but drops custom
// semantics actions, so a web app gets the status live region and no refresh
// action node. These tests run in a browser, where kIsWeb is true whatever
// platform the variant reports.

const String _refreshing = 'Refreshing…';
const String _refreshCompleted = 'Refresh completed';

const Duration _afterMicrotasks = Duration.zero;

void _expectNoRefreshAction(WidgetTester tester) {
  for (final SemanticsNode node in allSemanticsNodes(tester)) {
    expect(customActionLabels(node), isEmpty,
        reason: 'node #${node.id} "${node.label}" offers a custom action, '
            'which the web engine drops');
  }
  final SemanticsNode? wrapper = scrollViewNode(tester).parent;
  if (wrapper != null) {
    expect(wrapper.getSemanticsData().hasAction(SemanticsAction.tap), isFalse,
        reason: 'the list must not be wrapped in a refresh action node');
  }
}

void main() {
  group('Status node on the web', () {
    testWidgets(
      'is there with no refresh action node',
      (WidgetTester tester) async {
        await pumpRefresher(tester);

        final SemanticsNode status = requireStatusNode(tester);
        expect(status.label, '');
        expect(status.getSemanticsData().actions, 0);
        expect(liveRegionNodes(tester), hasLength(1));
        _expectNoRefreshAction(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'reads Refreshing…, then Refresh completed for 2000 ms, then clears',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        harness.controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        expect(statusLabel(tester), _refreshing);
        harness.controller.refreshCompleted();
        await tester.pump();
        expect(statusLabel(tester), _refreshCompleted);
        await tester.pump(kStatusResultHold - const Duration(milliseconds: 1));
        expect(statusLabel(tester), _refreshCompleted);
        await tester.pump(const Duration(milliseconds: 1));

        expect(statusLabel(tester), '');
        expect(
            journal.labels, <String?>['', _refreshing, _refreshCompleted, '']);
        expect(announcements(tester), isEmpty);
        _expectNoRefreshAction(tester);
        await pumpFor(tester, const Duration(seconds: 1));
      },
      variant: bothPlatforms,
    );

    for (final TextDirection direction in TextDirection.values) {
      final bool isRightToLeft = direction == TextDirection.rtl;
      testWidgets(
        'is read just before the list in a ${direction.name} app, '
        '${isRightToLeft ? 'kept there by an anchor that is no focus stop' : 'with no anchor'}',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, textDirection: direction);
          harness.controller.requestRefresh(needMove: false);
          await tester.pump(_afterMicrotasks);
          expect(statusLabel(tester), _refreshing);

          final SemanticsNode scrollView = scrollViewNode(tester);
          final SemanticsNode wrapper = scrollView.parent!;
          final List<SemanticsNode> traversal = screenReaderTraversal(tester);
          if (isRightToLeft) {
            final SemanticsSortKey? key = wrapper.sortKey;
            expect(key, isA<OrdinalSortKey>());
            expect((key! as OrdinalSortKey).name, kPullexSortKeyName);
            expect((key as OrdinalSortKey).order, 1);
            final SemanticsData data = wrapper.getSemanticsData();
            expect(data.label, '');
            expect(data.actions, 0);
            expect(traversal, isNot(contains(wrapper)));
          } else {
            expect(hasPullexSortKey(wrapper), isFalse,
                reason: 'a left-to-right app needs no anchor');
          }
          bool isOfList(SemanticsNode node) =>
              identical(node, scrollView) || isInsideNode(node, scrollView);
          final int statusIndex = traversal.indexOf(requireStatusNode(tester));
          expect(statusIndex, isNonNegative);
          expect(traversal.take(statusIndex).where(isOfList), isEmpty);
          expect(isOfList(traversal[statusIndex + 1]), isTrue);
          await completeRefresh(harness);
          await tester.pump(kStatusResultHold);
        },
        variant: bothPlatforms,
      );
    }
  });
}
