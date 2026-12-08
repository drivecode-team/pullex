import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../../helpers/indicator_visuals.dart';

// A status text that wraps used to keep its lines at the start edge, so the
// lines of a centered status were ragged. Each line is now centered.
// With IconPosition.top or bottom the icon used to jump next to the text once
// the content outgrew the 60 px indicator (from about text scale 1.05); the
// icon now stays above or below the text and the content is scaled to fit.
// Only when it overflows does the icon-text gap shrink to 4 px.

const Size narrowPhone = Size(360, 800);

const String longText = 'Pull down to refresh the whole list of items';

// Text that ends within half a pixel of an edge or a center still counts.
const double tolerance = 0.5;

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

String directionName(TextDirection direction) =>
    direction == TextDirection.ltr ? 'LTR' : 'RTL';

// Each line of a text that wraps is centered. A text that wraps spans the
// whole width, so it takes a run of its own below the icon; a single line
// shares its run with the icon and that run, not the text, is centered.
List<String> centeringFailures(
  WidgetTester tester,
  Finder indicator,
  Rect bounds,
  String status,
) {
  final List<String> failures = <String>[];
  final Finder text = textsIn(indicator);
  final List<double> centers = lineCentersOf(tester, text);
  if (centers.length < 2) {
    failures.add('$status text is on one line, so it proves nothing');
    return failures;
  }
  for (int line = 0; line < centers.length; line++) {
    final double offset = centers[line] - bounds.center.dx;
    if (offset.abs() > tolerance) {
      failures.add('$status line ${line + 1} of ${centers.length} is '
          '${offset.toStringAsFixed(1)} px off center');
    }
  }
  final Finder icon = statusIconIn(indicator);
  if (icon.evaluate().isNotEmpty) {
    final Rect iconRect = tester.getRect(icon);
    if (iconRect.bottom > tester.getRect(text).top + tolerance) {
      failures.add('$status text shares a run with its icon at $iconRect');
    }
    final double offset = iconRect.center.dx - bounds.center.dx;
    if (offset.abs() > tolerance) {
      failures.add('$status icon is ${offset.toStringAsFixed(1)} px off '
          'center');
    }
  }
  return failures;
}

// A single line shares its run with the icon, so that run is centered, the
// icon and the text together, rather than the text alone.
List<String> contentCenteringFailures(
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
  final double offset = content.center.dx - bounds.center.dx;
  if (offset.abs() > tolerance) {
    return <String>[
      '$status icon and text at $content are '
          '${offset.toStringAsFixed(1)} px off center',
    ];
  }
  return const <String>[];
}

List<String> verticalLayoutFailures(
  WidgetTester tester,
  Finder indicator,
  Rect bounds,
  IconPosition position,
  String status,
) {
  final List<String> failures = <String>[];
  final Rect text = tester.getRect(textsIn(indicator));
  final List<Rect> content = <Rect>[text];
  final Finder icon = statusIconIn(indicator);
  if (icon.evaluate().isNotEmpty) {
    final Rect iconRect = tester.getRect(icon);
    content.add(iconRect);
    final bool inOrder = position == IconPosition.top
        ? iconRect.bottom <= text.top + tolerance
        : iconRect.top >= text.bottom - tolerance;
    if (!inOrder) {
      failures.add('$status icon at $iconRect is not '
          '${position == IconPosition.top ? 'above' : 'below'} the text at '
          '$text');
    }
    final double offset = iconRect.center.dx - text.center.dx;
    if (offset.abs() > tolerance) {
      failures.add('$status icon is ${offset.toStringAsFixed(1)} px off the '
          'text center');
    }
  }
  if (bounds.height > 60 + tolerance) {
    failures.add('$status indicator grew to ${bounds.height} px');
  }
  for (final Rect rect in content) {
    if (rect.top < bounds.top - tolerance ||
        rect.bottom > bounds.bottom + tolerance ||
        rect.left < bounds.left - tolerance ||
        rect.right > bounds.right + tolerance) {
      failures.add('$status content at $rect overflows the indicator at '
          '$bounds');
    }
  }
  return failures;
}

/// The gap between the icon and the text in layout pixels, before the
/// content is scaled to fit.
double layoutGap(WidgetTester tester, Finder indicator, IconPosition position) {
  final Finder text = textsIn(indicator);
  final Rect textRect = tester.getRect(text);
  final Rect iconRect = tester.getRect(statusIconIn(indicator));
  final double scale = textRect.height / paragraphOf(tester, text).size.height;
  final double painted = switch (position) {
    IconPosition.top => textRect.top - iconRect.bottom,
    IconPosition.bottom => iconRect.top - textRect.bottom,
    IconPosition.left => textRect.left - iconRect.right,
    IconPosition.right => iconRect.left - textRect.right,
  };
  return painted / scale;
}

void main() {
  group('a wrapped status text is centered line by line', () {
    for (final TextDirection direction in TextDirection.values) {
      testWidgets(
        'every line of a long BaseHeader idleText is centered in '
        '${directionName(direction)}',
        (WidgetTester tester) async {
          await pumpRefresher(
            tester,
            header: const BaseHeader(idleText: longText),
            textDirection: direction,
            surfaceSize: narrowPhone,
          );
          final Finder header = findHeader().first;
          expect(lineCentersOf(tester, textsIn(header)).length, 2,
              reason: 'the idle text does not wrap onto two lines');

          expect(
            centeringFailures(tester, header, headerRect(tester), 'idle'),
            isEmpty,
          );
        },
      );

      testWidgets(
        'every line of a long BaseFooter idleText is centered in '
        '${directionName(direction)}',
        (WidgetTester tester) async {
          await pumpRefresher(
            tester,
            footer: const BaseFooter(idleText: longText),
            enablePullUp: true,
            itemCount: 3,
            textDirection: direction,
            surfaceSize: narrowPhone,
          );
          final Finder footer = findFooter().first;
          expect(lineCentersOf(tester, textsIn(footer)).length, 2,
              reason: 'the idle text does not wrap onto two lines');

          expect(
            centeringFailures(tester, footer, footerRect(tester), 'idle'),
            isEmpty,
          );
        },
      );

      testWidgets(
        'every line of each BaseHeader status that wraps at text scale 2.0 '
        'is centered in ${directionName(direction)}',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(
              idleText: longText,
              releaseText: 'Release now to refresh the whole list of items',
              refreshingText: 'Refreshing the whole list of items, please wait',
              completeText: 'The whole list of items is refreshed and current',
              failedText: 'The whole list of items could not be refreshed',
            ),
            textDirection: direction,
            textScale: 2,
            surfaceSize: narrowPhone,
          );
          final Finder header = findHeader().first;
          final List<String> failures = <String>[];

          for (final RefreshStatus status in headerStatuses) {
            await showHeaderStatus(harness, status);
            failures.addAll(centeringFailures(
                tester, header, headerRect(tester), statusName(status)));
            await returnHeaderToIdle(harness);
          }

          expect(failures, isEmpty);
        },
      );

      testWidgets(
        'every line of each BaseFooter status that wraps at text scale 2.0 '
        'is centered in ${directionName(direction)}',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            footer: const BaseFooter(
              idleText: 'Pull up to load more items into the whole list',
              canLoadingText: 'Release now to load more items into the list',
              loadingText: 'Loading more items into the list, please wait',
              noDataText: 'There are no more items to load into this list',
              failedText: 'More items could not be loaded into the list',
            ),
            enablePullUp: true,
            itemCount: 3,
            textDirection: direction,
            textScale: 2,
            surfaceSize: narrowPhone,
          );
          final Finder footer = findFooter().first;
          final List<String> failures = <String>[];

          for (final LoadStatus status in footerStatuses) {
            await showFooterStatus(harness, status);
            failures.addAll(centeringFailures(
                tester, footer, footerRect(tester), statusName(status)));
          }
          await returnFooterToIdle(harness);

          expect(failures, isEmpty);
        },
      );
    }
  });

  group('the icon and text of a default status are centered together', () {
    for (final double textScale in <double>[1, 2]) {
      for (final TextDirection direction in TextDirection.values) {
        testWidgets(
          'each BaseHeader status at text scale $textScale in '
          '${directionName(direction)}',
          (WidgetTester tester) async {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              header: const BaseHeader(),
              textDirection: direction,
              textScale: textScale,
              surfaceSize: narrowPhone,
            );
            final Finder header = findHeader().first;
            final List<String> failures = <String>[];

            for (final RefreshStatus status in headerStatuses) {
              await showHeaderStatus(harness, status);
              failures.addAll(contentCenteringFailures(
                  tester, header, headerRect(tester), statusName(status)));
              await returnHeaderToIdle(harness);
            }

            expect(failures, isEmpty);
          },
        );

        testWidgets(
          'each BaseFooter status at text scale $textScale in '
          '${directionName(direction)}',
          (WidgetTester tester) async {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              footer: const BaseFooter(),
              enablePullUp: true,
              itemCount: 3,
              textDirection: direction,
              textScale: textScale,
              surfaceSize: narrowPhone,
            );
            final Finder footer = findFooter().first;
            final List<String> failures = <String>[];

            for (final LoadStatus status in footerStatuses) {
              await showFooterStatus(harness, status);
              failures.addAll(contentCenteringFailures(
                  tester, footer, footerRect(tester), statusName(status)));
            }
            await returnFooterToIdle(harness);

            expect(failures, isEmpty);
          },
        );
      }
    }
  });

  group('IconPosition.top and bottom stay vertical at large text scales', () {
    for (final IconPosition position in <IconPosition>[
      IconPosition.top,
      IconPosition.bottom,
    ]) {
      for (final double textScale in <double>[1.5, 2.0, 2.5, 3.0]) {
        testWidgets(
          'BaseHeader with $position at text scale $textScale keeps the icon '
          '${position == IconPosition.top ? 'above' : 'below'} the text '
          'inside the header in every status',
          (WidgetTester tester) async {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              header: BaseHeader(iconPos: position),
              textScale: textScale,
              surfaceSize: narrowPhone,
            );
            final Finder header = findHeader().first;
            final List<String> failures = <String>[];

            for (final RefreshStatus status in headerStatuses) {
              await showHeaderStatus(harness, status);
              failures.addAll(verticalLayoutFailures(tester, header,
                  headerRect(tester), position, statusName(status)));
              await returnHeaderToIdle(harness);
            }

            expect(tester.takeException(), isNull);
            expect(failures, isEmpty);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'BaseFooter with $position at text scale $textScale keeps the icon '
          '${position == IconPosition.top ? 'above' : 'below'} the text '
          'inside the footer in every status',
          (WidgetTester tester) async {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              footer: BaseFooter(iconPos: position),
              enablePullUp: true,
              itemCount: 3,
              textScale: textScale,
              surfaceSize: narrowPhone,
            );
            final Finder footer = findFooter().first;
            final List<String> failures = <String>[];

            for (final LoadStatus status in footerStatuses) {
              await showFooterStatus(harness, status);
              failures.addAll(verticalLayoutFailures(tester, footer,
                  footerRect(tester), position, statusName(status)));
            }
            await returnFooterToIdle(harness);

            expect(tester.takeException(), isNull);
            expect(failures, isEmpty);
          },
          variant: bothPlatforms,
        );
      }
    }
  });

  group('the icon-text gap', () {
    testWidgets('IconPosition.top keeps its 15 px gap when the content fits',
        (WidgetTester tester) async {
      await pumpRefresher(
        tester,
        header: const BaseHeader(iconPos: IconPosition.top),
        surfaceSize: narrowPhone,
      );

      expect(layoutGap(tester, findHeader().first, IconPosition.top),
          moreOrLessEquals(15, epsilon: tolerance));
    });

    testWidgets('IconPosition.left keeps its 15 px gap when the content fits',
        (WidgetTester tester) async {
      await pumpRefresher(
        tester,
        header: const BaseHeader(),
        surfaceSize: narrowPhone,
      );

      expect(layoutGap(tester, findHeader().first, IconPosition.left),
          moreOrLessEquals(15, epsilon: tolerance));
    });

    for (final ({IconPosition position, double textScale, bool footer}) entry
        in <({IconPosition position, double textScale, bool footer})>[
      (position: IconPosition.top, textScale: 2, footer: false),
      (position: IconPosition.top, textScale: 3, footer: false),
      (position: IconPosition.bottom, textScale: 3, footer: true),
    ]) {
      final String indicatorName = entry.footer ? 'BaseFooter' : 'BaseHeader';
      testWidgets(
        '$indicatorName with ${entry.position} shrinks the gap to 4 px when '
        'the content overflows at text scale ${entry.textScale}',
        (WidgetTester tester) async {
          await pumpRefresher(
            tester,
            header: entry.footer ? null : BaseHeader(iconPos: entry.position),
            footer: entry.footer ? BaseFooter(iconPos: entry.position) : null,
            enablePullUp: entry.footer,
            itemCount: entry.footer ? 3 : 30,
            textScale: entry.textScale,
            surfaceSize: narrowPhone,
          );
          final Finder indicator =
              entry.footer ? findFooter().first : findHeader().first;
          final Rect bounds =
              entry.footer ? footerRect(tester) : headerRect(tester);
          expect(
            verticalLayoutFailures(
                tester, indicator, bounds, entry.position, 'idle'),
            isEmpty,
          );

          expect(layoutGap(tester, indicator, entry.position),
              moreOrLessEquals(4, epsilon: tolerance));
        },
      );
    }

    testWidgets(
      'IconPosition.top with spacing 0 never gets a wider gap when the '
      'content overflows',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          header: const BaseHeader(iconPos: IconPosition.top, spacing: 0),
          textScale: 3,
          surfaceSize: narrowPhone,
        );
        final Finder header = findHeader().first;
        expect(
          verticalLayoutFailures(
              tester, header, headerRect(tester), IconPosition.top, 'idle'),
          isEmpty,
        );

        expect(layoutGap(tester, header, IconPosition.top),
            moreOrLessEquals(0, epsilon: tolerance));
      },
    );
  });
}
