import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A front-style header in a vertical list is painted at the same vertical
// position whatever the ambient text direction is, and assistive technology
// outlines it where it is painted.

// A colour nothing else in the refresher paints, so the indicator's disc can
// be found in the rendered frame.
const Color _discColor = Color(0xFF00C853);

// The disc's antialiased edge and the margin around it differ by a few
// pixels.
const double _centerTolerance = 4;

Future<Rect> _rectWhileRefreshing(
  WidgetTester tester, {
  required Widget header,
  required Finder target,
  required TextDirection textDirection,
}) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    header: header,
    textDirection: textDirection,
  );
  harness.controller.requestRefresh();
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    harness: harness,
  );
  await pumpFor(tester, const Duration(milliseconds: 400));
  final Rect rect = tester.getRect(target);
  await completeRefresh(harness);
  // The next measurement must mount a new PullexRefresh, not hand this one a
  // new controller.
  await tester.pumpWidget(const SizedBox());
  return rect;
}

void main() {
  group('front-style header in a right-to-left vertical list', () {
    testWidgets(
      'MaterialHeader is painted at the same vertical position in RTL as in '
      'LTR',
      (WidgetTester tester) async {
        final Finder spinner = find.byType(RefreshProgressIndicator);
        final Rect ltr = await _rectWhileRefreshing(
          tester,
          header: const MaterialHeader(),
          target: spinner,
          textDirection: TextDirection.ltr,
        );
        final Rect rtl = await _rectWhileRefreshing(
          tester,
          header: const MaterialHeader(),
          target: spinner,
          textDirection: TextDirection.rtl,
        );

        expect(rtl.top, moreOrLessEquals(ltr.top, epsilon: 0.5),
            reason: 'LTR spinner $ltr, RTL spinner $rtl');
        expect(rtl.height, moreOrLessEquals(ltr.height, epsilon: 0.5));
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'BaseHeader with RefreshStyle.front is painted at the same vertical '
      'position in RTL as in LTR',
      (WidgetTester tester) async {
        final Finder text = find.text('Refreshing…');
        final Rect ltr = await _rectWhileRefreshing(
          tester,
          header: const BaseHeader(refreshStyle: RefreshStyle.front),
          target: text,
          textDirection: TextDirection.ltr,
        );
        final Rect rtl = await _rectWhileRefreshing(
          tester,
          header: const BaseHeader(refreshStyle: RefreshStyle.front),
          target: text,
          textDirection: TextDirection.rtl,
        );

        expect(rtl.top, moreOrLessEquals(ltr.top, epsilon: 0.5),
            reason: 'LTR text $ltr, RTL text $rtl');
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'MaterialHeader has its semantics rect centred on the painted '
      'indicator in RTL',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const MaterialHeader(backgroundColor: _discColor),
          textDirection: TextDirection.rtl,
        );
        harness.controller.requestRefresh();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        await pumpFor(tester, const Duration(milliseconds: 400));

        final Rect? painted = await paintedRectOfColor(tester, _discColor);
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
          announced.center,
          offsetMoreOrLessEquals(painted!.center, epsilon: _centerTolerance),
          reason: 'painted disc $painted, semantics rect $announced',
        );

        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );
  });
}
