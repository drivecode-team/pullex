import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';
import '../helpers/indicator_visuals.dart';

// At text scale 2.0 in German on a 360 px wide phone the failed row of
// WaterDropHeader, "Aktualisierung fehlgeschlagen", was shrunk to the full
// width left beside the icon: in RTL the text started at x = 0 and in LTR the
// icon sat at x = 0, so the row touched both sides of the screen, as a
// BaseHeader status scaled to the full width did. A completed or failed row
// that has to shrink keeps a side margin. The sizes depend on glyph widths,
// so this file measures with Roboto, as the app would.

const double minSideMargin = 8;

// Content that ends within half a pixel of the margin still counts.
const double tolerance = 0.5;

const List<double> phoneWidths = <double>[320, 360, 400];

const List<double> largeTextScales = <double>[2, 3];

const List<Locale> locales = <Locale>[Locale('de'), Locale('uk')];

const double surfaceHeight = 800;

String? realFontsSkipReason() {
  return materialFontsDirectory() == null
      ? 'Roboto was not found under <flutter root>/bin/cache/artifacts/'
          'material_fonts.'
      : null;
}

Future<void> showResult(
  WidgetTester tester,
  RefreshHarness harness, {
  required bool failed,
}) async {
  await pull(tester, kPullToRefresh);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    reason: 'the pull did not start a refresh',
    harness: harness,
  );
  if (failed) {
    harness.controller.refreshFailed();
  } else {
    harness.controller.refreshCompleted();
  }
  await tester.pump();
  await tester.pump(kFrame);
  expect(
    harness.headerStatus,
    failed ? RefreshStatus.failed : RefreshStatus.completed,
    reason: harness.describe(),
  );
}

// The scale the row text is painted at: below 1 when it was shrunk to fit.
double paintScale(WidgetTester tester, Finder text) {
  return tester.getRect(text).height / paragraphOf(tester, text).size.height;
}

List<String> sideMarginFailures(
  WidgetTester tester,
  Finder header,
  String row,
) {
  final Rect bounds = headerRect(tester);
  Rect content = tester.getRect(textsIn(header));
  final Finder icons = iconsIn(header);
  for (int index = 0; index < icons.evaluate().length; index++) {
    content = content.expandToInclude(tester.getRect(icons.at(index)));
  }
  final double left = content.left - bounds.left;
  final double right = bounds.right - content.right;
  if (left < minSideMargin - tolerance || right < minSideMargin - tolerance) {
    return <String>[
      '$row at ${content.left.toStringAsFixed(1)}..'
          '${content.right.toStringAsFixed(1)} of ${bounds.left}..'
          '${bounds.right} leaves ${left.toStringAsFixed(1)} px on the left '
          'and ${right.toStringAsFixed(1)} px on the right',
    ];
  }
  return const <String>[];
}

void main() {
  group(
    'WaterDropHeader completed and failed rows at large text scales on 320 '
    'to 400 px wide surfaces',
    () {
      setUpAll(loadGoldenFonts);

      for (final double textScale in largeTextScales) {
        for (final Locale locale in locales) {
          for (final TextDirection direction in TextDirection.values) {
            testWidgets(
              'a row that shrinks in ${locale.languageCode} at text scale '
              '$textScale in ${direction.name.toUpperCase()} keeps '
              '$minSideMargin px from each side',
              (WidgetTester tester) async {
                final RefreshHarness harness = await pumpRefresher(
                  tester,
                  header: const WaterDropHeader(),
                  locale: locale,
                  textDirection: direction,
                  textScale: textScale,
                  surfaceSize: Size(phoneWidths.first, surfaceHeight),
                );
                final Finder header = findHeader().first;
                final List<String> failures = <String>[];
                int shrunk = 0;

                for (final double width in phoneWidths) {
                  tester.view.physicalSize = Size(width, surfaceHeight);
                  await tester.pump();
                  for (final bool failed in <bool>[false, true]) {
                    await showResult(tester, harness, failed: failed);
                    final Finder text = textsIn(header);
                    expect(text, findsOneWidget);
                    if (paintScale(tester, text) < 1 - 1e-6) {
                      shrunk++;
                      failures.addAll(sideMarginFailures(tester, header,
                          '$width px ${failed ? 'failed' : 'completed'}'));
                    }
                    await pumpUntil(
                      tester,
                      () => harness.headerStatus == RefreshStatus.idle,
                      reason: 'the header did not return to idle',
                      harness: harness,
                    );
                  }
                }

                expect(tester.takeException(), isNull);
                expect(shrunk, greaterThan(0),
                    reason: 'no row shrinks, so nothing was checked');
                expect(failures, isEmpty);
              },
              variant: bothPlatforms,
            );
          }
        }
      }
    },
    skip: realFontsSkipReason(),
  );
}
