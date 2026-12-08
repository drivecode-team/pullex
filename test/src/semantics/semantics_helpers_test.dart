import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/platforms.dart';
import '../../helpers/semantics.dart';

const Key _rootKey = ValueKey<String>('root');

Future<void> _pumpPlain(WidgetTester tester, Widget child) {
  return tester.pumpWidget(
    Directionality(textDirection: TextDirection.ltr, child: child),
  );
}

/// Pumps a refresher under a `host` node; [between] wraps the refresher, so
/// a test can put a node of its own between the two.
///
/// The refresher's own semantics are off, so its scroll view node sits
/// directly below the nearest enclosing node.
Future<void> _pumpRefresher(
  WidgetTester tester, {
  Widget Function(Widget refresher)? between,
}) async {
  final RefreshController controller = RefreshController();
  addTearDown(controller.dispose);
  final Widget refresher = RefreshConfiguration(
    enableSemanticsRefreshAction: false,
    enableSemanticsAnnouncements: false,
    child: PullexRefresh(
      controller: controller,
      header: const BaseHeader(),
      child: ListView.builder(
        itemCount: 30,
        itemExtent: 50,
        itemBuilder: (BuildContext context, int index) => Text('item $index'),
      ),
    ),
  );
  await _pumpPlain(
    tester,
    Semantics(
      key: _rootKey,
      container: true,
      label: 'host',
      child: between == null ? refresher : between(refresher),
    ),
  );
}

// A node with an empty rect is dropped from the tree, so the region has a
// size.
Widget _liveRegion(String label) {
  return Semantics(
    container: true,
    liveRegion: true,
    label: label,
    child: const SizedBox(width: 10, height: 10),
  );
}

void main() {
  group('desktopPlatforms', () {
    test('covers exactly macOS, Windows and Linux', () {
      expect(desktopPlatforms.values, <TargetPlatform>{
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
      });
    });
  });

  group('semanticsOwnerOf', () {
    testWidgets(
      'fails when semantics are off',
      (WidgetTester tester) async {
        await _pumpPlain(tester, const Text('plain'));

        expect(() => semanticsOwnerOf(tester), throwsA(isA<TestFailure>()));
      },
      semanticsEnabled: false,
    );

    testWidgets('returns the owner of the tested tree',
        (WidgetTester tester) async {
      await _pumpPlain(tester, const Text('plain'));

      expect(
        semanticsOwnerOf(tester).rootSemanticsNode,
        same(semanticsRootOf(tester)),
      );
      expect(tester.getSemantics(find.text('plain')).owner,
          same(semanticsOwnerOf(tester)));
    });
  });

  group('scrollViewNode and refreshActionNode', () {
    testWidgets(
      'the scroll view node spans the viewport and its parent is the '
      'nearest enclosing node',
      (WidgetTester tester) async {
        await _pumpRefresher(tester);

        final SemanticsNode scrollView = scrollViewNode(tester);
        expect(
            scrollView.rect.size, tester.getSize(find.byType(Viewport).first));
        expect(refreshActionNode(tester),
            same(tester.getSemantics(find.byKey(_rootKey))));
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a node inserted around the refresher becomes the refresh action node',
      (WidgetTester tester) async {
        await _pumpRefresher(
          tester,
          between: (Widget refresher) => Semantics(
            container: true,
            label: 'inserted',
            child: refresher,
          ),
        );

        final SemanticsNode node = refreshActionNode(tester);
        expect(node.label, 'inserted');
        expect(node.parent, same(tester.getSemantics(find.byKey(_rootKey))));
      },
      variant: bothPlatforms,
    );

    testWidgets('fail when the tree has no refresher',
        (WidgetTester tester) async {
      await _pumpPlain(tester, ListView(children: const <Widget>[Text('a')]));

      expect(() => scrollViewNode(tester), throwsA(isA<TestFailure>()));
      expect(() => refreshActionNode(tester), throwsA(isA<TestFailure>()));
    });
  });

  group('statusNode', () {
    testWidgets('is null when the tree has no live region',
        (WidgetTester tester) async {
      await _pumpPlain(tester, const Text('plain'));

      expect(statusNode(tester), isNull);
      expect(liveRegionNodes(tester), isEmpty);
    });

    testWidgets('finds the live region by its flag, even with an empty label',
        (WidgetTester tester) async {
      await _pumpPlain(
        tester,
        Column(
          children: <Widget>[
            const Text('Refreshing…'),
            _liveRegion(''),
          ],
        ),
      );

      final SemanticsNode? node = statusNode(tester);
      expect(node, isNotNull);
      expect(node!.label, '');
      expect(node, semanticsWith(isLiveRegion: true));
    });

    testWidgets('fails when two live regions make the status ambiguous',
        (WidgetTester tester) async {
      await _pumpPlain(
        tester,
        Column(children: <Widget>[_liveRegion('a'), _liveRegion('b')]),
      );

      expect(liveRegionNodes(tester), hasLength(2));
      expect(() => statusNode(tester), throwsA(isA<TestFailure>()));
    });
  });

  group('semanticsWith', () {
    late SemanticsNode node;

    Future<void> pumpButton(WidgetTester tester) async {
      await _pumpPlain(
        tester,
        Semantics(
          key: _rootKey,
          container: true,
          button: true,
          label: 'Load more',
          hint: 'ignored',
          value: 'ignored',
          onTap: () {},
          customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
            const CustomSemanticsAction(label: 'Refresh'): () {},
            const CustomSemanticsAction(label: 'Archive'): () {},
          },
        ),
      );
      node = tester.getSemantics(find.byKey(_rootKey));
    }

    testWidgets('checks only the named properties',
        (WidgetTester tester) async {
      await pumpButton(tester);

      expect(node, semanticsWith(label: 'Load more'));
      expect(node, semanticsWith(isButton: true, hasTapAction: true));
      expect(
          node, semanticsWith(customActions: <String>['Refresh', 'Archive']));
      expect(
          node, semanticsWith(isLiveRegion: false, hasLongPressAction: false));
    });

    testWidgets('fails on a wrong label, flag or action',
        (WidgetTester tester) async {
      await pumpButton(tester);

      expect(node, isNot(semanticsWith(label: 'Load')));
      expect(node, isNot(semanticsWith(isButton: false)));
      expect(node, isNot(semanticsWith(isLiveRegion: true)));
      expect(node, isNot(semanticsWith(hasLongPressAction: true)));
      expect(node, isNot(semanticsWith(hasTapAction: false)));
    });

    testWidgets('requires the exact set of custom actions',
        (WidgetTester tester) async {
      await pumpButton(tester);

      expect(node, isNot(semanticsWith(customActions: <String>[])));
      expect(node, isNot(semanticsWith(customActions: <String>['Refresh'])));
      expect(
        node,
        isNot(semanticsWith(
            customActions: <String>['Refresh', 'Archive', 'Delete'])),
      );
      expect(customActionLabels(node), <String>['Archive', 'Refresh']);
    });

    testWidgets('fails on a missing node with a reason',
        (WidgetTester tester) async {
      expect(null, isNot(semanticsWith(label: '')));
    });
  });

  group('performCustomAction and performTap', () {
    late int refreshes;
    late int taps;

    Future<SemanticsNode> pumpTarget(
      WidgetTester tester, {
      bool offersRefresh = true,
    }) async {
      await _pumpPlain(
        tester,
        Semantics(
          key: _rootKey,
          container: true,
          label: 'list',
          onTap: offersRefresh ? () => taps++ : null,
          customSemanticsActions: offersRefresh
              ? <CustomSemanticsAction, VoidCallback>{
                  const CustomSemanticsAction(label: 'Refresh'): () =>
                      refreshes++,
                }
              : null,
          child: const SizedBox(width: 100, height: 100),
        ),
      );
      return tester.getSemantics(find.byKey(_rootKey));
    }

    setUp(() {
      refreshes = 0;
      taps = 0;
    });

    testWidgets('run the handlers once per call, without pumping',
        (WidgetTester tester) async {
      final SemanticsNode node = await pumpTarget(tester);

      performCustomAction(tester, node, 'Refresh');
      performCustomAction(tester, node, 'Refresh');
      performTap(tester, node);

      expect(refreshes, 2);
      expect(taps, 1);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('fail when the node does not offer the action',
        (WidgetTester tester) async {
      final SemanticsNode node = await pumpTarget(tester);

      expect(
        () => performCustomAction(tester, node, 'Archive'),
        throwsA(isA<TestFailure>()),
      );
      final SemanticsNode bare = await pumpTarget(tester, offersRefresh: false);
      expect(
        () => performCustomAction(tester, bare, 'Refresh'),
        throwsA(isA<TestFailure>()),
      );
      expect(() => performTap(tester, bare), throwsA(isA<TestFailure>()));
      expect(refreshes, 0);
      expect(taps, 0);
    });

    testWidgets(
      'replay a stale menu entry without failing once the node dropped it',
      (WidgetTester tester) async {
        final SemanticsNode node = await pumpTarget(tester);
        await pumpTarget(tester, offersRefresh: false);

        performCustomAction(tester, node, 'Refresh', requireOffered: false);
        performTap(tester, node, requireOffered: false);

        expect(refreshes, 0);
        expect(taps, 0);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('StatusLabelJournal', () {
    late ValueNotifier<String?> status;

    Future<void> pumpStatus(WidgetTester tester) {
      return _pumpPlain(
        tester,
        ValueListenableBuilder<String?>(
          valueListenable: status,
          builder: (BuildContext context, String? label, Widget? child) =>
              Column(
            children: <Widget>[
              const Text('list'),
              if (label != null) _liveRegion(label),
            ],
          ),
        ),
      );
    }

    setUp(() {
      status = ValueNotifier<String?>('');
    });

    tearDown(() {
      status.dispose();
    });

    testWidgets('records the label at attach time and every change',
        (WidgetTester tester) async {
      await pumpStatus(tester);
      final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

      status.value = 'Refreshing…';
      await tester.pump();
      await tester.pump();
      status.value = 'Refresh completed';
      await tester.pump();
      status.value = '';
      await tester.pump();

      expect(journal.labels,
          <String?>['', 'Refreshing…', 'Refresh completed', '']);
      expect(journal.spoken, <String>['Refreshing…', 'Refresh completed']);
      expect(journal.updates, 3);
    });

    testWidgets(
      'skips a label that changes back within one frame, since the platform '
      'never receives it',
      (WidgetTester tester) async {
        await pumpStatus(tester);
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        status.value = 'Refreshing…';
        status.value = '';
        await tester.pump();

        expect(journal.labels, <String?>['']);
        expect(journal.spoken, isEmpty);
      },
    );

    testWidgets('records null while the tree has no live region',
        (WidgetTester tester) async {
      await pumpStatus(tester);
      final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

      status.value = null;
      await tester.pump();
      status.value = 'Loading…';
      await tester.pump();

      expect(journal.labels, <String?>['', null, 'Loading…']);
    });

    testWidgets('stops recording after detach', (WidgetTester tester) async {
      await pumpStatus(tester);
      final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

      journal.detach();
      status.value = 'Refreshing…';
      await tester.pump();

      expect(journal.labels, <String?>['']);
      expect(journal.updates, 0);
      journal.detach();
    });
  });

  group('normalizedSemanticsSkeleton', () {
    Widget tree({required String childLabel, Key? childKey}) {
      return Semantics(
        key: _rootKey,
        container: true,
        label: 'root',
        child: Padding(
          padding: const EdgeInsets.only(left: 10, top: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Semantics(
                key: childKey,
                container: true,
                button: true,
                label: childLabel,
                hint: 'not listed',
                value: 'not listed',
                onTap: () {},
                onDismiss: () {},
                child: const SizedBox(width: 30.4, height: 40.6),
              ),
              Transform.translate(
                offset: const Offset(5, 7),
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  label: 'status',
                  child: const SizedBox(width: 10, height: 10),
                ),
              ),
              MergeSemantics(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Semantics(
                      container: true,
                      label: 'merged a',
                      child: const SizedBox(width: 10, height: 10),
                    ),
                    Semantics(
                      container: true,
                      label: 'merged b',
                      child: const SizedBox(width: 10, height: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    testWidgets(
      'lists label, chosen flags and actions and rounded rects relative to '
      'the subtree root, one line per node',
      (WidgetTester tester) async {
        await _pumpPlain(
          tester,
          Align(
            alignment: Alignment.topLeft,
            child: tree(childLabel: 'Load more'),
          ),
        );

        expect(
          normalizedSemanticsSkeleton(tester, find.byKey(_rootKey)),
          '"root" @0,0 40x91\n'
          '  "Load more" [button] {tap} @10,20 30x41\n'
          '  "status" [liveRegion] @15,68 10x10\n'
          '  "merged a\\nmerged b" @10,71 10x20\n',
        );
      },
    );

    testWidgets(
      'does not depend on node ids and changes with any listed property',
      (WidgetTester tester) async {
        Future<String> skeletonOf(Widget child) async {
          await _pumpPlain(
              tester, Align(alignment: Alignment.topLeft, child: child));
          return normalizedSemanticsSkeleton(tester, find.byKey(_rootKey));
        }

        final String first =
            await skeletonOf(tree(childLabel: 'A', childKey: const Key('1')));
        final int firstId = tester.getSemantics(find.byKey(const Key('1'))).id;
        final String rebuilt =
            await skeletonOf(tree(childLabel: 'A', childKey: const Key('2')));
        final int rebuiltId =
            tester.getSemantics(find.byKey(const Key('2'))).id;
        final String relabelled =
            await skeletonOf(tree(childLabel: 'B', childKey: const Key('2')));

        expect(rebuiltId, isNot(firstId));
        expect(rebuilt, first);
        expect(relabelled, isNot(first));
      },
    );
  });
}
