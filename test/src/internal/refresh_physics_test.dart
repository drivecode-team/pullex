import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// RefreshPhysics is reachable only through PullexRefresh.builder, and the
// barrel does not export its type.
import 'package:pullex/src/internal/refresh_physics.dart';

void main() {
  group('RefreshPhysics', () {
    late RefreshController controller;

    setUp(() {
      controller = RefreshController();
    });

    tearDown(() {
      controller.dispose();
    });

    RefreshPhysics configured({int? updateFlag = 1, ScrollPhysics? parent}) {
      return RefreshPhysics(
        parent: parent,
        updateFlag: updateFlag,
        maxOverScrollExtent: 11,
        maxUnderScrollExtent: 12,
        topHitBoundary: 13,
        bottomHitBoundary: 14,
        springDescription: const SpringDescription(
          mass: 1,
          stiffness: 200,
          damping: 20,
        ),
        dragSpeedRatio: 0.7,
        enableScrollWhenTwoLevel: false,
        enableScrollWhenRefreshCompleted: true,
        controller: controller,
      );
    }

    group('applyTo', () {
      test('RefreshPhysics.applyTo keeps every field', () {
        final RefreshPhysics original = configured(updateFlag: 0);

        final RefreshPhysics applied =
            original.applyTo(const ClampingScrollPhysics());

        expect(applied, isNot(same(original)));
        expect(applied.updateFlag, 0);
        expect(applied.maxOverScrollExtent, 11);
        expect(applied.maxUnderScrollExtent, 12);
        expect(applied.topHitBoundary, 13);
        expect(applied.bottomHitBoundary, 14);
        expect(
          applied.springDescription,
          same(original.springDescription),
        );
        expect(applied.dragSpeedRatio, 0.7);
        expect(applied.enableScrollWhenTwoLevel, isFalse);
        expect(applied.enableScrollWhenRefreshCompleted, isTrue);
        expect(applied.controller, same(controller));
        expect(applied.parent, isA<ClampingScrollPhysics>());
      });

      test('applyTo keeps an existing parent and puts the ancestor above it',
          () {
        final RefreshPhysics original =
            configured(parent: const AlwaysScrollableScrollPhysics());

        final RefreshPhysics applied =
            original.applyTo(const BouncingScrollPhysics());

        expect(applied.parent, isA<AlwaysScrollableScrollPhysics>());
        expect(applied.parent!.parent, isA<BouncingScrollPhysics>());
      });
    });

    group('runtimeType', () {
      test(
          'RefreshPhysics reports BouncingScrollPhysics as its runtimeType '
          'when updateFlag is 1 and stays a RefreshPhysics for is-checks', () {
        final ScrollPhysics physics = configured(updateFlag: 1);

        // Scrollable compares runtimeType to decide whether to replace the
        // scroll position, so this override is the mechanism under test.
        expect(physics.runtimeType, BouncingScrollPhysics);
        expect(physics, isA<RefreshPhysics>());
        expect(physics, isNot(isA<BouncingScrollPhysics>()));
      });

      test('updateFlag 0 reports RefreshPhysics as its runtimeType', () {
        final ScrollPhysics physics = configured(updateFlag: 0);

        expect(physics.runtimeType, RefreshPhysics);
        expect(physics, isA<RefreshPhysics>());
      });

      test('the runtimeType changes when updateFlag toggles', () {
        expect(
          configured(updateFlag: 0).runtimeType,
          isNot(configured(updateFlag: 1).runtimeType),
        );
      });
    });

    group('shouldAcceptUserOffset', () {
      final ScrollMetrics metrics = FixedScrollMetrics(
        minScrollExtent: 0,
        maxScrollExtent: 100,
        pixels: 0,
        viewportDimension: 800,
        axisDirection: AxisDirection.down,
        devicePixelRatio: 1,
      );

      test('is false under NeverScrollableScrollPhysics', () {
        final RefreshPhysics physics =
            configured().applyTo(const NeverScrollableScrollPhysics());

        expect(physics.shouldAcceptUserOffset(metrics), isFalse);
      });

      test(
          'is true for any other parent, even when the content does not '
          'scroll', () {
        final ScrollMetrics notScrollable = FixedScrollMetrics(
          minScrollExtent: 0,
          maxScrollExtent: 0,
          pixels: 0,
          viewportDimension: 800,
          axisDirection: AxisDirection.down,
          devicePixelRatio: 1,
        );

        expect(
          configured()
              .applyTo(const ClampingScrollPhysics())
              .shouldAcceptUserOffset(notScrollable),
          isTrue,
        );
        expect(configured().shouldAcceptUserOffset(metrics), isTrue);
      });
    });

    group('frictionFactor', () {
      test(
          'is 0.52 at rest and falls quadratically with the overscroll '
          'fraction', () {
        final RefreshPhysics physics = configured();

        expect(physics.frictionFactor(0), 0.52);
        expect(physics.frictionFactor(0.5), moreOrLessEquals(0.13));
        expect(physics.frictionFactor(1), 0);
      });
    });
  });
}
