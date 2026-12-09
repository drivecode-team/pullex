import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../../helpers/indicator_visuals.dart';

// A screen reader keeps its focus on a semantics node by id. When a status
// change of BaseHeader or BaseFooter replaces the node that carries the
// status label, TalkBack and VoiceOver lose the focus, for example when
// moving the focus to the footer scrolls it into view and starts loading.
// The status cross-fade builds each status in its own subtree, so the label
// node must still survive every status change.

final RefreshString en = EnRefreshString();

/// The one semantics node, outside the status live region, whose label
/// contains [text].
SemanticsNode labelNode(WidgetTester tester, String text) {
  final List<SemanticsNode> nodes = <SemanticsNode>[
    for (final SemanticsNode node in allSemanticsNodes(tester))
      if (node.label.contains(text) && !isLiveRegionNode(node)) node,
  ];
  expect(nodes, hasLength(1),
      reason: 'one node labelled "$text", found '
          '${nodes.map((SemanticsNode node) => '#${node.id} "${node.label}"')}');
  return nodes.single;
}

/// Records the id of the node that carries each status label, in order.
class LabelNodeLog {
  LabelNodeLog(this.tester);

  final WidgetTester tester;

  final List<String> _entries = <String>[];

  final Set<int> _ids = <int>{};

  void record(String status, String label) {
    final SemanticsNode node = labelNode(tester, label);
    _entries.add('$status #${node.id}');
    _ids.add(node.id);
  }

  void expectOneNode() {
    expect(_ids, hasLength(1),
        reason: 'the status label moved to a new semantics node: $_entries');
  }
}

Future<void> settleFade(WidgetTester tester) => tester.pump(kStatusFadeSettle);

void main() {
  group('BaseHeader status label node', () {
    testWidgets(
      'keeps its semantics id from idle through canRefresh and refreshing to '
      'completed',
      (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        try {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
          );
          final LabelNodeLog log = LabelNodeLog(tester);

          final TestGesture gesture = await slowPull(tester, kPullBelowTrigger);
          await settleFade(tester);
          expect(harness.headerStatus, RefreshStatus.idle);
          log.record('idle', en.idleRefreshText!);

          for (int step = 0; step < 10; step++) {
            await gesture.moveBy(
                dragTowardsHeader(AxisDirection.down, kPullToRefresh / 10));
            await tester.pump(kFrame);
          }
          await settleFade(tester);
          expect(harness.headerStatus, RefreshStatus.canRefresh);
          log.record('canRefresh', en.canRefreshText!);

          await release(tester, gesture);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.refreshing,
            harness: harness,
          );
          await settleFade(tester);
          log.record('refreshing', en.refreshingText!);

          harness.controller.refreshCompleted();
          await tester.pump();
          await settleFade(tester);
          expect(harness.headerStatus, RefreshStatus.completed);
          log.record('completed', en.refreshCompleteText!);

          log.expectOneNode();

          await returnHeaderToIdle(harness);
        } finally {
          semantics.dispose();
        }
      },
      variant: bothPlatforms,
    );
  });

  group('BaseFooter status label node', () {
    for (final bool withOnClick in <bool>[false, true]) {
      final String footerKind = withOnClick ? 'with' : 'without';
      testWidgets(
        'keeps its semantics id from idle to loading and back to idle '
        '$footerKind onClick',
        (WidgetTester tester) async {
          final SemanticsHandle semantics = tester.ensureSemantics();
          try {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              footer: BaseFooter(onClick: withOnClick ? () {} : null),
              enablePullUp: true,
              itemCount: 3,
            );
            final LabelNodeLog log = LabelNodeLog(tester);
            await settleFade(tester);
            log.record('idle', en.idleLoadingText!);

            await showFooterStatus(harness, LoadStatus.loading);
            log.record('loading', en.loadingText!);

            await showFooterStatus(harness, LoadStatus.idle);
            log.record('idle', en.idleLoadingText!);

            log.expectOneNode();

            await returnFooterToIdle(harness);
          } finally {
            semantics.dispose();
          }
        },
        variant: bothPlatforms,
      );
    }
  });
}
