import 'package:flutter/material.dart' show Icons;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../../helpers/status_node.dart';

const String idlePrompt = 'Pull up to load more';
const String noMore = 'No more data';

Finder inFooter(Finder matching) => find.descendant(
      of: findFooter().first,
      matching: matching,
      skipOffstage: false,
    );

SemanticsNode footerNodeOf(WidgetTester tester, Finder content) =>
    tester.getSemantics(inFooter(content));

Future<void> withSemantics(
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

// A jump, unlike a drag or a fling, ends without starting a load, so the
// footer is on screen and idle.
Future<RefreshHarness> pumpIdleFooterOnScreen(
  WidgetTester tester, {
  required Widget footer,
  ConfigurationWrapper? configuration,
  double textScale = 1.0,
}) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    header: const BaseHeader(),
    footer: footer,
    enablePullUp: true,
    configuration: configuration,
    textScale: textScale,
  );
  harness.position.jumpTo(harness.position.maxScrollExtent);
  await tester.pump();
  expect(harness.footerStatus, LoadStatus.idle, reason: harness.describe());
  expect(visibleFooterExtent(tester), greaterThan(0),
      reason: 'the footer must be on screen, otherwise this test checks '
          'nothing');
  return harness;
}

// Ends a load with no more data and brings the footer back on screen.
Future<RefreshHarness> pumpNoMoreFooterOnScreen(
  WidgetTester tester, {
  required Widget footer,
  RefreshController? controller,
}) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    controller: controller,
    header: const BaseHeader(),
    footer: footer,
    enablePullUp: true,
  );
  await startLoading(tester, harness);
  await completeLoad(harness, to: LoadStatus.noMore);
  harness.position.jumpTo(harness.position.maxScrollExtent);
  await tester.pump();
  expect(harness.footerStatus, LoadStatus.noMore, reason: harness.describe());
  expect(visibleFooterExtent(tester), greaterThan(0),
      reason: 'the footer must be on screen, otherwise this test checks '
          'nothing');
  return harness;
}

Future<void> startLoading(WidgetTester tester, RefreshHarness harness) async {
  await flingToEnd(tester);
  expect(harness.footerStatus, LoadStatus.loading, reason: harness.describe());
  expect(visibleFooterExtent(tester), greaterThan(0),
      reason: 'the footer must be on screen, otherwise this test checks '
          'nothing');
}

class ContentProbe extends StatefulWidget {
  const ContentProbe({super.key});

  @override
  State<ContentProbe> createState() => ContentProbeState();
}

class ContentProbeState extends State<ContentProbe> {
  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 60,
      child: Center(child: Text(idlePrompt)),
    );
  }
}

class ProbeButton extends StatelessWidget {
  const ProbeButton(this.label, this.onTap, {super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        excludeFromSemantics: true,
        child: SizedBox(width: 100, height: 48, child: Text(label)),
      ),
    );
  }
}

void main() {
  group('LoadIndicator', () {
    group('with onClick', () {
      for (final double textScale in <double>[1.0, 2.0]) {
        testWidgets(
          'BaseFooter is one button node labelled with its text and at least '
          '48 px tall at text scale $textScale',
          (WidgetTester tester) async {
            await withSemantics(tester, () async {
              await pumpIdleFooterOnScreen(
                tester,
                footer: BaseFooter(onClick: () {}),
                textScale: textScale,
              );

              final SemanticsNode node =
                  footerNodeOf(tester, find.text(idlePrompt));
              expect(
                node,
                semanticsWith(
                  label: idlePrompt,
                  isButton: true,
                  hasTapAction: true,
                ),
              );
              // The tap target guidelines skip a node that touches the edge
              // of the scroll view, which the footer at the end always does,
              // so they cannot vouch for its height.
              expect(node.rect.height, greaterThanOrEqualTo(48));
              await expectLater(
                  tester, meetsGuideline(androidTapTargetGuideline));
              await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
              await expectLater(
                  tester, meetsGuideline(labeledTapTargetGuideline));
            });
          },
          variant: bothPlatforms,
        );
      }

      testWidgets(
        'the traversal order has one footer node and no unlabelled tap node',
        (WidgetTester tester) async {
          await withSemantics(tester, () async {
            await pumpIdleFooterOnScreen(
              tester,
              footer: BaseFooter(onClick: () {}),
            );

            final List<SemanticsNode> traversal =
                tester.semantics.simulatedAccessibilityTraversal().toList();
            final List<SemanticsNode> footerNodes = <SemanticsNode>[
              for (final SemanticsNode node in traversal)
                if (node.label.contains(idlePrompt)) node,
            ];
            expect(footerNodes, hasLength(1));
            expect(
              footerNodes.single,
              same(footerNodeOf(tester, find.text(idlePrompt))),
            );
            expect(
              <String>[
                for (final SemanticsNode node in traversal)
                  if (node.label.isEmpty &&
                      node.getSemanticsData().hasAction(SemanticsAction.tap))
                    '#${node.id} ${node.rect}',
              ],
              isEmpty,
            );
          });
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'a semantics tap on the focused button that starts a load puts '
        'Loading… on the one status live region once, and the footer is no '
        'live region',
        (WidgetTester tester) async {
          await withSemantics(tester, () async {
            late final RefreshHarness harness;
            harness = await pumpIdleFooterOnScreen(
              tester,
              footer: BaseFooter(
                onClick: () => harness.controller.requestLoading(
                  needMove: false,
                ),
              ),
            );
            final StatusLabelJournal journal =
                StatusLabelJournal.attach(tester);
            final SemanticsNode button =
                footerNodeOf(tester, find.text(idlePrompt));
            performAccessibilityFocus(tester, button);

            performTap(tester, button);
            await tester.pump(Duration.zero);
            await pumpFor(tester, const Duration(milliseconds: 500));

            expect(harness.footerStatus, LoadStatus.loading,
                reason: harness.describe());
            expect(liveRegionNodes(tester), hasLength(1));
            final SemanticsNode footer =
                footerNodeOf(tester, find.text('Loading…'));
            expect(isLiveRegionNode(footer), isFalse,
                reason: 'the footer would be a second source of Loading…');
            expect(statusLabel(tester), 'Loading…');
            expect(
              journal.labels.where((String? label) => label == 'Loading…'),
              hasLength(1),
              reason: 'status labels: ${journal.labels}',
            );
            expect(announcements(tester), isEmpty);

            await completeLoad(harness);
            expect(statusLabel(tester), '');
            expect(
              journal.labels.where((String? label) => label == 'Loading…'),
              hasLength(1),
            );
            expect(announcements(tester), isEmpty);
          });
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'a semantics tap calls onClick once while loading',
        (WidgetTester tester) async {
          int clicks = 0;
          await withSemantics(tester, () async {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              header: const BaseHeader(),
              footer: BaseFooter(onClick: () => clicks++),
              enablePullUp: true,
            );
            await startLoading(tester, harness);

            final SemanticsNode node =
                footerNodeOf(tester, find.text('Loading…'));
            expect(
              node,
              semanticsWith(
                label: 'Loading…',
                isButton: true,
                hasTapAction: true,
              ),
            );
            performTap(tester, node);
            await tester.pump();

            expect(clicks, 1);
            expect(harness.footerStatus, LoadStatus.loading);
            await completeLoad(harness);
          });
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'a semantics tap calls onClick once at rest, after a failure and with '
        'no more data',
        (WidgetTester tester) async {
          int clicks = 0;
          await withSemantics(tester, () async {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              header: const BaseHeader(),
              footer: BaseFooter(onClick: () => clicks++),
              enablePullUp: true,
            );
            final Map<LoadStatus, String> labels = <LoadStatus, String>{
              LoadStatus.idle: idlePrompt,
              LoadStatus.failed: 'Load failed',
              LoadStatus.noMore: 'No more data',
            };
            for (final MapEntry<LoadStatus, String> entry in labels.entries) {
              await startLoading(tester, harness);
              await completeLoad(harness, to: entry.key);
              harness.position.jumpTo(harness.position.maxScrollExtent);
              await tester.pump();
              expect(harness.footerStatus, entry.key,
                  reason: harness.describe());
              expect(visibleFooterExtent(tester), greaterThan(0),
                  reason: 'the footer must be on screen in ${entry.key}');

              final SemanticsNode node =
                  footerNodeOf(tester, find.text(entry.value));
              expect(
                node,
                semanticsWith(
                  label: entry.value,
                  isButton: true,
                  hasTapAction: true,
                ),
                reason: '${entry.key}',
              );
              clicks = 0;
              performTap(tester, node);
              await tester.pump();
              expect(clicks, 1, reason: '${entry.key}');

              if (entry.key == LoadStatus.noMore) {
                harness.controller.resetNoData();
              }
              harness.position.jumpTo(0);
              await pumpFor(tester, const Duration(milliseconds: 500));
            }
          });
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'CustomFooter with a labelled icon only is one button node with the '
        'icon label',
        (WidgetTester tester) async {
          int clicks = 0;
          await withSemantics(tester, () async {
            await pumpIdleFooterOnScreen(
              tester,
              footer: CustomFooter(
                onClick: () => clicks++,
                builder: (BuildContext context, LoadStatus? mode) =>
                    const SizedBox(
                  height: 60,
                  child: Center(
                    child: Icon(Icons.refresh, semanticLabel: 'Load more'),
                  ),
                ),
              ),
            );

            final SemanticsNode node = footerNodeOf(tester, find.byType(Icon));
            expect(
              node,
              semanticsWith(
                label: 'Load more',
                isButton: true,
                hasTapAction: true,
              ),
            );
            expect(
              tester.semantics.simulatedAccessibilityTraversal().where(
                  (SemanticsNode node) => node.label.contains('Load more')),
              hasLength(1),
            );
            performTap(tester, node);
            await tester.pump();
            expect(clicks, 1);
            await expectLater(
                tester, meetsGuideline(labeledTapTargetGuideline));
          });
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'a tap on the footer calls onClick once and does not reach a parent '
        'GestureDetector',
        (WidgetTester tester) async {
          int clicks = 0;
          int parentTaps = 0;
          await pumpIdleFooterOnScreen(
            tester,
            footer: BaseFooter(onClick: () => clicks++),
            configuration: (Widget child) => GestureDetector(
              onTap: () => parentTaps++,
              child: child,
            ),
          );

          await tester.tap(inFooter(find.text(idlePrompt)));
          await tester.pump();

          expect(clicks, 1);
          expect(parentTaps, 0);
        },
        variant: bothPlatforms,
      );
    });

    group('without onClick', () {
      testWidgets(
        'BaseFooter keeps its label and has neither a tap action nor the '
        'button flag',
        (WidgetTester tester) async {
          await withSemantics(tester, () async {
            await pumpIdleFooterOnScreen(tester, footer: const BaseFooter());

            expect(
              footerNodeOf(tester, find.text(idlePrompt)),
              semanticsWith(
                label: idlePrompt,
                isButton: false,
                hasTapAction: false,
              ),
            );
          });
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'BaseFooter has no tap action while loading',
        (WidgetTester tester) async {
          await withSemantics(tester, () async {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              header: const BaseHeader(),
              footer: const BaseFooter(),
              enablePullUp: true,
            );
            await startLoading(tester, harness);

            expect(
              footerNodeOf(tester, find.text('Loading…')),
              semanticsWith(
                label: 'Loading…',
                isButton: false,
                hasTapAction: false,
              ),
            );
            await completeLoad(harness);
          });
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'a tap on the footer does not reach a parent GestureDetector, as in '
        '1.0',
        (WidgetTester tester) async {
          int parentTaps = 0;
          await pumpIdleFooterOnScreen(
            tester,
            footer: const BaseFooter(),
            configuration: (Widget child) => GestureDetector(
              onTap: () => parentTaps++,
              child: child,
            ),
          );

          await tester.tap(inFooter(find.text(idlePrompt)));
          await tester.pump();

          expect(parentTaps, 0);
        },
        variant: bothPlatforms,
      );
    });

    testWidgets(
      'adding and removing onClick keeps the state of the footer content',
      (WidgetTester tester) async {
        CustomFooter footer({VoidCallback? onClick}) => CustomFooter(
              onClick: onClick,
              builder: (BuildContext context, LoadStatus? mode) =>
                  const ContentProbe(),
            );

        await withSemantics(tester, () async {
          final RefreshHarness harness =
              await pumpIdleFooterOnScreen(tester, footer: footer());
          final ContentProbeState initial =
              tester.state(inFooter(find.byType(ContentProbe)));

          await harness.rebuild(footer: footer(onClick: () {}));
          expect(
            footerNodeOf(tester, find.text(idlePrompt)),
            semanticsWith(isButton: true, hasTapAction: true),
          );
          expect(
            tester.state(inFooter(find.byType(ContentProbe))),
            same(initial),
            reason: 'adding onClick re-created the footer content',
          );

          await harness.rebuild(footer: footer());
          expect(
            footerNodeOf(tester, find.text(idlePrompt)),
            semanticsWith(isButton: false, hasTapAction: false),
          );
          expect(
            tester.state(inFooter(find.byType(ContentProbe))),
            same(initial),
            reason: 'removing onClick re-created the footer content',
          );
        });
      },
      variant: bothPlatforms,
    );

    group('with no more data', () {
      testWidgets(
        'BaseFooter with onClick stays one button node, and a semantics tap '
        'and a tap each call onClick once',
        (WidgetTester tester) async {
          int clicks = 0;
          await withSemantics(tester, () async {
            await pumpNoMoreFooterOnScreen(
              tester,
              footer: BaseFooter(onClick: () => clicks++),
            );

            final SemanticsNode node = footerNodeOf(tester, find.text(noMore));
            expect(
              node,
              semanticsWith(label: noMore, isButton: true, hasTapAction: true),
            );
            expect(
              tester.semantics.simulatedAccessibilityTraversal().where(
                  (SemanticsNode node) =>
                      node.label.contains(noMore) && !isLiveRegionNode(node)),
              hasLength(1),
            );

            performTap(tester, node);
            await tester.pump();
            expect(clicks, 1);

            clicks = 0;
            await tester.tap(inFooter(find.text(noMore)));
            await tester.pump();
            expect(clicks, 1);

            await expectLater(
                tester, meetsGuideline(androidTapTargetGuideline));
            await expectLater(
                tester, meetsGuideline(labeledTapTargetGuideline));
          });
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'rebuilding with onClick null removes the button and the tap and '
        'keeps the content, until onClick returns with more data',
        (WidgetTester tester) async {
          int clicks = 0;
          await withSemantics(tester, () async {
            final RefreshHarness harness = await pumpNoMoreFooterOnScreen(
              tester,
              footer: BaseFooter(onClick: () => clicks++),
            );
            final Element content = tester.element(inFooter(find.text(noMore)));

            await harness.rebuild(footer: const BaseFooter());
            expect(
              footerNodeOf(tester, find.text(noMore)),
              semanticsWith(
                label: noMore,
                isButton: false,
                hasTapAction: false,
              ),
            );
            expect(
              tester.element(inFooter(find.text(noMore))),
              same(content),
              reason: 'removing onClick re-created the footer content',
            );
            await tester.tap(inFooter(find.text(noMore)));
            await tester.pump();
            expect(clicks, 0);

            harness.controller.resetNoData();
            await harness.rebuild(footer: BaseFooter(onClick: () => clicks++));
            expect(harness.footerStatus, LoadStatus.idle);
            final SemanticsNode node =
                footerNodeOf(tester, find.text(idlePrompt));
            expect(node, semanticsWith(isButton: true, hasTapAction: true));
            performTap(tester, node);
            await tester.pump();
            expect(clicks, 1);
          });
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'a semantics tap on a footer whose onClick requests loading starts a '
        'load, as a tap did in 1.0',
        (WidgetTester tester) async {
          final RefreshController controller = RefreshController();
          addTearDown(controller.dispose);
          await withSemantics(tester, () async {
            final RefreshHarness harness = await pumpNoMoreFooterOnScreen(
              tester,
              controller: controller,
              footer: BaseFooter(onClick: () => controller.requestLoading()),
            );
            final int loadsBefore = harness.loadCalls;

            performTap(tester, footerNodeOf(tester, find.text(noMore)));
            await pumpFor(tester, kRequestLoadingSettle + kFrame);

            expect(harness.footerStatus, LoadStatus.loading,
                reason: harness.describe());
            expect(harness.loadCalls - loadsBefore, 1);
            await completeLoad(harness);
          });
        },
        variant: bothPlatforms,
      );
    });

    for (final bool withOnClick in <bool>[false, true]) {
      testWidgets(
        'buttons inside a CustomFooter stay separate items '
        '${withOnClick ? 'with' : 'without'} onClick',
        (WidgetTester tester) async {
          final List<String> calls = <String>[];
          await withSemantics(tester, () async {
            await pumpIdleFooterOnScreen(
              tester,
              footer: CustomFooter(
                onClick: withOnClick ? () => calls.add('onClick') : null,
                builder: (BuildContext context, LoadStatus? mode) => SizedBox(
                  height: 60,
                  child: Row(
                    children: <Widget>[
                      ProbeButton('Retry', () => calls.add('retry')),
                      ProbeButton('Report', () => calls.add('report')),
                    ],
                  ),
                ),
              ),
            );
            final SemanticsNode retry = tester.getSemantics(find.text('Retry'));
            final SemanticsNode report =
                tester.getSemantics(find.text('Report'));
            expect(report, isNot(same(retry)));
            expect(report.label, 'Report');

            performTap(tester, report);
            await tester.pump();

            expect(calls, <String>['report']);
          });
        },
        variant: bothPlatforms,
      );
    }
  });
}
