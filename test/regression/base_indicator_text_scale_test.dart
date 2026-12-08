import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';
import '../helpers/indicator_visuals.dart' show kStatusFadeSettle;

// BaseHeader and BaseFooter lay out an icon and a text in a Wrap inside a
// 60 px tall box. At text scale 2.0 on a 360 px wide phone the text wrapped
// onto extra lines that the box clipped without an error. Only content that
// does not fit may change: the layouts below that fit keep their exact size
// and position.

const Size narrowPhone = Size(360, 800);

const double largeTextScale = 2;

const double indicatorHeight = 60;

const List<Locale> locales = <Locale>[
  Locale('en'),
  Locale('uk'),
  Locale('es'),
  Locale('fr'),
];

// Text that ends within half a pixel of the box edge still fits.
const double edgeTolerance = 0.5;

Finder textIn(Finder indicator) {
  return find.descendant(
    of: indicator,
    matching: find.byType(Text, skipOffstage: false),
    skipOffstage: false,
  );
}

Rect indicatorTextRect(WidgetTester tester, Finder indicator) {
  final Finder text = textIn(indicator);
  expect(text, findsOneWidget);
  return tester.getRect(text);
}

void expectInside(
  Rect content,
  Rect indicator,
  String name, {
  double maxIndicatorHeight = indicatorHeight,
}) {
  final String reason = 'the $name at $content must fit inside the '
      'indicator at $indicator';
  expect(indicator.height, lessThanOrEqualTo(maxIndicatorHeight),
      reason: reason);
  expect(content.top, greaterThanOrEqualTo(indicator.top - edgeTolerance),
      reason: reason);
  expect(content.bottom, lessThanOrEqualTo(indicator.bottom + edgeTolerance),
      reason: reason);
  expect(content.left, greaterThanOrEqualTo(indicator.left - edgeTolerance),
      reason: reason);
  expect(content.right, lessThanOrEqualTo(indicator.right + edgeTolerance),
      reason: reason);
}

String statusName(Object status) => status.toString().split('.').last;

Future<void> setHeaderStatus(
  WidgetTester tester,
  RefreshController controller,
  RefreshStatus status,
) async {
  if (status == RefreshStatus.completed || status == RefreshStatus.failed) {
    controller.headerMode!.value = RefreshStatus.refreshing;
    await tester.pump();
    if (status == RefreshStatus.completed) {
      controller.refreshCompleted();
    } else {
      controller.refreshFailed();
    }
  } else {
    controller.headerMode!.value = status;
  }
  await tester.pump();
  await tester.pump(kStatusFadeSettle);
}

Future<void> returnHeaderToIdle(
  WidgetTester tester,
  RefreshHarness harness,
) async {
  final RefreshController controller = harness.controller;
  if (controller.headerStatus == RefreshStatus.refreshing) {
    controller.refreshCompleted();
  } else if (controller.headerStatus == RefreshStatus.canRefresh) {
    controller.headerMode!.value = RefreshStatus.idle;
  }
  await pumpUntil(
    tester,
    () => controller.headerStatus == RefreshStatus.idle,
    harness: harness,
  );
}

void main() {
  group('BaseHeader at text scale 2.0 on a 360 px wide surface', () {
    for (final Locale locale in locales) {
      for (final RefreshStatus status in <RefreshStatus>[
        RefreshStatus.idle,
        RefreshStatus.canRefresh,
        RefreshStatus.refreshing,
        RefreshStatus.completed,
        RefreshStatus.failed,
      ]) {
        testWidgets(
          'the ${statusName(status)} text fits inside the header in locale '
          '${locale.languageCode}',
          (WidgetTester tester) async {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              header: const BaseHeader(),
              locale: locale,
              textScale: largeTextScale,
              surfaceSize: narrowPhone,
            );

            await setHeaderStatus(tester, harness.controller, status);
            expect(harness.headerStatus, status);

            expectInside(
              indicatorTextRect(tester, findHeader().first),
              headerRect(tester),
              '${statusName(status)} text',
            );
            expect(tester.takeException(), isNull);

            await returnHeaderToIdle(tester, harness);
          },
          variant: bothPlatforms,
        );
      }
    }

    testWidgets('the idle text above its icon fits inside the header',
        (WidgetTester tester) async {
      final RefreshHarness harness = await pumpRefresher(
        tester,
        header: const BaseHeader(iconPos: IconPosition.top),
        locale: const Locale('en'),
        textScale: largeTextScale,
        surfaceSize: narrowPhone,
      );
      expect(harness.headerStatus, RefreshStatus.idle);

      expectInside(
        indicatorTextRect(tester, findHeader().first),
        headerRect(tester),
        'idle text',
      );
      expect(tester.takeException(), isNull);
    }, variant: bothPlatforms);

    testWidgets('the shrunk text keeps its semantics label',
        (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      try {
        await pumpRefresher(
          tester,
          header: const BaseHeader(idleText: 'Pull down to refresh the list'),
          textScale: largeTextScale,
          surfaceSize: narrowPhone,
        );
        await pullAndHold(tester, kPullBelowTrigger);

        expect(
          find.bySemanticsLabel('Pull down to refresh the list'),
          findsOneWidget,
        );
      } finally {
        semantics.dispose();
      }
    }, variant: bothPlatforms);
  });

  group('BaseFooter at text scale 2.0 on a 360 px wide surface', () {
    for (final Locale locale in locales) {
      for (final LoadStatus status in <LoadStatus>[
        LoadStatus.idle,
        LoadStatus.canLoading,
        LoadStatus.loading,
        LoadStatus.noMore,
        LoadStatus.failed,
      ]) {
        testWidgets(
          'the ${statusName(status)} text fits inside the footer in locale '
          '${locale.languageCode}',
          (WidgetTester tester) async {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              header: const BaseHeader(),
              footer: const BaseFooter(),
              enablePullUp: true,
              locale: locale,
              textScale: largeTextScale,
              surfaceSize: narrowPhone,
            );
            harness.controller.footerMode!.value = status;
            await tester.pump();
            await tester.pump(kStatusFadeSettle);
            expect(harness.footerStatus, status);

            expectInside(
              indicatorTextRect(tester, findFooter().first),
              footerRect(tester),
              '${statusName(status)} text',
            );
            expect(tester.takeException(), isNull);

            harness.controller.footerMode!.value = LoadStatus.idle;
            await pumpFor(tester, const Duration(seconds: 1));
          },
          variant: bothPlatforms,
        );
      }
    }
  });

  group('BaseHeader and BaseFooter layouts that fit', () {
    testWidgets(
      'a twoLevelView without a width spans the header while the second '
      'floor is open',
      (WidgetTester tester) async {
        const Key twoLevelKey = ValueKey<String>('two-level-view');
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: BaseHeader(
            twoLevelView: Container(
              key: twoLevelKey,
              height: 20,
              color: const Color(0xFF2196F3),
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

        final Size twoLevelView =
            tester.getSize(find.byKey(twoLevelKey, skipOffstage: false));
        expect(twoLevelView.width, headerRect(tester).width);
        expect(twoLevelView.height, 20);

        harness.controller.twoLevelComplete();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
      },
      variant: bothPlatforms,
    );

    testWidgets('an empty idleIcon keeps the idle text centered',
        (WidgetTester tester) async {
      await pumpRefresher(
        tester,
        header: BaseHeader(idleIcon: Container()),
        footer: BaseFooter(idleIcon: Container()),
        enablePullUp: true,
        itemCount: 3,
      );

      expect(
        indicatorTextRect(tester, findHeader().first).center,
        headerRect(tester).center,
      );
      expect(
        indicatorTextRect(tester, findFooter().first).center,
        footerRect(tester).center,
      );
    }, variant: bothPlatforms);

    testWidgets(
      'a text that wraps onto two lines and fits keeps its size and '
      'both lines',
      (WidgetTester tester) async {
        const String longText = 'Pull down to refresh the whole list of items';
        await pumpRefresher(
          tester,
          header: BaseHeader(idleIcon: Container(), idleText: longText),
          surfaceSize: narrowPhone,
        );
        final Finder text = textIn(findHeader().first);
        final RenderParagraph paragraph = tester.renderObject(text);
        final double lineHeight = paragraph.getFullHeightForCaret(
          const TextPosition(offset: 0),
        );

        expect(paragraph.size.height,
            moreOrLessEquals(2 * lineHeight, epsilon: 0.5),
            reason: 'the text does not wrap onto two lines');
        expect(tester.getRect(text).size, paragraph.size,
            reason: 'the text is scaled');
        expectInside(tester.getRect(text), headerRect(tester), 'idle text');
      },
      variant: bothPlatforms,
    );

    for (final double textScale in <double>[1, largeTextScale]) {
      testWidgets(
        'an outerBuilder with IntrinsicHeight lays out at text scale '
        '$textScale',
        (WidgetTester tester) async {
          Widget outerBuilder(Widget child) {
            return IntrinsicHeight(
              child: Container(color: const Color(0xFFFFEBEE), child: child),
            );
          }

          await pumpRefresher(
            tester,
            header: BaseHeader(outerBuilder: outerBuilder),
            footer: BaseFooter(outerBuilder: outerBuilder),
            enablePullUp: true,
            itemCount: 3,
            textScale: textScale,
            surfaceSize: narrowPhone,
          );

          // IntrinsicHeight sizes the indicator to its content, so the
          // indicator may grow past the default height.
          expect(tester.takeException(), isNull);
          expectInside(
            indicatorTextRect(tester, findHeader().first),
            headerRect(tester),
            'idle text',
            maxIndicatorHeight: double.infinity,
          );
          expectInside(
            indicatorTextRect(tester, findFooter().first),
            footerRect(tester),
            'idle text',
            maxIndicatorHeight: double.infinity,
          );
        },
        variant: bothPlatforms,
      );
    }

    final Map<String, Widget> partlyRevealedHeaders = <String, Widget>{
      'BaseHeader with RefreshStyle.behind':
          const BaseHeader(refreshStyle: RefreshStyle.behind),
      'TwoLevelHeader shown from the top': const TwoLevelHeader(
        displayAlignment: TwoLevelDisplayAlignment.fromTop,
      ),
    };
    for (final MapEntry<String, Widget> header
        in partlyRevealedHeaders.entries) {
      testWidgets(
        'a ${header.key} keeps its icon size while it is partly revealed',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: header.value);

          final TestGesture gesture = await slowPull(tester, 12, steps: 2);
          expect(harness.controller.position!.pixels, lessThan(0));
          expect(headerRect(tester).height, lessThan(indicatorHeight));
          final Finder icon = find.descendant(
            of: findHeader().first,
            matching: find.byType(Icon, skipOffstage: false),
            skipOffstage: false,
          );
          expect(tester.getRect(icon).size, const Size(24, 24));

          await release(tester, gesture);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
        },
        variant: bothPlatforms,
      );
    }

    for (final MapEntry<String, (Widget, double)> header
        in <String, (Widget, double)>{
      'BaseHeader with RefreshStyle.behind': (
        const BaseHeader(
          refreshStyle: RefreshStyle.behind,
          idleText: 'Pull down to refresh the whole list of items',
        ),
        indicatorHeight,
      ),
      'TwoLevelHeader shown from the top': (
        const TwoLevelHeader(
          displayAlignment: TwoLevelDisplayAlignment.fromTop,
          idleText: 'Pull down to refresh the whole list of items',
        ),
        80,
      ),
    }.entries) {
      testWidgets(
        'a ${header.key} with content that overflows keeps it top-aligned '
        'while it is partly revealed',
        (WidgetTester tester) async {
          final (Widget widget, double fullHeight) = header.value;
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: widget,
            textScale: largeTextScale,
            surfaceSize: narrowPhone,
          );

          final TestGesture gesture = await slowPull(tester, 12, steps: 2);
          final Rect visible = headerRect(tester);
          expect(visible.height, lessThan(indicatorHeight));
          final Finder icon = find.descendant(
            of: findHeader().first,
            matching: find.byType(Icon, skipOffstage: false),
            skipOffstage: false,
          );
          // The content is fitted and centered in the full indicator height
          // measured from the top of the header, not in the part the pull
          // has revealed, so its top is what the pull reveals first. Content
          // scaled to the width ends up a few pixels below that top.
          final Rect iconRect = tester.getRect(icon);
          final Rect content = iconRect
              .expandToInclude(indicatorTextRect(tester, findHeader().first));
          expect(
            content.center.dy,
            moreOrLessEquals(
              visible.top + fullHeight / 2,
              epsilon: edgeTolerance,
            ),
            reason: 'the content at $content is not centered in the '
                'indicator height below the top of the header at $visible',
          );
          expect(content.height, lessThanOrEqualTo(fullHeight + edgeTolerance),
              reason: 'the content at $content is not fitted to the '
                  'indicator height');
          expect(
              iconRect.top, greaterThanOrEqualTo(visible.top - edgeTolerance));
          expect(iconRect.top, lessThan(visible.bottom),
              reason: 'the top of the content is not revealed first');

          await release(tester, gesture);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
        },
        variant: bothPlatforms,
      );
    }

    testWidgets('empty content at a large text scale lays out without errors',
        (WidgetTester tester) async {
      final RefreshHarness harness = await pumpRefresher(
        tester,
        header: const BaseHeader(
          spacing: 0,
          idleIcon: SizedBox.shrink(),
          idleText: '',
        ),
        textScale: 5,
      );

      final TestGesture gesture = await slowPull(tester, 40, steps: 4);
      expect(tester.takeException(), isNull);

      await release(tester, gesture);
      await pumpUntil(
        tester,
        () => harness.headerStatus == RefreshStatus.idle,
        harness: harness,
      );
    }, variant: bothPlatforms);
  });
}
