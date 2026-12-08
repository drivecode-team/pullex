import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// StretchCircleHeader is rebuilt with new values like any other widget: a new
// radialRotationDuration must change the sweep speed of the radial indicator,
// and a key must reach the widget so apps can find it and control its
// identity.

const Duration initialDuration = Duration(milliseconds: 1500);

const Duration updatedDuration = Duration(milliseconds: 400);

const Duration sampleInterval = Duration(milliseconds: 100);

StretchCircleHeader radialHeader(Duration duration) {
  return StretchCircleHeader(
    circleType: StretchCircleType.radial,
    radialRotationDuration: duration,
  );
}

// The fraction of a turn the lighter sector covers. While refreshing, the
// radial indicator draws a full ring, a full circle, the sector and its ring
// segment, in that order.
double sweptFraction(WidgetTester tester) {
  final Finder painter = find.descendant(
    of: find.byType(StretchCircleHeader, skipOffstage: false),
    matching: find.byType(CustomPaint, skipOffstage: false),
    skipOffstage: false,
  );
  final List<double> sweepAngles = <double>[];
  expect(
    tester.renderObject(painter.last),
    paints
      ..everything((Symbol method, List<dynamic> arguments) {
        if (method == #drawArc) {
          sweepAngles.add(arguments[2] as double);
        }
        return true;
      }),
  );
  expect(sweepAngles, hasLength(4), reason: 'the header is not refreshing');
  return sweepAngles[2] / (math.pi * 2);
}

// How far the sector advances over [sampleInterval], as a fraction of a turn.
Future<double> sweepOverInterval(WidgetTester tester) async {
  final double before = sweptFraction(tester);
  await pumpFor(tester, sampleInterval);
  return (sweptFraction(tester) - before) % 1.0;
}

Future<void> startRefresh(WidgetTester tester, RefreshHarness harness) async {
  await pull(tester, kPullToRefresh);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    reason: 'the pull did not start a refresh',
    harness: harness,
  );
  await tester.pump(kFrame);
}

void main() {
  group('StretchCircleHeader update', () {
    final double expectedSweep =
        sampleInterval.inMicroseconds / updatedDuration.inMicroseconds;

    testWidgets(
      'a radialRotationDuration changed before a refresh sets the sweep speed',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: radialHeader(initialDuration),
        );
        await harness.rebuild(header: radialHeader(updatedDuration));

        await startRefresh(tester, harness);

        expect(await sweepOverInterval(tester), closeTo(expectedSweep, 0.01));

        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a radialRotationDuration changed during a refresh sets the sweep speed',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: radialHeader(initialDuration),
        );
        await startRefresh(tester, harness);

        await harness.rebuild(header: radialHeader(updatedDuration));
        await tester.pump(kFrame);

        expect(await sweepOverInterval(tester), closeTo(expectedSweep, 0.01));

        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
        'the key passed to StretchCircleHeader is the key of the widget',
        (WidgetTester tester) async {
      const Key key = ValueKey<String>('stretch-circle-header');
      await pumpRefresher(
        tester,
        header: StretchCircleHeader(key: key),
      );

      expect(find.byKey(key, skipOffstage: false), findsOneWidget);
    });
  });
}
