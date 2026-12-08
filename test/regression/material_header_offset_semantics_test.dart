import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// MaterialHeader.offset moves the painted indicator down. Assistive
// technology draws its focus outline from the semantics rect, so that rect
// has to move with the paint, or the outline sits above the spinner.

// A colour nothing else in the refresher paints, so the indicator's disc can
// be found in the rendered frame.
const Color discColor = Color(0xFF00C853);

const double headerOffset = 40;

// The disc's antialiased edge and the margin around it differ by a few
// pixels; a semantics rect that ignores the offset is off by 40.
const double centerTolerance = 4;

void main() {
  group('MaterialHeader with an offset while refreshing', () {
    testWidgets(
      'the semantics rect of the indicator is centred on the painted '
      'indicator',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const MaterialHeader(
            offset: headerOffset,
            backgroundColor: discColor,
          ),
        );
        harness.controller.requestRefresh();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        await pumpFor(tester, const Duration(milliseconds: 400));

        final Rect? painted = await paintedRectOfColor(tester, discColor);
        final SemanticsHandle semantics = tester.ensureSemantics();
        final Rect announced;
        try {
          await tester.pump();
          announced = globalSemanticsRect(
            tester,
            find.byType(RefreshProgressIndicator),
          );
        } finally {
          semantics.dispose();
        }

        expect(painted, isNotNull,
            reason: 'the indicator was not painted, so this test checks '
                'nothing');
        expect(
          announced.center.dy,
          moreOrLessEquals(painted!.center.dy, epsilon: centerTolerance),
          reason: 'painted disc $painted, semantics rect $announced',
        );
        expect(
          announced.center.dx,
          moreOrLessEquals(painted.center.dx, epsilon: centerTolerance),
          reason: 'painted disc $painted, semantics rect $announced',
        );

        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );
  });
}
