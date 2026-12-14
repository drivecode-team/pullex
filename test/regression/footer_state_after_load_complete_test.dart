import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// After loadComplete the footer keeps its place for completeDuration and then
// springs back. Footers that only appear while loading must not flash the
// idle prompt while they are still on screen.

const String idlePrompt = 'Pull up to load more';

const Duration sampleStep = Duration(milliseconds: 50);

const Duration sampleWindow = Duration(milliseconds: 600);

// The footer is gone well before this time after loadComplete, so the idle
// prompt must be back by then.
const Duration idlePromptReturn = Duration(milliseconds: 1500);

// The engine nudges the position by 0.00001 px when the footer collapses, so
// anything under one pixel is not a visible footer.
const double minVisibleExtent = 1;

// After the 100 ms fade-out of the loading status and before the footer
// collapses, `completeDuration` (300 ms) after loadComplete.
const Duration collapseProbeTime = Duration(milliseconds: 150);

const Key footerBackgroundKey = ValueKey<String>('footer-background');

Finder footerIdleIcon() => find.descendant(
      of: findFooter().first,
      matching: find.byIcon(Icons.arrow_upward, skipOffstage: false),
      skipOffstage: false,
    );

Finder footerIdleText() => find.descendant(
      of: findFooter().first,
      matching: find.text(idlePrompt, skipOffstage: false),
      skipOffstage: false,
    );

// A footer may keep hidden content in the tree to preserve its size, so
// "shown" means found and not hidden by an ancestor inside the footer.
bool isShown(Finder finder) {
  for (final Element element in finder.evaluate()) {
    bool hidden = false;
    element.visitAncestorElements((Element ancestor) {
      final Widget widget = ancestor.widget;
      if ((widget is Visibility && !widget.visible) ||
          (widget is Opacity && widget.opacity == 0) ||
          (widget is Offstage && widget.offstage)) {
        hidden = true;
      }
      return !hidden && widget is! BaseFooter;
    });
    if (!hidden) {
      return true;
    }
  }
  return false;
}

Future<RefreshHarness> pumpFooter(
  WidgetTester tester,
  LoadStyle loadStyle, {
  OuterBuilder? outerBuilder,
  VoidCallback? onClick,
}) {
  return pumpRefresher(
    tester,
    header: const BaseHeader(),
    footer: BaseFooter(
      loadStyle: loadStyle,
      outerBuilder: outerBuilder,
      onClick: onClick,
    ),
    enablePullUp: true,
  );
}

Widget coloredBackground(Widget child) {
  return Container(
    key: footerBackgroundKey,
    color: const Color(0xFFE0E0E0),
    child: child,
  );
}

Size footerBackgroundSize(WidgetTester tester) =>
    tester.getSize(find.byKey(footerBackgroundKey, skipOffstage: false));

Future<void> startLoadingByFling(
  WidgetTester tester,
  RefreshHarness harness,
) async {
  await flingToEnd(tester);
  expect(harness.footerStatus, LoadStatus.loading, reason: harness.describe());
}

// Leaves the footer springing back from an overscroll while it loads, which
// is where a hideAlways footer is on screen.
Future<void> startLoadingByPullUp(
  WidgetTester tester,
  RefreshHarness harness,
) async {
  harness.position.jumpTo(harness.position.maxScrollExtent);
  await tester.pump();
  await pullUp(tester, 150);
  await tester.pump(kFrame);
  expect(harness.footerStatus, LoadStatus.loading, reason: harness.describe());
}

// How far from the end the list is scrolled back while it loads, and the
// fling that takes it back. The list arrives at the end just as the footer
// stops floating, so it is still moving inside the floating extent in the
// frame that collapses the footer, on iOS and on Android physics.
const double flingBackStart = 575;

const double flingBackDistance = 100;

const double flingBackSpeed = 2000;

// Leaves the list flung back towards the end while it loads, so the load
// completes while the list is still moving there.
Future<void> flingBackTowardsEnd(
  WidgetTester tester,
  RefreshHarness harness,
) async {
  harness.position.jumpTo(harness.position.maxScrollExtent - flingBackStart);
  await tester.pump();
  await tester.fling(
    refresherScrollable(),
    towardsFooter(flingBackDistance),
    flingBackSpeed,
  );
  expect(harness.footerStatus, LoadStatus.loading, reason: harness.describe());
}

Future<void> finishLoad(WidgetTester tester, RefreshHarness harness) async {
  harness.controller.loadComplete();
  await tester.pump();
  await tester.pump();
  expect(harness.footerStatus, LoadStatus.idle, reason: harness.describe());
}

// Samples the footer every 50 ms for 600 ms and fails when the idle text or
// icon is shown while at least one pixel of the footer is on screen.
Future<void> expectNoIdlePromptWhileVisible(WidgetTester tester) async {
  final List<String> samples = <String>[];
  final List<String> violations = <String>[];
  bool footerWasVisible = false;
  Duration elapsed = Duration.zero;
  while (elapsed < sampleWindow) {
    await tester.pump(sampleStep);
    elapsed += sampleStep;
    final double visible = visibleFooterExtent(tester);
    final bool hasIdleText = isShown(footerIdleText());
    final bool hasIdleIcon = isShown(footerIdleIcon());
    final String sample = '${elapsed.inMilliseconds} ms: '
        'visible ${visible.toStringAsFixed(1)} px, '
        'idle text $hasIdleText, idle icon $hasIdleIcon';
    samples.add(sample);
    if (visible >= minVisibleExtent) {
      footerWasVisible = true;
      if (hasIdleText || hasIdleIcon) {
        violations.add(sample);
      }
    }
  }

  expect(
    footerWasVisible,
    isTrue,
    reason: 'The footer must be on screen after loadComplete, otherwise '
        'this test checks nothing.\n${samples.join('\n')}',
  );
  expect(
    violations,
    isEmpty,
    reason: 'The idle prompt was shown while the footer was still '
        'visible:\n${samples.join('\n')}',
  );
}

String styleName(LoadStyle style) => style.toString().split('.').last;

void main() {
  group('BaseFooter after loadComplete', () {
    testWidgets(
      'with LoadStyle.showWhenLoading the footer does not show the idle '
      'prompt or icon while it collapses after a fling load',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpFooter(tester, LoadStyle.showWhenLoading);
        await startLoadingByFling(tester, harness);
        await finishLoad(tester, harness);

        await expectNoIdlePromptWhileVisible(tester);
      },
      variant: bothPlatforms,
    );

    for (final LoadStyle style in <LoadStyle>[
      LoadStyle.showWhenLoading,
      LoadStyle.hideAlways,
    ]) {
      testWidgets(
        'with LoadStyle.${styleName(style)} the footer does not show the idle '
        'prompt or icon while it springs back from a pull that finished '
        'loading at once',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpFooter(tester, style);
          await startLoadingByPullUp(tester, harness);
          await finishLoad(tester, harness);

          await expectNoIdlePromptWhileVisible(tester);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'with LoadStyle.showWhenLoading the footer does not show the idle '
      'prompt or icon while it collapses after a load that completes as the '
      'list is flung back to the end',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpFooter(tester, LoadStyle.showWhenLoading);
        await startLoadingByFling(tester, harness);
        final double floatingExtent = harness.position.maxScrollExtent;
        await flingBackTowardsEnd(tester, harness);
        await finishLoad(tester, harness);

        final Duration untilCollapse = await pumpUntil(
          tester,
          () => harness.position.maxScrollExtent < floatingExtent,
          timeout: sampleWindow,
          reason: 'the footer must collapse after loadComplete',
          harness: harness,
        );
        final double pastEndAtCollapse =
            harness.position.pixels - harness.position.maxScrollExtent;
        expect(
          pastEndAtCollapse,
          inInclusiveRange(
            minVisibleExtent,
            floatingExtent - harness.position.maxScrollExtent,
          ),
          reason: 'the list must be inside the floating extent and the footer '
              'still on screen when it collapses, otherwise this test checks '
              'nothing',
        );

        await expectNoIdlePromptWhileVisible(tester);

        await pumpUntil(
          tester,
          () =>
              visibleFooterExtent(tester) < minVisibleExtent &&
              isShown(footerIdleText()) &&
              isShown(footerIdleIcon()),
          timeout: idlePromptReturn - untilCollapse - sampleWindow,
          reason: 'the idle prompt and icon must come back once the footer '
              'is gone',
          harness: harness,
        );
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'with LoadStyle.showAlways the footer shows the idle prompt and icon '
      'right after loadComplete',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpFooter(tester, LoadStyle.showAlways);
        await startLoadingByFling(tester, harness);
        await finishLoad(tester, harness);

        expect(isShown(footerIdleText()), isTrue);
        expect(isShown(footerIdleIcon()), isTrue);

        await pumpFor(tester, kBaseFooterCompleteDuration * 2);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'with LoadStyle.showWhenLoading and an outerBuilder the background '
      'keeps the size of the idle content while the footer collapses',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpFooter(
          tester,
          LoadStyle.showWhenLoading,
          outerBuilder: coloredBackground,
        );
        final Size idleSize = footerBackgroundSize(tester);
        expect(idleSize.height, greaterThan(0));
        final double extentWithoutFooter = harness.position.maxScrollExtent;
        await startLoadingByFling(tester, harness);
        await finishLoad(tester, harness);

        await tester.pump(collapseProbeTime);

        expect(
          harness.position.maxScrollExtent,
          greaterThan(extentWithoutFooter),
          reason: 'the footer must still take up space, otherwise this test '
              'checks nothing',
        );
        expect(isShown(footerIdleText()), isFalse);
        expect(footerBackgroundSize(tester), idleSize);

        await pumpFor(tester, kBaseFooterCompleteDuration * 2);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'with LoadStyle.showWhenLoading and onClick the footer button keeps a '
      'label while it collapses',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpFooter(
          tester,
          LoadStyle.showWhenLoading,
          onClick: () {},
        );
        await startLoadingByFling(tester, harness);
        await finishLoad(tester, harness);

        await tester.pump(collapseProbeTime);
        expect(
          visibleFooterExtent(tester),
          greaterThanOrEqualTo(minVisibleExtent),
          reason: 'the footer must still be on screen, otherwise this test '
              'checks nothing',
        );

        final SemanticsHandle semantics = tester.ensureSemantics();
        try {
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        } finally {
          semantics.dispose();
        }

        await pumpFor(tester, kBaseFooterCompleteDuration * 2);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'with LoadStyle.showWhenLoading and onClick the collapsing footer is '
      'announced as the idle prompt button',
      (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        try {
          final RefreshHarness harness = await pumpFooter(
            tester,
            LoadStyle.showWhenLoading,
            onClick: () {},
          );
          await startLoadingByFling(tester, harness);
          await finishLoad(tester, harness);

          await tester.pump(collapseProbeTime);
          expect(
            visibleFooterExtent(tester),
            greaterThanOrEqualTo(minVisibleExtent),
            reason: 'the footer must still be on screen, otherwise this test '
                'checks nothing',
          );
          expect(isShown(footerIdleText()), isFalse,
              reason: 'the idle prompt must be hidden while collapsing, '
                  'otherwise this test checks nothing');

          expect(
            tester.getSemantics(footerIdleText()),
            matchesSemantics(
              label: idlePrompt,
              isButton: true,
              hasTapAction: true,
              hasDidGainAccessibilityFocusAction: true,
              hasDidLoseAccessibilityFocusAction: true,
            ),
          );

          await pumpFor(tester, kBaseFooterCompleteDuration * 2);
        } finally {
          semantics.dispose();
        }
      },
      variant: bothPlatforms,
    );
  });
}
