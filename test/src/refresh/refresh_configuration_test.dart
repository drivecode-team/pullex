import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';

const Widget _child = SizedBox.shrink();

Widget _headerFromBuilder() => const BaseHeader(idleText: 'header builder');

Widget _footerFromBuilder() => const BaseFooter(idleText: 'footer builder');

bool _followAlways(LoadStatus? status) => true;

// Every field of a configuration, by name. Functions and SpringDescription
// compare by identity, which is what inheritance must preserve.
Map<String, Object?> _fields(RefreshConfiguration c) => <String, Object?>{
      'headerBuilder': c.headerBuilder,
      'footerBuilder': c.footerBuilder,
      'springDescription': c.springDescription,
      'skipCanRefresh': c.skipCanRefresh,
      'shouldFooterFollowWhenNotFull': c.shouldFooterFollowWhenNotFull,
      'hideFooterWhenNotFull': c.hideFooterWhenNotFull,
      'enableScrollWhenTwoLevel': c.enableScrollWhenTwoLevel,
      'enableScrollWhenRefreshCompleted': c.enableScrollWhenRefreshCompleted,
      'enableBallisticRefresh': c.enableBallisticRefresh,
      'enableBallisticLoad': c.enableBallisticLoad,
      'enableLoadingWhenFailed': c.enableLoadingWhenFailed,
      'enableLoadingWhenNoData': c.enableLoadingWhenNoData,
      'headerTriggerDistance': c.headerTriggerDistance,
      'twiceTriggerDistance': c.twiceTriggerDistance,
      'closeTwoLevelDistance': c.closeTwoLevelDistance,
      'footerTriggerDistance': c.footerTriggerDistance,
      'dragSpeedRatio': c.dragSpeedRatio,
      'maxOverScrollExtent': c.maxOverScrollExtent,
      'maxUnderScrollExtent': c.maxUnderScrollExtent,
      'topHitBoundary': c.topHitBoundary,
      'bottomHitBoundary': c.bottomHitBoundary,
      'enableRefreshVibrate': c.enableRefreshVibrate,
      'enableLoadMoreVibrate': c.enableLoadMoreVibrate,
    };

// An ancestor where every field differs from the defaults.
final RefreshConfiguration _ancestor = RefreshConfiguration(
  headerBuilder: _headerFromBuilder,
  footerBuilder: _footerFromBuilder,
  springDescription:
      const SpringDescription(mass: 1, stiffness: 100, damping: 10),
  skipCanRefresh: true,
  shouldFooterFollowWhenNotFull: _followAlways,
  hideFooterWhenNotFull: true,
  enableScrollWhenTwoLevel: false,
  enableScrollWhenRefreshCompleted: true,
  enableBallisticRefresh: true,
  enableBallisticLoad: false,
  enableLoadingWhenFailed: false,
  enableLoadingWhenNoData: true,
  headerTriggerDistance: 90,
  twiceTriggerDistance: 160,
  closeTwoLevelDistance: 70,
  footerTriggerDistance: 25,
  dragSpeedRatio: 0.5,
  maxOverScrollExtent: 100,
  maxUnderScrollExtent: 30,
  topHitBoundary: 40,
  bottomHitBoundary: 50,
  enableRefreshVibrate: true,
  enableLoadMoreVibrate: true,
  child: _child,
);

typedef _CopyAncestor = RefreshConfiguration Function(BuildContext context);

class _OverrideRow {
  const _OverrideRow(this.field, this.value, this.copy);

  final String field;
  final Object value;
  final _CopyAncestor copy;
}

Widget _otherHeader() => const BaseHeader(idleText: 'other');

Widget _otherFooter() => const BaseFooter(idleText: 'other');

bool _followNever(LoadStatus? status) => false;

const SpringDescription _otherSpring =
    SpringDescription(mass: 3, stiffness: 200, damping: 20);

final List<_OverrideRow> _overrideRows = <_OverrideRow>[
  _OverrideRow(
      'headerBuilder',
      _otherHeader,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, headerBuilder: _otherHeader, child: _child)),
  _OverrideRow(
      'footerBuilder',
      _otherFooter,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, footerBuilder: _otherFooter, child: _child)),
  _OverrideRow(
      'springDescription',
      _otherSpring,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, springDescription: _otherSpring, child: _child)),
  _OverrideRow(
      'skipCanRefresh',
      false,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, skipCanRefresh: false, child: _child)),
  _OverrideRow(
      'shouldFooterFollowWhenNotFull',
      _followNever,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c,
          shouldFooterFollowWhenNotFull: _followNever,
          child: _child)),
  _OverrideRow(
      'hideFooterWhenNotFull',
      false,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, hideFooterWhenNotFull: false, child: _child)),
  _OverrideRow(
      'enableScrollWhenTwoLevel',
      true,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, enableScrollWhenTwoLevel: true, child: _child)),
  _OverrideRow(
      'enableScrollWhenRefreshCompleted',
      false,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, enableScrollWhenRefreshCompleted: false, child: _child)),
  _OverrideRow(
      'enableBallisticRefresh',
      false,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, enableBallisticRefresh: false, child: _child)),
  _OverrideRow(
      'enableBallisticLoad',
      true,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, enableBallisticLoad: true, child: _child)),
  _OverrideRow(
      'enableLoadingWhenFailed',
      true,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, enableLoadingWhenFailed: true, child: _child)),
  _OverrideRow(
      'enableLoadingWhenNoData',
      false,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, enableLoadingWhenNoData: false, child: _child)),
  _OverrideRow(
      'headerTriggerDistance',
      95.0,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, headerTriggerDistance: 95, child: _child)),
  _OverrideRow(
      'twiceTriggerDistance',
      170.0,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, twiceTriggerDistance: 170, child: _child)),
  _OverrideRow(
      'closeTwoLevelDistance',
      75.0,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, closeTwoLevelDistance: 75, child: _child)),
  _OverrideRow(
      'footerTriggerDistance',
      35.0,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, footerTriggerDistance: 35, child: _child)),
  _OverrideRow(
      'dragSpeedRatio',
      0.8,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, dragSpeedRatio: 0.8, child: _child)),
  _OverrideRow(
      'maxOverScrollExtent',
      110.0,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, maxOverScrollExtent: 110, child: _child)),
  _OverrideRow(
      'maxUnderScrollExtent',
      35.0,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, maxUnderScrollExtent: 35, child: _child)),
  _OverrideRow(
      'topHitBoundary',
      45.0,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, topHitBoundary: 45, child: _child)),
  _OverrideRow(
      'bottomHitBoundary',
      55.0,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, bottomHitBoundary: 55, child: _child)),
  _OverrideRow(
      'enableRefreshVibrate',
      false,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, enableRefreshVibrate: false, child: _child)),
  _OverrideRow(
      'enableLoadMoreVibrate',
      false,
      (BuildContext c) => RefreshConfiguration.copyAncestor(
          context: c, enableLoadMoreVibrate: false, child: _child)),
];

// Builds [copy] below [_ancestor] and returns the configuration it created.
Future<RefreshConfiguration> _copyBelowAncestor(
  WidgetTester tester,
  _CopyAncestor copy,
) async {
  late RefreshConfiguration result;
  await tester.pumpWidget(RefreshConfiguration(
    headerBuilder: _ancestor.headerBuilder,
    footerBuilder: _ancestor.footerBuilder,
    springDescription: _ancestor.springDescription,
    skipCanRefresh: _ancestor.skipCanRefresh,
    shouldFooterFollowWhenNotFull: _ancestor.shouldFooterFollowWhenNotFull,
    hideFooterWhenNotFull: _ancestor.hideFooterWhenNotFull,
    enableScrollWhenTwoLevel: _ancestor.enableScrollWhenTwoLevel,
    enableScrollWhenRefreshCompleted:
        _ancestor.enableScrollWhenRefreshCompleted,
    enableBallisticRefresh: _ancestor.enableBallisticRefresh,
    enableBallisticLoad: _ancestor.enableBallisticLoad,
    enableLoadingWhenFailed: _ancestor.enableLoadingWhenFailed,
    enableLoadingWhenNoData: _ancestor.enableLoadingWhenNoData,
    headerTriggerDistance: _ancestor.headerTriggerDistance,
    twiceTriggerDistance: _ancestor.twiceTriggerDistance,
    closeTwoLevelDistance: _ancestor.closeTwoLevelDistance,
    footerTriggerDistance: _ancestor.footerTriggerDistance,
    dragSpeedRatio: _ancestor.dragSpeedRatio,
    maxOverScrollExtent: _ancestor.maxOverScrollExtent,
    maxUnderScrollExtent: _ancestor.maxUnderScrollExtent,
    topHitBoundary: _ancestor.topHitBoundary,
    bottomHitBoundary: _ancestor.bottomHitBoundary,
    enableRefreshVibrate: _ancestor.enableRefreshVibrate,
    enableLoadMoreVibrate: _ancestor.enableLoadMoreVibrate,
    child: Builder(builder: (BuildContext context) {
      result = copy(context);
      return result;
    }),
  ));
  return result;
}

class _ChangeRow {
  const _ChangeRow(this.field, this.changed);

  final String field;
  final RefreshConfiguration changed;
}

// One row per field; each differs from the defaults in that field only.
// Indicators and physics read every field, so a change of any of them must
// reach a mounted refresher.
final List<_ChangeRow> _listedChanges = <_ChangeRow>[
  const _ChangeRow('headerBuilder',
      RefreshConfiguration(headerBuilder: _headerFromBuilder, child: _child)),
  const _ChangeRow('footerBuilder',
      RefreshConfiguration(footerBuilder: _footerFromBuilder, child: _child)),
  const _ChangeRow(
      'springDescription',
      RefreshConfiguration(
          springDescription:
              SpringDescription(mass: 1, stiffness: 100, damping: 10),
          child: _child)),
  const _ChangeRow(
      'shouldFooterFollowWhenNotFull',
      RefreshConfiguration(
          shouldFooterFollowWhenNotFull: _followAlways, child: _child)),
  const _ChangeRow('enableBallisticLoad',
      RefreshConfiguration(enableBallisticLoad: false, child: _child)),
  const _ChangeRow('enableLoadingWhenNoData',
      RefreshConfiguration(enableLoadingWhenNoData: true, child: _child)),
  const _ChangeRow('skipCanRefresh',
      RefreshConfiguration(skipCanRefresh: true, child: _child)),
  const _ChangeRow('hideFooterWhenNotFull',
      RefreshConfiguration(hideFooterWhenNotFull: true, child: _child)),
  const _ChangeRow(
      'dragSpeedRatio', RefreshConfiguration(dragSpeedRatio: 2, child: _child)),
  const _ChangeRow(
      'enableScrollWhenRefreshCompleted',
      RefreshConfiguration(
          enableScrollWhenRefreshCompleted: true, child: _child)),
  const _ChangeRow('enableBallisticRefresh',
      RefreshConfiguration(enableBallisticRefresh: true, child: _child)),
  const _ChangeRow('enableScrollWhenTwoLevel',
      RefreshConfiguration(enableScrollWhenTwoLevel: false, child: _child)),
  const _ChangeRow('closeTwoLevelDistance',
      RefreshConfiguration(closeTwoLevelDistance: 90, child: _child)),
  const _ChangeRow('footerTriggerDistance',
      RefreshConfiguration(footerTriggerDistance: 30, child: _child)),
  const _ChangeRow('headerTriggerDistance',
      RefreshConfiguration(headerTriggerDistance: 100, child: _child)),
  const _ChangeRow('twiceTriggerDistance',
      RefreshConfiguration(twiceTriggerDistance: 200, child: _child)),
  const _ChangeRow('maxUnderScrollExtent',
      RefreshConfiguration(maxUnderScrollExtent: 10, child: _child)),
  const _ChangeRow('maxOverScrollExtent',
      RefreshConfiguration(maxOverScrollExtent: 10, child: _child)),
  const _ChangeRow('enableLoadingWhenFailed',
      RefreshConfiguration(enableLoadingWhenFailed: false, child: _child)),
  const _ChangeRow('topHitBoundary',
      RefreshConfiguration(topHitBoundary: 10, child: _child)),
  const _ChangeRow('enableRefreshVibrate',
      RefreshConfiguration(enableRefreshVibrate: true, child: _child)),
  const _ChangeRow('enableLoadMoreVibrate',
      RefreshConfiguration(enableLoadMoreVibrate: true, child: _child)),
  const _ChangeRow('bottomHitBoundary',
      RefreshConfiguration(bottomHitBoundary: 10, child: _child)),
];

void main() {
  group('RefreshConfiguration', () {
    group('defaults', () {
      test('defaults match the documented values', () {
        const RefreshConfiguration configuration =
            RefreshConfiguration(child: _child);

        final Map<String, Object?> expected = <String, Object?>{
          'headerBuilder': null,
          'footerBuilder': null,
          'skipCanRefresh': false,
          'shouldFooterFollowWhenNotFull': null,
          'hideFooterWhenNotFull': false,
          'enableScrollWhenTwoLevel': true,
          'enableScrollWhenRefreshCompleted': false,
          'enableBallisticRefresh': false,
          'enableBallisticLoad': true,
          'enableLoadingWhenFailed': true,
          'enableLoadingWhenNoData': false,
          'headerTriggerDistance': 80.0,
          'twiceTriggerDistance': 150.0,
          'closeTwoLevelDistance': 80.0,
          'footerTriggerDistance': 15.0,
          'dragSpeedRatio': 1.0,
          'maxOverScrollExtent': null,
          'maxUnderScrollExtent': null,
          'topHitBoundary': null,
          'bottomHitBoundary': null,
          'enableRefreshVibrate': false,
          'enableLoadMoreVibrate': false,
        };
        final Map<String, Object?> actual = _fields(configuration)
          ..remove('springDescription');
        expect(actual.keys, unorderedEquals(expected.keys));
        for (final String field in expected.keys) {
          expect(actual[field], expected[field], reason: field);
        }
        final SpringDescription spring = configuration.springDescription;
        expect(spring.mass, 2.2);
        expect(spring.stiffness, 150);
        expect(spring.damping, 16);
      });

      testWidgets(
          'a PullexRefresh without an ancestor provides the default '
          'configuration to its indicators', (WidgetTester tester) async {
        await pumpRefresher(tester, header: const BaseHeader());

        final BuildContext headerContext = tester.element(findHeader().first);
        final RefreshConfiguration? provided =
            RefreshConfiguration.of(headerContext);

        expect(provided, isNotNull);
        expect(
            _fields(provided!)..remove('springDescription'),
            _fields(const RefreshConfiguration(child: _child))
              ..remove('springDescription'));
      });
    });

    group('copyAncestor', () {
      testWidgets('copyAncestor inherits every field it does not override',
          (WidgetTester tester) async {
        final Map<String, Object?> inherited = _fields(_ancestor);
        final RefreshConfiguration plain = await _copyBelowAncestor(
          tester,
          (BuildContext c) =>
              RefreshConfiguration.copyAncestor(context: c, child: _child),
        );
        expect(_fields(plain), inherited,
            reason: 'copyAncestor without overrides');

        expect(
          _overrideRows.map((_OverrideRow row) => row.field),
          unorderedEquals(inherited.keys),
          reason: 'one row per field',
        );
        for (final _OverrideRow row in _overrideRows) {
          final RefreshConfiguration copy =
              await _copyBelowAncestor(tester, row.copy);
          final Map<String, Object?> actual = _fields(copy);
          for (final String field in inherited.keys) {
            expect(
              actual[field],
              same(field == row.field ? row.value : inherited[field]),
              reason: '$field when only ${row.field} is overridden',
            );
          }
        }
      });

      testWidgets('copyAncestor without an ancestor asserts',
          (WidgetTester tester) async {
        await tester.pumpWidget(Builder(
          builder: (BuildContext context) => RefreshConfiguration.copyAncestor(
              context: context, child: _child),
        ));

        final Object? error = tester.takeException();
        expect(error, isA<AssertionError>());
        expect(error.toString(),
            contains('No ancestor RefreshConfiguration found'));
      });
    });

    group('updateShouldNotify', () {
      test('updateShouldNotify is true when any field changes', () {
        const RefreshConfiguration defaults =
            RefreshConfiguration(child: _child);
        expect(
          _listedChanges.map((_ChangeRow row) => row.field),
          unorderedEquals(_fields(defaults).keys),
          reason: 'one row per field',
        );
        for (final _ChangeRow row in _listedChanges) {
          expect(row.changed.updateShouldNotify(defaults), isTrue,
              reason: row.field);
          expect(defaults.updateShouldNotify(row.changed), isTrue,
              reason: '${row.field}, reversed');
        }
      });

      test('updateShouldNotify is false when no field changes', () {
        final RefreshConfiguration a = RefreshConfiguration(child: _child);
        final RefreshConfiguration b = RefreshConfiguration(child: _child);

        expect(identical(a, b), isFalse);
        expect(a.updateShouldNotify(b), isFalse);
      });
    });

    group('asserts', () {
      test('non-positive trigger distances and dragSpeedRatio assert', () {
        final Map<String, RefreshConfiguration Function(double)> builders =
            <String, RefreshConfiguration Function(double)>{
          'headerTriggerDistance': (double v) =>
              RefreshConfiguration(headerTriggerDistance: v, child: _child),
          'twiceTriggerDistance': (double v) =>
              RefreshConfiguration(twiceTriggerDistance: v, child: _child),
          'closeTwoLevelDistance': (double v) =>
              RefreshConfiguration(closeTwoLevelDistance: v, child: _child),
          'dragSpeedRatio': (double v) =>
              RefreshConfiguration(dragSpeedRatio: v, child: _child),
        };
        for (final String field in builders.keys) {
          for (final double value in <double>[0, -1]) {
            expect(() => builders[field]!(value), throwsAssertionError,
                reason: '$field: $value');
          }
          expect(() => builders[field]!(0.1), returnsNormally,
              reason: '$field: 0.1');
        }
      });

      test('footerTriggerDistance accepts zero and negative values', () {
        for (final double value in <double>[0, -15]) {
          expect(
            () => RefreshConfiguration(
                footerTriggerDistance: value, child: _child),
            returnsNormally,
            reason: 'footerTriggerDistance: $value',
          );
        }
      });
    });

    group('headerBuilder and footerBuilder', () {
      testWidgets(
          'headerBuilder and footerBuilder supply the indicators when '
          'PullexRefresh has none', (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          enablePullUp: true,
          configuration: (Widget child) => RefreshConfiguration(
            headerBuilder: _headerFromBuilder,
            footerBuilder: _footerFromBuilder,
            child: child,
          ),
        );

        expect(headerText(tester), 'header builder');
        expect(footerText(tester), 'footer builder');
      });

      testWidgets('an explicit header and footer win over the builders',
          (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          header: const BaseHeader(idleText: 'explicit header'),
          footer: const BaseFooter(idleText: 'explicit footer'),
          enablePullUp: true,
          configuration: (Widget child) => RefreshConfiguration(
            headerBuilder: _headerFromBuilder,
            footerBuilder: _footerFromBuilder,
            child: child,
          ),
        );

        expect(headerText(tester), 'explicit header');
        expect(footerText(tester), 'explicit footer');
      });

      testWidgets('builders are not used for disabled indicators',
          (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          enablePullDown: false,
          configuration: (Widget child) => RefreshConfiguration(
            headerBuilder: _headerFromBuilder,
            footerBuilder: _footerFromBuilder,
            child: child,
          ),
        );

        expect(findHeader(), findsNothing);
        expect(findFooter(), findsNothing);
      });
    });
  });
}
