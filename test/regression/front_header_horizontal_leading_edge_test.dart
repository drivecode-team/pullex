import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// In a horizontal list that grows to the left (right-to-left text, or a
// reversed left-to-right list) a front-style header must be painted at the
// right edge, mirroring the list that grows to the right, and assistive
// technology must outline it where it is painted.

// A colour nothing else in the refresher paints, so the indicator's disc can
// be found in the rendered frame.
const Color _discColor = Color(0xFF00C853);

// The disc's antialiased edge and the margin around it differ by a few
// pixels.
const double _centerTolerance = 4;

Future<(Rect?, Rect)> _paintedAndSemanticsRects(
  WidgetTester tester, {
  required TextDirection textDirection,
  required bool reverse,
}) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    header: const MaterialHeader(backgroundColor: _discColor),
    scrollDirection: Axis.horizontal,
    reverse: reverse,
    textDirection: textDirection,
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
    announced =
        globalSemanticsRect(tester, find.byType(RefreshProgressIndicator));
  } finally {
    semantics.dispose();
  }
  await completeRefresh(harness);
  return (painted, announced);
}

Future<double> _visibleWhileRefreshing(
  WidgetTester tester, {
  required Widget header,
  required TextDirection textDirection,
  required bool reverse,
}) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    header: header,
    scrollDirection: Axis.horizontal,
    reverse: reverse,
    textDirection: textDirection,
  );
  harness.controller.requestRefresh();
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    harness: harness,
  );
  await pumpFor(tester, const Duration(milliseconds: 400));
  final double visible = visibleHeaderExtent(tester);
  await completeRefresh(harness);
  return visible;
}

void main() {
  group('front-style header in a horizontal list growing to the left', () {
    final Map<String, Widget> headers = <String, Widget>{
      'MaterialHeader': const MaterialHeader(),
      'BaseHeader with RefreshStyle.front':
          const BaseHeader(refreshStyle: RefreshStyle.front),
    };
    const List<_LeftwardList> lists = <_LeftwardList>[
      _LeftwardList('a right-to-left list', TextDirection.rtl, reverse: false),
      _LeftwardList('a reversed left-to-right list', TextDirection.ltr,
          reverse: true),
    ];

    headers.forEach((String headerName, Widget header) {
      for (final _LeftwardList list in lists) {
        testWidgets(
          '$headerName is visible while refreshing in ${list.name}',
          (WidgetTester tester) async {
            final double visible = await _visibleWhileRefreshing(
              tester,
              header: header,
              textDirection: list.textDirection,
              reverse: list.reverse,
            );

            expect(visible, greaterThan(0),
                reason: 'the header was painted outside the viewport');
          },
          variant: bothPlatforms,
        );
      }
    });

    for (final _LeftwardList list in lists) {
      testWidgets(
        'MaterialHeader has its semantics rect centred on the painted '
        'indicator in ${list.name}',
        (WidgetTester tester) async {
          final (Rect? painted, Rect announced) =
              await _paintedAndSemanticsRects(
            tester,
            textDirection: list.textDirection,
            reverse: list.reverse,
          );

          expect(painted, isNotNull,
              reason: 'the indicator was not painted, so this test checks '
                  'nothing');
          expect(
            announced.center,
            offsetMoreOrLessEquals(painted!.center, epsilon: _centerTolerance),
            reason: 'painted disc $painted, semantics rect $announced',
          );
        },
        variant: bothPlatforms,
      );
    }
  });
}

class _LeftwardList {
  const _LeftwardList(this.name, this.textDirection, {required this.reverse});

  final String name;
  final TextDirection textDirection;
  final bool reverse;
}
