import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';
import '../helpers/indicator_visuals.dart';

// At text scale 3.0 on a 320 px wide phone, BaseHeader and BaseFooter wrapped
// a long status onto as many lines as the phone width allowed and then scaled
// the whole block down to the 60 px height: the Ukrainian "Pull up to load
// more" was painted at 9.5 px. A wider layout before scaling keeps every
// status at 14 px or more. The sizes depend on glyph widths, so this file
// measures with Roboto, as the app would, instead of the square test font.
// A status scaled down to the full indicator width then ran from 2 px to
// 398 px of a 400 px indicator, which reads as clipped and puts glyphs under
// the rounded corners of an edge-to-edge screen, so an overflowing status
// keeps a side margin.

const Size smallPhone = Size(320, 800);

const double largestTextScale = 3;

const List<double> largeTextScales = <double>[2, 2.5, largestTextScale];

const double minReadableFontSize = 14;

// Text that ends within half a pixel of the indicator edge still fits.
const double tolerance = 0.5;

const List<Locale> locales = <Locale>[Locale('uk'), Locale('fr'), Locale('de')];

const List<double> phoneWidths = <double>[320, 360, 400];

const double minSideMargin = 8;

const List<RefreshStatus> headerStatuses = <RefreshStatus>[
  RefreshStatus.idle,
  RefreshStatus.canRefresh,
  RefreshStatus.refreshing,
  RefreshStatus.completed,
  RefreshStatus.failed,
];

const List<LoadStatus> footerStatuses = <LoadStatus>[
  LoadStatus.idle,
  LoadStatus.canLoading,
  LoadStatus.loading,
  LoadStatus.noMore,
  LoadStatus.failed,
];

String statusName(Object status) => status.toString().split('.').last;

String? realFontsSkipReason() {
  return materialFontsDirectory() == null
      ? 'Roboto was not found under <flutter root>/bin/cache/artifacts/'
          'material_fonts.'
      : null;
}

List<String> readabilityFailures(
  WidgetTester tester,
  Finder indicator,
  Rect bounds,
  String status,
) {
  final List<String> failures = <String>[];
  final Finder text = textsIn(indicator);
  final double fontSize = effectiveFontSize(tester, text);
  if (fontSize < minReadableFontSize) {
    failures.add('$status "${textDataIn(indicator).single}" is painted at '
        '${fontSize.toStringAsFixed(1)} px');
  }
  final Rect rect = tester.getRect(text);
  if (rect.top < bounds.top - tolerance ||
      rect.bottom > bounds.bottom + tolerance ||
      rect.left < bounds.left - tolerance ||
      rect.right > bounds.right + tolerance) {
    failures.add('$status text at $rect overflows the indicator at $bounds');
  }
  return failures;
}

// The scale the status is painted at: below 1 when it overflows the
// indicator and is scaled down to fit.
double paintScale(WidgetTester tester, Finder indicator) {
  final Finder text = textsIn(indicator);
  return tester.getRect(text).height / paragraphOf(tester, text).size.height;
}

// The margins between the painted status, its text and icon together, and
// the left and right sides of the indicator. Only a status that overflows is
// checked: one that fits keeps the layout it always had.
List<String> sideMarginFailures(
  WidgetTester tester,
  Finder indicator,
  Rect bounds,
  String status,
) {
  Rect content = tester.getRect(textsIn(indicator));
  final Finder icon = statusIconIn(indicator);
  if (icon.evaluate().isNotEmpty) {
    content = content.expandToInclude(tester.getRect(icon));
  }
  final double left = content.left - bounds.left;
  final double right = bounds.right - content.right;
  if (left < minSideMargin - tolerance || right < minSideMargin - tolerance) {
    return <String>[
      '$status at ${content.left.toStringAsFixed(1)}..'
          '${content.right.toStringAsFixed(1)} of ${bounds.left}..'
          '${bounds.right} leaves ${left.toStringAsFixed(1)} px on the left '
          'and ${right.toStringAsFixed(1)} px on the right',
    ];
  }
  return const <String>[];
}

void main() {
  group(
    'BaseHeader and BaseFooter at text scales 2.0 to 3.0 on a 320 px wide '
    'surface',
    () {
      setUpAll(loadGoldenFonts);

      for (final double textScale in largeTextScales) {
        for (final Locale locale in locales) {
          for (final IconPosition position in IconPosition.values) {
            testWidgets(
              'every BaseHeader status in ${locale.languageCode} with '
              '$position at text scale $textScale is painted at 14 px or more',
              (WidgetTester tester) async {
                final RefreshHarness harness = await pumpRefresher(
                  tester,
                  header: BaseHeader(iconPos: position),
                  locale: locale,
                  textScale: textScale,
                  surfaceSize: smallPhone,
                );
                final List<String> failures = <String>[];

                for (final RefreshStatus status in headerStatuses) {
                  await showHeaderStatus(harness, status);
                  failures.addAll(readabilityFailures(
                      tester,
                      findHeader().first,
                      headerRect(tester),
                      statusName(status)));
                  await returnHeaderToIdle(harness);
                }

                expect(tester.takeException(), isNull);
                expect(failures, isEmpty);
              },
              variant: bothPlatforms,
            );

            testWidgets(
              'every BaseFooter status in ${locale.languageCode} with '
              '$position at text scale $textScale is painted at 14 px or more',
              (WidgetTester tester) async {
                final RefreshHarness harness = await pumpRefresher(
                  tester,
                  footer: BaseFooter(iconPos: position),
                  enablePullUp: true,
                  itemCount: 3,
                  locale: locale,
                  textScale: textScale,
                  surfaceSize: smallPhone,
                );
                final List<String> failures = <String>[];

                for (final LoadStatus status in footerStatuses) {
                  await showFooterStatus(harness, status);
                  failures.addAll(readabilityFailures(
                      tester,
                      findFooter().first,
                      footerRect(tester),
                      statusName(status)));
                }
                await returnFooterToIdle(harness);

                expect(tester.takeException(), isNull);
                expect(failures, isEmpty);
              },
              variant: bothPlatforms,
            );
          }
        }
      }

      testWidgets(
        'an outerBuilder with IntrinsicHeight lays out an overflowing status',
        (WidgetTester tester) async {
          Widget outerBuilder(Widget child) {
            return IntrinsicHeight(
              child: ColoredBox(color: const Color(0xFFFFEBEE), child: child),
            );
          }

          await pumpRefresher(
            tester,
            header: BaseHeader(outerBuilder: outerBuilder),
            footer: BaseFooter(outerBuilder: outerBuilder),
            enablePullUp: true,
            itemCount: 3,
            locale: const Locale('uk'),
            textScale: largestTextScale,
            surfaceSize: smallPhone,
          );

          expect(tester.takeException(), isNull);
          expect(textsIn(findHeader().first), findsOneWidget);
          expect(textsIn(findFooter().first), findsOneWidget);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'an icon built by a LayoutBuilder lays out an overflowing status',
        (WidgetTester tester) async {
          Widget icon() {
            return LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) =>
                  const SizedBox(width: 24, height: 24),
            );
          }

          await pumpRefresher(
            tester,
            header: BaseHeader(idleIcon: icon()),
            footer: BaseFooter(idleIcon: icon()),
            enablePullUp: true,
            itemCount: 3,
            locale: const Locale('uk'),
            textScale: largestTextScale,
            surfaceSize: smallPhone,
          );

          expect(tester.takeException(), isNull);
          expect(
            readabilityFailures(
                tester, findFooter().first, footerRect(tester), 'idle'),
            isEmpty,
          );
        },
        variant: bothPlatforms,
      );
    },
    skip: realFontsSkipReason(),
  );

  group(
    'An overflowing BaseHeader or BaseFooter status at text scales 2.0 to 3.0 '
    'on 320 to 400 px wide surfaces',
    () {
      setUpAll(loadGoldenFonts);

      for (final double textScale in largeTextScales) {
        for (final Locale locale in locales) {
          for (final IconPosition position in IconPosition.values) {
            testWidgets(
              'every BaseHeader status in ${locale.languageCode} with '
              '$position at text scale $textScale keeps $minSideMargin px '
              'from each side',
              (WidgetTester tester) async {
                final RefreshHarness harness = await pumpRefresher(
                  tester,
                  header: BaseHeader(iconPos: position),
                  locale: locale,
                  textScale: textScale,
                  surfaceSize: smallPhone,
                );
                final List<String> failures = <String>[];
                int overflowing = 0;

                for (final double width in phoneWidths) {
                  tester.view.physicalSize = Size(width, smallPhone.height);
                  await tester.pump();
                  for (final RefreshStatus status in headerStatuses) {
                    await showHeaderStatus(harness, status);
                    final Finder header = findHeader().first;
                    if (paintScale(tester, header) < 1 - 1e-6) {
                      overflowing++;
                      failures.addAll(sideMarginFailures(
                          tester,
                          header,
                          headerRect(tester),
                          '$width px ${statusName(status)}'));
                    }
                    await returnHeaderToIdle(harness);
                  }
                }

                expect(tester.takeException(), isNull);
                expect(overflowing, greaterThan(0),
                    reason: 'no status overflows, so nothing was checked');
                expect(failures, isEmpty);
              },
            );

            testWidgets(
              'every BaseFooter status in ${locale.languageCode} with '
              '$position at text scale $textScale keeps $minSideMargin px '
              'from each side',
              (WidgetTester tester) async {
                final RefreshHarness harness = await pumpRefresher(
                  tester,
                  footer: BaseFooter(iconPos: position),
                  enablePullUp: true,
                  itemCount: 3,
                  locale: locale,
                  textScale: textScale,
                  surfaceSize: smallPhone,
                );
                final List<String> failures = <String>[];
                int overflowing = 0;

                for (final double width in phoneWidths) {
                  tester.view.physicalSize = Size(width, smallPhone.height);
                  await tester.pump();
                  for (final LoadStatus status in footerStatuses) {
                    await showFooterStatus(harness, status);
                    final Finder footer = findFooter().first;
                    if (paintScale(tester, footer) < 1 - 1e-6) {
                      overflowing++;
                      failures.addAll(sideMarginFailures(
                          tester,
                          footer,
                          footerRect(tester),
                          '$width px ${statusName(status)}'));
                    }
                  }
                }
                await returnFooterToIdle(harness);

                expect(tester.takeException(), isNull);
                expect(overflowing, greaterThan(0),
                    reason: 'no status overflows, so nothing was checked');
                expect(failures, isEmpty);
              },
            );
          }
        }
      }
    },
    skip: realFontsSkipReason(),
  );
}
