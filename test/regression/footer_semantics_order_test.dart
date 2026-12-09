import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';
import '../helpers/status_node.dart';

const String _footerLabel = 'Pull up to load more';

Future<List<String>> _labelsInReadingOrder(WidgetTester tester) async {
  final SemanticsHandle semantics = tester.ensureSemantics();
  try {
    await tester.pump();
    return <String>[
      for (final SemanticsNode node in screenReaderTraversal(tester))
        if (node.label.isNotEmpty) node.label,
    ];
  } finally {
    semantics.dispose();
  }
}

Widget _list(int itemCount) {
  return ListView.builder(
    itemCount: itemCount,
    itemExtent: 50,
    itemBuilder: (BuildContext context, int index) => Text('item $index'),
  );
}

Future<RefreshHarness> _pumpLongList(WidgetTester tester) {
  return pumpRefresher(
    tester,
    enablePullUp: true,
    footer: BaseFooter(onClick: () {}),
    itemCount: 30,
  );
}

// Holds a semantics handle for [body]; it has to be disposed before the test
// ends, which a tear-down is not.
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

// Scrolls to the end of the list and moves screen reader focus onto the
// footer. The caller holds the semantics handle.
Future<SemanticsNode> _focusFooterAtEnd(
  WidgetTester tester,
  RefreshHarness harness,
) async {
  final ScrollPosition position = harness.position;
  position.jumpTo(position.maxScrollExtent);
  await tester.pump();
  final SemanticsNode footer = tester.getSemantics(find.text(_footerLabel));
  performAccessibilityFocus(tester, footer);
  await tester.pump();
  return footer;
}

void main() {
  group('A footer below a list longer than the viewport', () {
    testWidgets(
      'is not read before the rows built below the fold',
      (WidgetTester tester) async {
        await _pumpLongList(tester);

        final List<String> labels = await _labelsInReadingOrder(tester);
        final List<String> rows =
            labels.where((String label) => label.startsWith('item ')).toList();
        expect(rows.length, greaterThan(16),
            reason: 'the rows in the cache area below the fold are read too');
        final int footerIndex = labels.indexOf(_footerLabel);
        if (footerIndex != -1) {
          expect(footerIndex, greaterThan(labels.indexOf(rows.last)),
              reason: 'reading order: $labels');
        }
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'is read after the last row once it is built in the cache area',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpLongList(tester);
        harness.position.jumpTo(600);
        await tester.pump();

        final List<String> labels = await _labelsInReadingOrder(tester);
        expect(labels, contains(_footerLabel), reason: '$labels');
        expect(labels.indexOf(_footerLabel),
            greaterThan(labels.indexOf('item 29')),
            reason: 'reading order: $labels');
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'is read after the last row at the end of the list',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpLongList(tester);
        final ScrollPosition position = harness.position;
        position.jumpTo(position.maxScrollExtent);
        await tester.pump();

        final List<String> labels = await _labelsInReadingOrder(tester);
        expect(labels, contains(_footerLabel), reason: '$labels');
        expect(labels.indexOf(_footerLabel),
            greaterThan(labels.indexOf('item 29')),
            reason: 'reading order: $labels');
      },
      variant: bothPlatforms,
    );
  });

  group('A footer in the cache area of another axis', () {
    for (final Axis axis in Axis.values) {
      for (final bool reverse in <bool>[false, true]) {
        testWidgets(
          'is read next to the last row (${axis.name}, reverse: $reverse)',
          (WidgetTester tester) async {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              enablePullUp: true,
              scrollDirection: axis,
              reverse: reverse,
              child: ListView.builder(
                scrollDirection: axis,
                itemCount: 30,
                itemExtent: 50,
                itemBuilder: (BuildContext context, int index) =>
                    Text('item $index'),
              ),
              footer: CustomFooter(
                height: 60,
                builder: (BuildContext context, LoadStatus? mode) => SizedBox(
                  width: axis == Axis.horizontal ? 60 : null,
                  height: axis == Axis.vertical ? 60 : null,
                  child: const Text(_footerLabel),
                ),
              ),
            );
            // The footer starts 100 px past the end of the viewport, inside
            // the cache area.
            final ScrollPosition position = harness.position;
            position.jumpTo(position.maxScrollExtent - 160);
            await tester.pump();

            final List<String> labels = await _labelsInReadingOrder(tester);
            final int footerIndex = labels.indexOf(_footerLabel);
            expect(footerIndex, isNot(-1), reason: '$labels');
            // Reading follows the screen, so on a reversed axis the footer
            // comes just before the last row instead of just after it.
            expect(labels.indexOf('item 29'), footerIndex + (reverse ? 1 : -1),
                reason: 'reading order: $labels');
          },
          variant: bothPlatforms,
        );
      }
    }
  });

  group('A tap-to-load footer focused by a screen reader', () {
    testWidgets(
      'stays in the semantics tree when the load moves it past the cache '
      'area, and leaves it once the focus moves on',
      (WidgetTester tester) async {
        await _withSemantics(tester, () async {
          late final RefreshHarness harness;
          harness = await pumpRefresher(
            tester,
            enablePullUp: true,
            footer: BaseFooter(
              onClick: () => harness.controller.requestLoading(needMove: false),
            ),
          );
          final SemanticsNode footer = await _focusFooterAtEnd(tester, harness);
          performTap(tester, footer);
          await tester.pump(Duration.zero);
          await pumpFor(tester, const Duration(milliseconds: 500));
          expect(harness.footerStatus, LoadStatus.loading,
              reason: harness.describe());

          // A page of 15 rows puts the footer 750 px below the viewport, past
          // the 250 px cache area.
          await harness.rebuild(child: _list(45));
          await completeLoad(harness);

          expect(footer.attached, isTrue,
              reason: 'VoiceOver moves the focus of a removed node to the '
                  'first element of the screen');
          performAccessibilityBlur(tester, footer);
          await tester.pump();
          expect(footer.attached, isFalse,
              reason: 'an unfocused footer past the cache area is not read');
        });
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'without onClick is no focus stop and leaves the tree past the cache '
      'area',
      (WidgetTester tester) async {
        await _withSemantics(tester, () async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            enablePullUp: true,
            footer: const BaseFooter(),
          );
          final SemanticsNode footer = await _focusFooterAtEnd(tester, harness);
          expect(hasFocusActions(footer), isFalse);

          harness.position.jumpTo(0);
          await tester.pump();

          expect(footer.attached, isFalse);
        });
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'leaves the tree past the cache area once the focus moves on after '
      'onClick is removed',
      (WidgetTester tester) async {
        await _withSemantics(tester, () async {
          final RefreshHarness harness = await _pumpLongList(tester);
          final SemanticsNode footer = await _focusFooterAtEnd(tester, harness);

          await harness.rebuild(footer: const BaseFooter());
          harness.position.jumpTo(0);
          await tester.pump();
          expect(footer.attached, isTrue);
          performAccessibilityBlur(tester, footer);
          await tester.pump();

          expect(footer.attached, isFalse);
        });
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'is not read past the cache area after it hid in a short list',
      (WidgetTester tester) async {
        await _withSemantics(tester, () async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            enablePullUp: true,
            footer: BaseFooter(onClick: () {}),
            configuration: (Widget child) => RefreshConfiguration(
              hideFooterWhenNotFull: true,
              child: child,
            ),
          );
          final SemanticsNode footer = await _focusFooterAtEnd(tester, harness);

          await harness.rebuild(child: _list(5));
          await tester.pump();
          expect(footer.attached, isFalse,
              reason: 'a hidden footer has no node to keep');
          // The node is gone, so a blur from the platform reaches nothing.
          performAccessibilityBlur(tester, footer);
          await harness.rebuild(child: _list(30));
          harness.position.jumpTo(0);
          await tester.pump();

          final List<String> labels = await _labelsInReadingOrder(tester);
          expect(labels, isNot(contains(_footerLabel)),
              reason: 'reading order: $labels');
        });
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'is not read past the cache area after it hid in a short horizontal '
      'list',
      (WidgetTester tester) async {
        Widget horizontalList(int itemCount) => ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: itemCount,
              itemExtent: 50,
              itemBuilder: (BuildContext context, int index) =>
                  Text('item $index'),
            );

        await _withSemantics(tester, () async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            enablePullUp: true,
            scrollDirection: Axis.horizontal,
            child: horizontalList(30),
            footer: CustomFooter(
              height: 60,
              onClick: () {},
              builder: (BuildContext context, LoadStatus? mode) =>
                  const SizedBox(width: 60, child: Text(_footerLabel)),
            ),
            configuration: (Widget child) => RefreshConfiguration(
              hideFooterWhenNotFull: true,
              child: child,
            ),
          );
          final SemanticsNode footer = await _focusFooterAtEnd(tester, harness);

          await harness.rebuild(child: horizontalList(5));
          await tester.pump();
          performAccessibilityBlur(tester, footer);
          await harness.rebuild(child: horizontalList(30));
          harness.position.jumpTo(0);
          await tester.pump();

          final List<String> labels = await _labelsInReadingOrder(tester);
          expect(labels, isNot(contains(_footerLabel)),
              reason: 'reading order: $labels');
        });
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'is not read past the cache area after semantics turned off and on',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpLongList(tester);
        await _withSemantics(tester, () async {
          await _focusFooterAtEnd(tester, harness);
        });
        await tester.pump();

        await _withSemantics(tester, () async {
          harness.position.jumpTo(0);
          await tester.pump();

          final List<String> labels = await _labelsInReadingOrder(tester);
          expect(labels, isNot(contains(_footerLabel)),
              reason: 'reading order: $labels');
        });
      },
      variant: bothPlatforms,
      // Otherwise the test holds semantics on throughout.
      semanticsEnabled: false,
    );

    for (final bool removeRefresher in <bool>[true, false]) {
      testWidgets(
        'can be removed with its '
        '${removeRefresher ? 'refresher' : 'footer'}, and a new footer past '
        'the cache area is not read',
        (WidgetTester tester) async {
          await _withSemantics(tester, () async {
            final RefreshHarness harness = await _pumpLongList(tester);
            final SemanticsNode footer =
                await _focusFooterAtEnd(tester, harness);

            if (removeRefresher) {
              await harness.unmount();
            } else {
              await harness.rebuild(enablePullUp: false);
            }
            // The platform may still report the end of the focus on the
            // removed node.
            performAccessibilityBlur(tester, footer);
            await tester.pump();
            expect(tester.takeException(), isNull);

            if (!removeRefresher) {
              harness.position.jumpTo(0);
            }
            await harness.rebuild(enablePullUp: true);
            expect(tester.takeException(), isNull);
            expect(harness.position.pixels, 0);
            expect(await _labelsInReadingOrder(tester),
                isNot(contains(_footerLabel)));
          });
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'survives the disposal of its controller and leaves the tree once the '
      'focus moves on',
      (WidgetTester tester) async {
        await _withSemantics(tester, () async {
          final RefreshController controller = RefreshController();
          addTearDown(controller.dispose);
          final RefreshHarness harness = await pumpRefresher(
            tester,
            controller: controller,
            enablePullUp: true,
            footer: BaseFooter(onClick: () {}),
          );
          final ScrollPosition position = harness.position;
          final SemanticsNode footer = await _focusFooterAtEnd(tester, harness);

          controller.dispose();
          await tester.pump();
          position.jumpTo(0);
          await tester.pump();
          expect(footer.attached, isTrue);
          performAccessibilityBlur(tester, footer);
          await tester.pump();

          expect(tester.takeException(), isNull);
          expect(footer.attached, isFalse);
        });
      },
      variant: bothPlatforms,
    );

    for (final bool pullDown in <bool>[false, true]) {
      for (final bool focused in <bool>[false, true]) {
        testWidgets(
          'does not change a ${pullDown ? 'pull-down' : 'requestRefresh'} '
          'refresh that resets the list (focused: $focused)',
          (WidgetTester tester) async {
            await _withSemantics(tester, () async {
              late final RefreshHarness harness;
              harness = await pumpRefresher(
                tester,
                enablePullUp: true,
                footer: BaseFooter(
                  onClick: () =>
                      harness.controller.requestLoading(needMove: false),
                ),
                child: _list(45),
              );
              final SemanticsNode? footer =
                  focused ? await _focusFooterAtEnd(tester, harness) : null;
              harness.clearLogs();

              if (pullDown) {
                harness.position.jumpTo(0);
                await tester.pump();
                await pull(tester, kPullToRefresh);
              } else {
                harness.controller.requestRefresh();
              }
              await pumpUntil(
                tester,
                () => harness.headerStatus == RefreshStatus.refreshing,
                harness: harness,
              );
              await harness.rebuild(child: _list(30));
              await completeRefresh(harness);

              harness.expectHeaderLog(<RefreshStatus>[
                if (pullDown) RefreshStatus.canRefresh,
                RefreshStatus.refreshing,
                RefreshStatus.completed,
                RefreshStatus.idle,
              ]);
              harness.expectFooterLog(<LoadStatus>[]);
              expect(harness.refreshCalls, 1, reason: harness.describe());
              expect(harness.loadCalls, 0, reason: harness.describe());
              expect(harness.position.pixels, 0);

              if (footer != null) {
                expect(footer.attached, isTrue);
                performAccessibilityBlur(tester, footer);
                await tester.pump();
              }
              final List<String> labels = await _labelsInReadingOrder(tester);
              expect(labels, isNot(contains(_footerLabel)),
                  reason: 'reading order: $labels');
              expect(labels, contains('item 16'),
                  reason: 'reading order: $labels');
            });
          },
          variant: bothPlatforms,
        );
      }
    }
  });
}
