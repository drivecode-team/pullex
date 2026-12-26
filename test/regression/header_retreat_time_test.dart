import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A pull that ends short of the trigger distance springs back to the edge. A
// header that rebuilds on every scroll tick, as MaterialHeader does, must not
// slow that down: clamping physics (Android) give a restarted spring-back no
// speed towards the edge, so a restart on every frame makes it crawl.

const Duration _frame120Hz = Duration(milliseconds: 8);
const Duration _frame30Hz = Duration(milliseconds: 33);

// The spring-back takes about 340 ms to cover 90% of the way at 60 Hz.
const Duration _pullLimit = Duration(milliseconds: 400);

// After a flick the list first moves on past the edge before it turns back.
const Duration _flickLimit = Duration(milliseconds: 450);

// Longer than the slowest retreat, so a failure reports the real duration.
const Duration _watchTime = Duration(seconds: 6);

final Map<String, Widget?> _headers = <String, Widget?>{
  'MaterialHeader': const MaterialHeader(),
  'WaterDropMaterialHeader': const WaterDropMaterialHeader(),
  'the default header': null,
};

// How the list came back to the edge after a release, frame by frame.
class _Retreat {
  _Retreat(this.start, this.offsets, this.frame);

  final double start;
  final List<double> offsets;
  final Duration frame;

  double get maxOffset => offsets.reduce(math.max);

  // The time after which the list stays within 10% of the farthest offset, or
  // null when it never got there.
  Duration? get time {
    final double farthest = math.min(start, offsets.reduce(math.min));
    final int last =
        offsets.lastIndexWhere((double offset) => offset < farthest * 0.1);
    return last == offsets.length - 1 ? null : frame * (last + 2);
  }

  @override
  String toString() {
    final Duration? time = this.time;
    return 'released at ${start.toStringAsFixed(1)} px, '
        '${time == null ? 'still not back after '
            '${(frame * offsets.length).inMilliseconds} ms' : 'back within '
            '10% after ${time.inMilliseconds} ms'} '
        'with ${frame.inMilliseconds} ms frames';
  }
}

Future<_Retreat> _watchRetreat(
  RefreshHarness harness, {
  required double start,
  Duration frame = kFrame,
}) async {
  final List<double> offsets = <double>[];
  for (Duration elapsed = Duration.zero;
      elapsed < _watchTime;
      elapsed += frame) {
    await harness.tester.pump(frame);
    offsets.add(harness.position.pixels);
  }
  return _Retreat(start, offsets, frame);
}

Future<_Retreat> _pullAndRelease(
  RefreshHarness harness,
  double distance, {
  Duration frame = kFrame,
}) async {
  final TestGesture gesture = await slowPull(harness.tester, distance);
  final double start = harness.position.pixels;
  expect(start, lessThan(-10), reason: 'The pull did not reach the header.');
  await gesture.up();
  return _watchRetreat(harness, start: start, frame: frame);
}

// Moves the finger by [distance] in 10 ms steps and lifts it while moving.
Future<_Retreat> _flick(RefreshHarness harness, double distance) async {
  const int steps = 5;
  const Duration step = Duration(milliseconds: 10);
  final WidgetTester tester = harness.tester;
  final TestGesture gesture =
      await tester.startGesture(tester.getCenter(harness.scrollable));
  addTearDown(gesture.removePointer);
  Duration timeStamp = Duration.zero;
  for (int i = 0; i < steps; i++) {
    timeStamp += step;
    await gesture.moveBy(Offset(0, distance / steps), timeStamp: timeStamp);
    await tester.pump(step);
  }
  final double start = harness.position.pixels;
  await gesture.up(timeStamp: timeStamp);
  return _watchRetreat(harness, start: start);
}

void _expectBackWithin(_Retreat retreat, Duration limit) {
  expect(
    (retreat.time ?? _watchTime).inMilliseconds,
    lessThanOrEqualTo(limit.inMilliseconds),
    reason: 'The header retreats too slowly: $retreat.',
  );
}

void _expectOnlyRetreated(RefreshHarness harness, _Retreat retreat) {
  expect(retreat.maxOffset, lessThanOrEqualTo(0),
      reason: 'The list went past the edge into its content.');
  expect(retreat.offsets.last, 0);
  expect(harness.refreshCalls, 0, reason: harness.describe());
  expect(harness.headerStatus, RefreshStatus.idle);
}

// A header that shows the pull distance, so every scroll tick rebuilds it.
class _PullDistanceHeader extends StatefulWidget {
  const _PullDistanceHeader();

  @override
  State<_PullDistanceHeader> createState() => _PullDistanceHeaderState();
}

class _PullDistanceHeaderState extends State<_PullDistanceHeader> {
  double _distance = 0;

  @override
  Widget build(BuildContext context) {
    return CustomHeader(
      onOffsetChange: (double offset) => setState(() => _distance = offset),
      builder: (BuildContext context, RefreshStatus? mode) => SizedBox(
        height: 60,
        child: Text('${_distance.round()} px'),
      ),
    );
  }
}

// Rebuilds its header on every frame, whether or not the list scrolls.
class _AnimatedParentHeader extends StatefulWidget {
  const _AnimatedParentHeader();

  @override
  State<_AnimatedParentHeader> createState() => _AnimatedParentHeaderState();
}

class _AnimatedParentHeaderState extends State<_AnimatedParentHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..repeat();

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (BuildContext context, Widget? child) =>
          BaseHeader(idleText: 'Pull ${_animation.value}'),
    );
  }
}

// Clamping physics whose spring swings past the edge before it settles.
class _SpringyClampingPhysics extends ClampingScrollPhysics {
  const _SpringyClampingPhysics(this._spring, {super.parent});

  final SpringDescription _spring;

  @override
  SpringDescription get spring => _spring;

  @override
  _SpringyClampingPhysics applyTo(ScrollPhysics? ancestor) =>
      _SpringyClampingPhysics(_spring, parent: buildParent(ancestor));
}

void main() {
  group('a pull short of the trigger distance', () {
    _headers.forEach((String name, Widget? header) {
      for (final double distance in <double>[40, 80, 120]) {
        for (final Duration frame in <Duration>[kFrame, _frame120Hz]) {
          testWidgets(
            '$name is back in time after a $distance px pull '
            '(${frame.inMilliseconds} ms frames)',
            (WidgetTester tester) async {
              final RefreshHarness harness =
                  await pumpRefresher(tester, header: header);

              final _Retreat retreat =
                  await _pullAndRelease(harness, distance, frame: frame);

              _expectBackWithin(retreat, _pullLimit);
            },
            variant: bothPlatforms,
          );
        }

        testWidgets(
          '$name never passes the edge or refreshes after a $distance px pull',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                await pumpRefresher(tester, header: header);

            final _Retreat retreat = await _pullAndRelease(harness, distance);

            _expectOnlyRetreated(harness, retreat);
          },
          variant: bothPlatforms,
        );
      }

      testWidgets(
        '$name takes the same time at 30, 60 and 120 Hz',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: header);

          final List<_Retreat> retreats = <_Retreat>[
            for (final Duration frame in <Duration>[
              _frame30Hz,
              kFrame,
              _frame120Hz,
            ])
              await _pullAndRelease(harness, 80, frame: frame),
          ];

          final List<int> times = <int>[
            for (final _Retreat retreat in retreats)
              retreat.time?.inMilliseconds ?? _watchTime.inMilliseconds,
          ];
          expect(
            times.reduce(math.max) - times.reduce(math.min),
            lessThanOrEqualTo(2 * _frame30Hz.inMilliseconds),
            reason: 'The time depends on the frame rate: '
                '${retreats.join('; ')}.',
          );
        },
        variant: bothPlatforms,
      );

      testWidgets(
        '$name is back in time after a flick',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: header);

          final _Retreat retreat = await _flick(harness, 80);

          _expectBackWithin(retreat, _flickLimit);
          _expectOnlyRetreated(harness, retreat);
        },
        variant: bothPlatforms,
      );
    });
  });

  group('a header that something else rebuilds', () {
    testWidgets(
      'a CustomHeader that calls setState from onOffsetChange is back in time',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const _PullDistanceHeader());

        final _Retreat retreat = await _pullAndRelease(harness, 80);

        _expectBackWithin(retreat, _pullLimit);
        _expectOnlyRetreated(harness, retreat);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a header under a parent that rebuilds on every frame is back in time',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const _AnimatedParentHeader());

        final _Retreat retreat = await _pullAndRelease(harness, 80);

        _expectBackWithin(retreat, _pullLimit);
        _expectOnlyRetreated(harness, retreat);
      },
      variant: bothPlatforms,
    );
  });

  group('with clamping physics whose spring swings past the edge', () {
    final Map<String, SpringDescription> springs = <String, SpringDescription>{
      'damping 5':
          const SpringDescription(mass: 0.5, stiffness: 100, damping: 5),
      'damping ratio 0.7': SpringDescription.withDampingRatio(
        mass: 0.5,
        stiffness: 100,
        ratio: 0.7,
      ),
    };
    const Map<String, Widget> headers = <String, Widget>{
      'a CustomHeader that calls setState from onOffsetChange':
          _PullDistanceHeader(),
      'a header under a parent that rebuilds on every frame':
          _AnimatedParentHeader(),
    };

    springs.forEach((String springName, SpringDescription spring) {
      headers.forEach((String headerName, Widget header) {
        for (final Duration frame in <Duration>[
          _frame120Hz,
          kFrame,
          _frame30Hz,
        ]) {
          testWidgets(
            '$headerName comes to rest at the edge '
            '($springName, ${frame.inMilliseconds} ms frames)',
            (WidgetTester tester) async {
              final RefreshHarness harness = await pumpRefresher(
                tester,
                header: header,
                physics: _SpringyClampingPhysics(spring),
              );

              final _Retreat retreat =
                  await _pullAndRelease(harness, 95, frame: frame);

              expect(retreat.offsets.last, 0,
                  reason: 'The spring-back turned into a fling into the '
                      'content.');
              expect(harness.refreshCalls, 0, reason: harness.describe());
              expect(harness.headerStatus, RefreshStatus.idle);
            },
            variant: bothPlatforms,
          );
        }
      });
    });
  });

  group('after a finished refresh', () {
    Future<RefreshHarness> pumpRefreshed(WidgetTester tester) async {
      final RefreshHarness harness =
          await pumpRefresher(tester, header: const MaterialHeader());
      await pull(tester, kPullToRefresh);
      await pumpUntil(
        tester,
        () => harness.headerStatus == RefreshStatus.refreshing,
        harness: harness,
      );
      await completeRefresh(harness);
      await pumpFor(tester, const Duration(seconds: 1));
      expect(harness.position.pixels, 0);
      return harness;
    }

    testWidgets(
      'the next short pull is back in time',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefreshed(tester);

        final _Retreat retreat = await _pullAndRelease(harness, 80);

        _expectBackWithin(retreat, _pullLimit);
        expect(harness.refreshCalls, 1);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a drag from the content past the edge is back in time',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefreshed(tester);
        harness.position.jumpTo(100);
        await tester.pump();

        final _Retreat retreat = await _pullAndRelease(harness, 200);

        _expectBackWithin(retreat, _pullLimit);
        expect(harness.refreshCalls, 1);
      },
      variant: bothPlatforms,
    );
  });

  group('on iOS', () {
    // Offsets of an 80 px pull at 60 Hz, recorded with 1.1.6. The spring of
    // Flutter's bouncing physics differs between versions.
    const Map<String, List<double>> recordings = <String, List<double>>{
      'Flutter 3.27 and 3.47': <double>[
        -39.557, -38.697, -36.620, -33.887, -30.865, -27.788, -24.802, //
        -21.990, -19.398, -17.044, -14.928, -13.042, -11.372, -9.900, -8.608,
        -7.477, -6.489, -5.628, -4.878, -4.227, -3.661, -3.170, -2.744, -2.375,
        -2.056, -1.779, -1.539, -1.331, -1.152, 0,
      ],
      'Flutter 3.50': <double>[
        -39.557, -33.762, -28.850, -24.705, -21.194, -18.208, -15.662, //
        -13.485, -11.621, -10.021, -8.645, -7.462, -6.443, -5.565, -4.808,
        -4.155, -3.591, -3.104, -2.683, -2.319, -2.005, -1.711, -1.461, -1.247,
        -1.064, 0, 0, 0, 0, 0,
      ],
    };

    for (final Widget header in const <Widget>[
      MaterialHeader(),
      WaterDropMaterialHeader(),
    ]) {
      testWidgets(
        '${header.runtimeType} moves frame by frame as in 1.1.6',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: header);

          final _Retreat retreat = await _pullAndRelease(harness, 80);

          final List<double> offsets =
              retreat.offsets.sublist(0, recordings.values.first.length);
          expect(
            offsets,
            anyOf(<Matcher>[
              for (final List<double> recording in recordings.values)
                pairwiseCompare<double, double>(
                  recording,
                  (double expected, double actual) =>
                      (expected - actual).abs() < 0.01,
                  'within 0.01 px of',
                ),
            ]),
            reason:
                'The motion matches neither ${recordings.keys.join(' nor ')}'
                '. If only Flutter changed, record its offsets here too.',
          );
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );
    }
  });

  group('during the retreat', () {
    // Pulls short of the trigger, releases and stops halfway back.
    Future<void> startRetreat(RefreshHarness harness) async {
      final TestGesture gesture = await slowPull(harness.tester, 80);
      final double start = harness.position.pixels;
      await gesture.up();
      await pumpFor(harness.tester, const Duration(milliseconds: 100));
      expect(harness.position.pixels, inExclusiveRange(start, 0),
          reason: 'The list is not on its way back.');
    }

    testWidgets(
      'a new drag takes over at once and can refresh',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const MaterialHeader());
        await startRetreat(harness);

        final TestGesture gesture =
            await tester.startGesture(tester.getCenter(harness.scrollable));
        addTearDown(gesture.removePointer);
        await tester.pump();
        final double held = harness.position.pixels;
        await pumpFor(tester, const Duration(milliseconds: 300));
        expect(harness.position.pixels, held,
            reason: 'The list moved on under a resting finger.');

        await gesture.moveBy(const Offset(0, 40));
        await tester.pump();
        expect(harness.position.pixels, lessThan(held));
        await gesture.moveBy(const Offset(0, kPullToRefresh));
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.canRefresh);
        await gesture.up();
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.refreshCalls, 1, reason: harness.describe());
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'removing the refresher does not throw',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const MaterialHeader());
        await startRetreat(harness);

        await harness.unmount();
        await pumpFor(tester, const Duration(seconds: 1));

        expect(tester.takeException(), isNull);
        expect(harness.refreshCalls, 0);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'after a controller swap the list still gets back and can refresh',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const MaterialHeader());
        final RefreshController next = RefreshController();
        addTearDown(next.dispose);
        await startRetreat(harness);

        await harness.rebuild(controller: next);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.position.pixels, 0,
            reason: 'The list is still on its way back after 1100 ms.');
        expect(harness.refreshCalls, 0);

        await pull(tester, kPullToRefresh);
        await pumpFor(tester, const Duration(seconds: 1));
        expect(harness.refreshCalls, 1, reason: harness.describe());
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'the list gets back when enablePullDown is switched off',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const MaterialHeader());
        await startRetreat(harness);

        await harness.rebuild(enablePullDown: false);
        await pumpFor(tester, _pullLimit);

        expect(harness.position.pixels, moreOrLessEquals(0, epsilon: 1),
            reason: 'The list is still on its way back after 500 ms.');
        expect(harness.refreshCalls, 0);
      },
      variant: bothPlatforms,
    );
  });

  group('in other scroll directions', () {
    const Map<String, (Axis, bool, TextDirection)> directions =
        <String, (Axis, bool, TextDirection)>{
      'a reversed list': (Axis.vertical, true, TextDirection.ltr),
      'a horizontal list': (Axis.horizontal, false, TextDirection.ltr),
      'a reversed horizontal list': (Axis.horizontal, true, TextDirection.ltr),
      'a right-to-left list': (Axis.horizontal, false, TextDirection.rtl),
    };
    directions.forEach((String name, (Axis, bool, TextDirection) direction) {
      final (Axis axis, bool reverse, TextDirection textDirection) = direction;
      testWidgets(
        '$name is back in time',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const MaterialHeader(),
            scrollDirection: axis,
            reverse: reverse,
            textDirection: textDirection,
          );

          final _Retreat retreat = await _pullAndRelease(harness, 80);

          _expectBackWithin(retreat, _pullLimit);
          _expectOnlyRetreated(harness, retreat);
        },
        variant: bothPlatforms,
      );
    });
  });
}
