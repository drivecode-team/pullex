import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../../helpers/indicator_visuals.dart';

// BaseHeader and BaseFooter swapped their icon and text in a single frame on
// every status change. The status now cross-fades: the new one fades in over
// 200 ms on the emphasized decelerate curve while the old one fades out
// linearly over 100 ms. Reduce motion swaps it at once, and a screen reader
// only ever finds the new status.

final RefreshString en = EnRefreshString();

/// A widget that reports when its state is created and disposed.
class LifecycleProbe extends StatefulWidget {
  const LifecycleProbe({
    super.key,
    required this.onInit,
    required this.onDispose,
  });

  final VoidCallback onInit;
  final VoidCallback onDispose;

  @override
  State<LifecycleProbe> createState() => _LifecycleProbeState();
}

class _LifecycleProbeState extends State<LifecycleProbe> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return const SizedBox(width: 24, height: 24);
  }
}

ConfigurationWrapper reduceMotion(bool disableAnimations) {
  return (Widget child) => Builder(
        builder: (BuildContext context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: disableAnimations),
          child: child,
        ),
      );
}

Future<RefreshHarness> pumpRefreshingHeader(
  WidgetTester tester, {
  BaseHeader header = const BaseHeader(),
  bool disableAnimations = false,
  ConfigurationWrapper? configuration,
  double textScale = 1.0,
  Size surfaceSize = kDefaultSurfaceSize,
}) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    header: header,
    disableAnimations: disableAnimations,
    configuration: configuration,
    textScale: textScale,
    surfaceSize: surfaceSize,
  );
  harness.controller.requestRefresh();
  await pumpFor(tester, kRequestRefreshSettle);
  await tester.pump(kStatusFadeSettle);
  expect(harness.headerStatus, RefreshStatus.refreshing);
  return harness;
}

Future<RefreshHarness> pumpIdleFooter(
  WidgetTester tester, {
  bool disableAnimations = false,
}) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    footer: const BaseFooter(),
    enablePullUp: true,
    itemCount: 3,
    disableAnimations: disableAnimations,
  );
  await tester.pump(kStatusFadeSettle);
  expect(textDataIn(findFooter().first), <String>[en.idleLoadingText!]);
  return harness;
}

Future<void> finishRefresh(RefreshHarness harness) async {
  if (harness.headerStatus == RefreshStatus.refreshing) {
    harness.controller.refreshCompleted();
  }
  await pumpUntil(
    harness.tester,
    () => harness.headerStatus == RefreshStatus.idle,
    harness: harness,
  );
  await harness.tester.pump(kStatusFadeSettle);
}

List<String> semanticsLabels(WidgetTester tester) {
  return <String>[
    for (final SemanticsNode node in allSemanticsNodes(tester))
      if (node.label.isNotEmpty && !isLiveRegionNode(node)) node.label,
  ];
}

int labelsContaining(List<String> labels, String text) {
  return labels.where((String label) => label.contains(text)).length;
}

void main() {
  group('BaseHeader status cross-fade', () {
    testWidgets(
      'the new status fades in over 200 ms while the old one fades out over '
      '100 ms',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefreshingHeader(tester);
        final Finder header = findHeader().first;
        final Finder oldText = textIn(header, en.refreshingText!);
        final Finder newText = textIn(header, en.refreshCompleteText!);

        harness.controller.refreshCompleted();
        await tester.pump();
        expect(oldText, findsOneWidget,
            reason: 'the old status is gone in the frame of the change');
        expect(newText, findsOneWidget);
        expect(opacityWithin(oldText, header), 1);
        expect(opacityWithin(newText, header), 0);

        await tester.pump(const Duration(milliseconds: 50));
        expect(opacityWithin(oldText, header), closeTo(0.5, 0.05),
            reason: 'linear fade-out over 100 ms');
        expect(opacityWithin(newText, header), closeTo(0.83, 0.05),
            reason: 'emphasized decelerate fade-in over 200 ms');

        await tester.pump(const Duration(milliseconds: 60));
        expect(oldText, findsNothing);
        expect(opacityWithin(newText, header), greaterThan(0.9));

        await tester.pump(const Duration(milliseconds: 140));
        expect(opacityWithin(newText, header), closeTo(1, 0.001));

        await finishRefresh(harness);
      },
    );

    testWidgets('with reduce motion the status switches in one frame',
        (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      try {
        final RefreshHarness harness =
            await pumpRefreshingHeader(tester, disableAnimations: true);
        final Finder header = findHeader().first;

        harness.controller.refreshCompleted();
        await tester.pump();

        expect(textIn(header, en.refreshingText!), findsNothing);
        expect(
            opacityWithin(textIn(header, en.refreshCompleteText!), header), 1);
        final List<String> labels = semanticsLabels(tester);
        expect(labelsContaining(labels, en.refreshingText!), 0,
            reason: 'the old status is readable: $labels');
        expect(labelsContaining(labels, en.refreshCompleteText!), 1,
            reason: 'the new status is not labelled exactly once: $labels');

        await finishRefresh(harness);
      } finally {
        semantics.dispose();
      }
    });

    testWidgets(
      'during the cross-fade the semantics tree has the new status once and '
      'never the old one',
      (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        try {
          final RefreshHarness harness = await pumpRefreshingHeader(tester);
          final Finder header = findHeader().first;
          final String oldStatus = en.refreshingText!;
          final String newStatus = en.refreshCompleteText!;

          harness.controller.refreshCompleted();
          await tester.pump();
          int elapsed = 0;
          for (final int sample in <int>[0, 16, 50, 90]) {
            await tester.pump(Duration(milliseconds: sample - elapsed));
            elapsed = sample;
            expect(textIn(header, oldStatus), findsOneWidget,
                reason: 'no cross-fade: the old status is gone at +$sample '
                    'ms');
            final List<String> labels = semanticsLabels(tester);
            expect(labelsContaining(labels, oldStatus), 0,
                reason: 'the old status is readable at +$sample ms: $labels');
            expect(labelsContaining(labels, newStatus), 1,
                reason: 'the new status is not labelled exactly once at '
                    '+$sample ms: $labels');
          }

          await finishRefresh(harness);
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'rapid status changes cross-fade without ever blanking the status',
      (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        try {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
          );
          final Finder header = findHeader().first;
          final TestGesture gesture =
              await pullAndHold(tester, kPullBelowTrigger);
          await tester.pump(kStatusFadeSettle);
          bool sawCrossFade = false;

          for (int frame = 0; frame < 30; frame++) {
            if (frame % 3 == 0) {
              harness.controller.headerMode!.value =
                  harness.headerStatus == RefreshStatus.idle
                      ? RefreshStatus.canRefresh
                      : RefreshStatus.idle;
            }
            await tester.pump(kFrame);
            final Finder texts = textsIn(header);
            final int count = texts.evaluate().length;
            sawCrossFade = sawCrossFade || count > 1;
            double visible = 0;
            for (int index = 0; index < count; index++) {
              visible += opacityWithin(texts.at(index), header);
            }
            expect(visible, greaterThanOrEqualTo(0.5),
                reason: 'the status is nearly blank in frame $frame: '
                    '${textDataIn(header)}');
            final String current = harness.headerStatus == RefreshStatus.idle
                ? en.idleRefreshText!
                : en.canRefreshText!;
            expect(labelsContaining(semanticsLabels(tester), current), 1,
                reason: 'frame $frame');
          }

          harness.controller.headerMode!.value = RefreshStatus.idle;
          await tester.pump();
          await release(tester, gesture);
          await pumpUntil(
            tester,
            () => harness.position.pixels == 0,
            harness: harness,
          );
          await tester.pump(kStatusFadeSettle);
          expect(sawCrossFade, isTrue, reason: 'the status never cross-faded');
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets('the old status keeps its scale while it fades out',
        (WidgetTester tester) async {
      final RefreshHarness harness = await pumpRefreshingHeader(
        tester,
        header: const BaseHeader(
          refreshingText: 'Refreshing the whole list of items',
        ),
        textScale: 2,
        surfaceSize: const Size(360, 800),
      );
      final Finder header = findHeader().first;
      final Finder oldText =
          textIn(header, 'Refreshing the whole list of items');
      final Rect before = tester.getRect(oldText);

      harness.controller.refreshCompleted();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(oldText, findsOneWidget,
          reason: 'the old status is gone 50 ms after the change');
      final Rect during = tester.getRect(oldText);
      expect(during.width, moreOrLessEquals(before.width, epsilon: 0.01));
      expect(during.height, moreOrLessEquals(before.height, epsilon: 0.01));

      await finishRefresh(harness);
    });

    testWidgets(
      'a stateful refreshing icon keeps its state while it fades out',
      (WidgetTester tester) async {
        int inits = 0;
        int disposes = 0;
        final RefreshHarness harness = await pumpRefreshingHeader(
          tester,
          header: BaseHeader(
            refreshingIcon: LifecycleProbe(
              onInit: () => inits++,
              onDispose: () => disposes++,
            ),
          ),
        );
        expect(inits, 1);

        harness.controller.refreshCompleted();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(LifecycleProbe, skipOffstage: false), findsOneWidget,
            reason: 'the refreshing icon is gone 50 ms after the change');
        expect(inits, 1);
        expect(disposes, 0);

        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(LifecycleProbe, skipOffstage: false), findsNothing);
        expect(inits, 1);
        expect(disposes, 1);

        await finishRefresh(harness);
      },
    );

    testWidgets(
      'an outerBuilder background is neither faded nor duplicated',
      (WidgetTester tester) async {
        const Key background = ValueKey<String>('background');
        final RefreshHarness harness = await pumpRefreshingHeader(
          tester,
          header: BaseHeader(
            outerBuilder: (Widget child) => ColoredBox(
              key: background,
              color: const Color(0xFFFFEBEE),
              child: SizedBox(height: 60, child: Center(child: child)),
            ),
          ),
        );
        final Finder header = findHeader().first;

        harness.controller.refreshCompleted();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(textIn(header, en.refreshingText!), findsOneWidget,
            reason: 'the old status is gone 50 ms after the change');
        expect(find.byKey(background, skipOffstage: false), findsOneWidget);
        expect(
          opacityWithin(find.byKey(background, skipOffstage: false), header),
          1,
        );

        await finishRefresh(harness);
      },
    );

    testWidgets(
      'switching reduce motion while refreshing keeps the refreshing icon '
      'state',
      (WidgetTester tester) async {
        int inits = 0;
        int disposes = 0;
        final RefreshHarness harness = await pumpRefreshingHeader(
          tester,
          header: BaseHeader(
            refreshingIcon: LifecycleProbe(
              onInit: () => inits++,
              onDispose: () => disposes++,
            ),
          ),
          configuration: reduceMotion(false),
        );

        await harness.rebuild(configuration: reduceMotion(true));
        await tester.pump(kStatusFadeSettle);
        await harness.rebuild(configuration: reduceMotion(false));
        await tester.pump(kStatusFadeSettle);

        expect(inits, 1);
        expect(disposes, 0);

        await finishRefresh(harness);
      },
    );

    testWidgets(
      'a stateful twoLevelView is created once from opening to closing',
      (WidgetTester tester) async {
        int inits = 0;
        int disposes = 0;
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: BaseHeader(
            twoLevelView: LifecycleProbe(
              onInit: () => inits++,
              onDispose: () => disposes++,
            ),
          ),
          enableTwoLevel: true,
        );

        harness.controller.requestTwoLevel();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.twoLeveling,
          harness: harness,
        );
        await tester.pump(kStatusFadeSettle);
        harness.controller.twoLevelComplete();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
        await tester.pump(kStatusFadeSettle);

        expect(harness.headerLog, contains(RefreshStatus.twoLevelClosing));
        expect(inits, 1);
        expect(disposes, 1);
      },
    );

    testWidgets('a new text within the same status replaces the old at once',
        (WidgetTester tester) async {
      final RefreshHarness harness = await pumpRefresher(
        tester,
        header: const BaseHeader(idleText: 'Pull to update'),
      );
      final Finder header = findHeader().first;
      final TestGesture gesture = await pullAndHold(tester, kPullBelowTrigger);
      await tester.pump(kStatusFadeSettle);

      await harness.rebuild(
        header: const BaseHeader(idleText: 'Pull to update the list'),
      );

      expect(textDataIn(header), <String>['Pull to update the list']);

      await release(tester, gesture);
      await pumpUntil(
        tester,
        () => harness.position.pixels == 0,
        harness: harness,
      );
    });
  });

  group('BaseFooter status cross-fade', () {
    testWidgets(
      'the new status fades in over 200 ms while the old one fades out over '
      '100 ms',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpIdleFooter(tester);
        final Finder footer = findFooter().first;
        final Finder oldText = textIn(footer, en.idleLoadingText!);
        final Finder newText = textIn(footer, en.loadingText!);

        harness.controller.footerMode!.value = LoadStatus.loading;
        await tester.pump();
        expect(oldText, findsOneWidget,
            reason: 'the old status is gone in the frame of the change');
        expect(newText, findsOneWidget);

        await tester.pump(const Duration(milliseconds: 50));
        expect(opacityWithin(oldText, footer), closeTo(0.5, 0.05));
        expect(opacityWithin(newText, footer), closeTo(0.83, 0.05));

        await tester.pump(const Duration(milliseconds: 60));
        expect(oldText, findsNothing);

        await tester.pump(const Duration(milliseconds: 140));
        expect(opacityWithin(newText, footer), closeTo(1, 0.001));

        await returnFooterToIdle(harness);
      },
    );

    testWidgets('with reduce motion the status switches in one frame',
        (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      try {
        final RefreshHarness harness =
            await pumpIdleFooter(tester, disableAnimations: true);
        final Finder footer = findFooter().first;

        harness.controller.footerMode!.value = LoadStatus.loading;
        await tester.pump();

        expect(textIn(footer, en.idleLoadingText!), findsNothing);
        expect(opacityWithin(textIn(footer, en.loadingText!), footer), 1);
        final List<String> labels = semanticsLabels(tester);
        expect(labelsContaining(labels, en.idleLoadingText!), 0,
            reason: 'the old status is readable: $labels');
        expect(labelsContaining(labels, en.loadingText!), 1,
            reason: 'the new status is not labelled exactly once: $labels');

        await returnFooterToIdle(harness);
      } finally {
        semantics.dispose();
      }
    });

    testWidgets(
      'during the cross-fade the semantics tree has the new status once and '
      'never the old one',
      (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        try {
          final RefreshHarness harness = await pumpIdleFooter(tester);
          final Finder footer = findFooter().first;
          final String oldStatus = en.idleLoadingText!;
          final String newStatus = en.loadingText!;

          harness.controller.footerMode!.value = LoadStatus.loading;
          await tester.pump();
          int elapsed = 0;
          for (final int sample in <int>[0, 30, 90]) {
            await tester.pump(Duration(milliseconds: sample - elapsed));
            elapsed = sample;
            expect(textIn(footer, oldStatus), findsOneWidget,
                reason: 'no cross-fade: the old status is gone at +$sample '
                    'ms');
            final List<String> labels = semanticsLabels(tester);
            expect(labelsContaining(labels, oldStatus), 0,
                reason: 'the old status is readable at +$sample ms: $labels');
            expect(labelsContaining(labels, newStatus), 1,
                reason: 'the new status is not labelled exactly once at '
                    '+$sample ms: $labels');
          }

          await returnFooterToIdle(harness);
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'during the cross-fade a footer with onClick is one button labelled '
      'with the new status only',
      (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        try {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            footer: BaseFooter(onClick: () {}),
            enablePullUp: true,
            itemCount: 3,
          );
          await tester.pump(kStatusFadeSettle);
          final Finder footer = findFooter().first;
          final String oldStatus = en.idleLoadingText!;
          final String newStatus = en.loadingText!;
          final Matcher loadingButton = semanticsWith(
            label: newStatus,
            isButton: true,
            hasTapAction: true,
          );

          harness.controller.footerMode!.value = LoadStatus.loading;
          await tester.pump();
          int elapsed = 0;
          for (final int sample in <int>[0, 30, 90]) {
            await tester.pump(Duration(milliseconds: sample - elapsed));
            elapsed = sample;
            expect(textIn(footer, oldStatus), findsOneWidget,
                reason: 'no cross-fade: the old status is gone at +$sample '
                    'ms');
            final List<SemanticsNode> nodes = allSemanticsNodes(tester);
            final List<String> labels = semanticsLabels(tester);
            expect(labelsContaining(labels, oldStatus), 0,
                reason: 'the old status is readable at +$sample ms: $labels');
            expect(
              nodes
                  .where((SemanticsNode node) =>
                      loadingButton.matches(node, <Object?, Object?>{}))
                  .length,
              1,
              reason: 'not exactly one "$newStatus" button with a tap action '
                  'at +$sample ms: $labels',
            );
          }

          await returnFooterToIdle(harness);
        } finally {
          semantics.dispose();
        }
      },
    );
  });
}
