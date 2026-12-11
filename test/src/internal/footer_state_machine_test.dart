import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// FooterLinkProxy forwards to a state that implements LoadingProcessor, which
// the barrel does not export.
import 'package:pullex/src/internal/indicator_wrap.dart' show LoadingProcessor;

import '../../helpers/helpers.dart';
import '../../helpers/indicator_visuals.dart' show kStatusFadeSettle;

/// Height of every footer under test, so layout extents compare across kinds.
const double _footerHeight = 60;

/// Scroll extent of the default 30-item list on the 800 px surface.
const double _contentMaxScrollExtent = 30 * 50 - 800.0;

/// A footer class under test and how to build it.
abstract class _FooterKind {
  const _FooterKind(
    this.name, {
    required this.completeDuration,
    this.paintedExtent = _footerHeight,
  });

  final String name;

  /// How much of the footer is painted when it is fully in view.
  final double paintedExtent;

  /// How long the footer keeps its layout after a load ends.
  final Duration completeDuration;

  bool get supportsOnClick => true;

  /// The text the footer shows for [status], or `null` when it shows none.
  String? statusText(LoadStatus status);

  Widget build(
    GlobalKey linkKey, {
    LoadStyle loadStyle = LoadStyle.showAlways,
    VoidCallback? onClick,
  });

  /// Wraps the refresher with whatever the footer needs next to it.
  Widget host(GlobalKey linkKey, Widget child) => child;
}

class _BaseFooterKind extends _FooterKind {
  const _BaseFooterKind()
      : super('BaseFooter', completeDuration: kBaseFooterCompleteDuration);

  @override
  String? statusText(LoadStatus status) {
    return switch (status) {
      LoadStatus.idle => 'Pull up to load more',
      LoadStatus.noMore => 'No more data',
      _ => throw UnimplementedError('No text recorded for $status'),
    };
  }

  @override
  Widget build(
    GlobalKey linkKey, {
    LoadStyle loadStyle = LoadStyle.showAlways,
    VoidCallback? onClick,
  }) {
    return BaseFooter(loadStyle: loadStyle, onClick: onClick);
  }
}

class _CustomFooterKind extends _FooterKind {
  const _CustomFooterKind()
      : super('CustomFooter', completeDuration: Duration.zero);

  @override
  String? statusText(LoadStatus status) => 'custom $status';

  @override
  Widget build(
    GlobalKey linkKey, {
    LoadStyle loadStyle = LoadStyle.showAlways,
    VoidCallback? onClick,
  }) {
    return CustomFooter(
      loadStyle: loadStyle,
      onClick: onClick,
      height: _footerHeight,
      builder: (BuildContext context, LoadStatus? mode) => SizedBox(
        height: _footerHeight,
        child: Center(child: Text('custom $mode')),
      ),
    );
  }
}

class _FooterLinkProxyKind extends _FooterKind {
  const _FooterLinkProxyKind()
      : super(
          'FooterLinkProxy',
          completeDuration: Duration.zero,
          paintedExtent: 0,
        );

  @override
  bool get supportsOnClick => false;

  @override
  String? statusText(LoadStatus status) => null;

  @override
  Widget build(
    GlobalKey linkKey, {
    LoadStyle loadStyle = LoadStyle.showAlways,
    VoidCallback? onClick,
  }) {
    assert(onClick == null, 'FooterLinkProxy has no onClick');
    return FooterLinkProxy(
      linkKey: linkKey,
      loadStyle: loadStyle,
      height: _footerHeight,
    );
  }

  @override
  Widget host(GlobalKey linkKey, Widget child) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        child,
        Positioned(
          left: 0,
          top: 0,
          child: _LinkedFooter(key: linkKey),
        ),
      ],
    );
  }
}

/// The widget a [FooterLinkProxy] forwards to, as an app would place it
/// outside the scroll view.
class _LinkedFooter extends StatefulWidget {
  const _LinkedFooter({super.key});

  @override
  State<_LinkedFooter> createState() => _LinkedFooterState();
}

class _LinkedFooterState extends State<_LinkedFooter>
    implements LoadingProcessor {
  final List<LoadStatus?> modes = <LoadStatus?>[];

  @override
  void onModeChange(LoadStatus? mode) => modes.add(mode);

  @override
  void onOffsetChange(double offset) {}

  @override
  Future<void> readyToLoad() => Future<void>.value();

  @override
  Future<void> endLoading() => Future<void>.value();

  @override
  void resetValue() {}

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

const List<_FooterKind> _footerKinds = <_FooterKind>[
  _BaseFooterKind(),
  _CustomFooterKind(),
  _FooterLinkProxyKind(),
];

Future<RefreshHarness> _pumpFooter(
  WidgetTester tester,
  _FooterKind kind,
  GlobalKey linkKey, {
  LoadStyle loadStyle = LoadStyle.showAlways,
  VoidCallback? onClick,
  ConfigurationWrapper? configuration,
  int itemCount = 30,
  Key? refresherKey,
  Widget? child,
  Axis? scrollDirection,
  bool? reverse,
  TextDirection textDirection = TextDirection.ltr,
}) {
  return pumpRefresher(
    tester,
    refresherKey: refresherKey,
    header: const BaseHeader(),
    footer: kind.build(linkKey, loadStyle: loadStyle, onClick: onClick),
    enablePullUp: true,
    itemCount: itemCount,
    child: child,
    scrollDirection: scrollDirection,
    reverse: reverse,
    textDirection: textDirection,
    configuration: (Widget child) {
      final Widget hosted = kind.host(linkKey, child);
      return configuration == null ? hosted : configuration(hosted);
    },
  );
}

/// A horizontal list of [itemCount] items, 50 px wide each.
///
/// Five items end at 250 px on the 400 px wide surface, so they do not fill
/// the viewport; thirty do.
Widget _horizontalList(int itemCount) {
  return ListView.builder(
    scrollDirection: Axis.horizontal,
    itemCount: itemCount,
    itemExtent: 50,
    itemBuilder: (BuildContext context, int index) => Text('item $index'),
  );
}

/// A vertical list of [itemCount] items, 50 px tall each, as the default
/// child of [pumpRefresher] builds it.
Widget _verticalList(int itemCount) {
  return ListView.builder(
    itemCount: itemCount,
    itemExtent: 50,
    itemBuilder: (BuildContext context, int index) => Text('item $index'),
  );
}

/// The horizontal layouts a footer hidden by hideFooterWhenNotFull is checked
/// in: the footer is after the content on the right, on the left with a
/// reversed axis, and on the left again in a right-to-left app.
const List<({bool reverse, TextDirection textDirection})> _horizontalLayouts =
    <({bool reverse, TextDirection textDirection})>[
  (reverse: false, textDirection: TextDirection.ltr),
  (reverse: true, textDirection: TextDirection.ltr),
  (reverse: false, textDirection: TextDirection.rtl),
];

String _layoutName(({bool reverse, TextDirection textDirection}) layout) {
  final String direction = layout.textDirection == TextDirection.rtl
      ? 'right-to-left'
      : 'left-to-right';
  return layout.reverse ? '$direction, reversed' : direction;
}

/// Drags 300 px back towards the header from the end and lets the list settle.
Future<void> _scrollBackFromEnd(WidgetTester tester) async {
  await pull(tester, 300);
  await pumpFor(tester, const Duration(seconds: 1));
}

/// Waits until the scroll view is at rest and in range.
Future<void> _settle(WidgetTester tester, RefreshHarness harness) {
  return pumpUntil(
    tester,
    () =>
        !harness.position.outOfRange &&
        !harness.position.isScrollingNotifier.value,
    reason: 'the list did not come to rest',
    harness: harness,
  );
}

/// Asserts that the footer of [kind] presents [status]: by its text, or for
/// a [FooterLinkProxy] by the last status its linked widget received.
void _expectFooterShows(
  WidgetTester tester,
  _FooterKind kind,
  GlobalKey linkKey,
  LoadStatus status,
) {
  final String? text = kind.statusText(status);
  if (text != null) {
    expect(footerText(tester), text);
    return;
  }
  final _LinkedFooterState linked = linkKey.currentState! as _LinkedFooterState;
  expect(linked.modes, isNotEmpty);
  expect(linked.modes.last, status, reason: 'linked modes: ${linked.modes}');
}

void main() {
  for (final _FooterKind kind in _footerKinds) {
    group('${kind.name} state machine', () {
      late GlobalKey linkKey;

      setUp(() {
        linkKey = GlobalKey();
      });

      group('idle', () {
        testWidgets(
          'flinging to the end of a full list enters loading and calls '
          'onLoading once',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                await _pumpFooter(tester, kind, linkKey);

            await flingToEnd(tester);

            expect(harness.footerStatus, LoadStatus.loading);
            expect(harness.loadCalls, 1);
            harness.expectFooterLog(<LoadStatus>[
              LoadStatus.canLoading,
              LoadStatus.loading,
            ]);
            await completeLoad(harness);
            expect(harness.loadCalls, 1);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'with enableBallisticLoad false loading needs a drag into '
          'canLoading and a release',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpFooter(
              tester,
              kind,
              linkKey,
              configuration: (Widget child) => RefreshConfiguration(
                enableBallisticLoad: false,
                child: child,
              ),
            );

            // A short drag followed by a fast fling reaches the end only in
            // the ballistic phase.
            await tester.fling(harness.scrollable, const Offset(0, -100), 5000);
            await _settle(tester, harness);
            expect(
              harness.position.pixels,
              harness.position.maxScrollExtent,
              reason: 'the fling must reach the end for this test',
            );
            expect(harness.footerStatus, LoadStatus.idle);
            expect(harness.loadCalls, 0);

            await _scrollBackFromEnd(tester);
            final TestGesture gesture = await slowPullUp(tester, 400);
            expect(harness.footerStatus, LoadStatus.canLoading);
            expect(harness.loadCalls, 0);

            await release(tester, gesture);
            await pumpUntil(
              tester,
              () => harness.footerStatus == LoadStatus.loading,
              harness: harness,
            );
            expect(harness.loadCalls, 1);
            await completeLoad(harness);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'a list the user has not dragged never loads',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                await _pumpFooter(tester, kind, linkKey);

            harness.position.jumpTo(harness.position.maxScrollExtent);
            await pumpFor(tester, const Duration(seconds: 1));

            expect(harness.footerStatus, LoadStatus.idle);
            expect(harness.loadCalls, 0);
            harness.expectFooterLog(<LoadStatus>[]);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'an animateTo to the end counts as a scroll and loads',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                await _pumpFooter(tester, kind, linkKey);

            harness.position.animateTo(
              harness.position.maxScrollExtent,
              duration: const Duration(milliseconds: 300),
              curve: Curves.linear,
            );
            await pumpFor(tester, const Duration(seconds: 1));

            expect(harness.footerStatus, LoadStatus.loading);
            expect(harness.loadCalls, 1);
            harness.expectFooterLog(<LoadStatus>[LoadStatus.loading]);
            await completeLoad(harness);
          },
          variant: bothPlatforms,
        );
      });

      group('loading', () {
        testWidgets(
          'loadComplete returns loading to idle and collapses the footer '
          'after completeDuration',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpFooter(
              tester,
              kind,
              linkKey,
              loadStyle: LoadStyle.showWhenLoading,
            );
            expect(harness.position.maxScrollExtent, _contentMaxScrollExtent);

            await flingToEnd(tester);
            expect(harness.footerStatus, LoadStatus.loading);
            expect(
              harness.position.maxScrollExtent,
              _contentMaxScrollExtent + _footerHeight,
            );

            harness.controller.loadComplete();
            expect(harness.footerStatus, LoadStatus.loading);
            await tester.pump();
            await tester.pump();
            expect(harness.footerStatus, LoadStatus.idle);
            if (kind.completeDuration > Duration.zero) {
              await pumpFor(tester, kind.completeDuration - kFrame * 2);
              expect(
                harness.position.maxScrollExtent,
                _contentMaxScrollExtent + _footerHeight,
                reason: 'the footer keeps its extent for completeDuration',
              );
            }

            await pumpFor(tester, kind.completeDuration + kFrame * 4);
            await _settle(tester, harness);
            expect(harness.position.maxScrollExtent, _contentMaxScrollExtent);
            expect(harness.position.pixels, _contentMaxScrollExtent);
            expect(harness.loadCalls, 1);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'loadNoData moves loading to noMore and later gestures do not load',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                await _pumpFooter(tester, kind, linkKey);

            await flingToEnd(tester);
            await completeLoad(harness, to: LoadStatus.noMore);
            expect(harness.footerStatus, LoadStatus.noMore);

            await _scrollBackFromEnd(tester);
            await flingToEnd(tester);
            await pullUp(tester, 200);
            await pumpFor(tester, const Duration(seconds: 1));

            expect(harness.footerStatus, LoadStatus.noMore);
            expect(harness.loadCalls, 1);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'loadFailed moves loading to failed and a new gesture retries by '
          'default',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                await _pumpFooter(tester, kind, linkKey);

            await flingToEnd(tester);
            await completeLoad(harness, to: LoadStatus.failed);
            expect(harness.footerStatus, LoadStatus.failed);
            expect(harness.loadCalls, 1);

            await _scrollBackFromEnd(tester);
            expect(harness.footerStatus, LoadStatus.failed);
            await flingToEnd(tester);

            expect(harness.footerStatus, LoadStatus.loading);
            expect(harness.loadCalls, 2);
            await completeLoad(harness);
          },
          variant: bothPlatforms,
        );
      });

      group('noMore', () {
        testWidgets(
          'enableLoadingWhenNoData allows loading again from noMore',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpFooter(
              tester,
              kind,
              linkKey,
              configuration: (Widget child) => RefreshConfiguration(
                enableLoadingWhenNoData: true,
                child: child,
              ),
            );

            await flingToEnd(tester);
            await completeLoad(harness, to: LoadStatus.noMore);
            await _scrollBackFromEnd(tester);
            await flingToEnd(tester);

            expect(harness.footerStatus, LoadStatus.loading);
            expect(harness.loadCalls, 2);
            await completeLoad(harness);
          },
          variant: bothPlatforms,
        );
      });

      group('failed', () {
        testWidgets(
          'enableLoadingWhenFailed false blocks loading from failed',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpFooter(
              tester,
              kind,
              linkKey,
              configuration: (Widget child) => RefreshConfiguration(
                enableLoadingWhenFailed: false,
                child: child,
              ),
            );

            await flingToEnd(tester);
            await completeLoad(harness, to: LoadStatus.failed);
            await _scrollBackFromEnd(tester);
            await flingToEnd(tester);
            await pullUp(tester, 200);
            await pumpFor(tester, const Duration(seconds: 1));

            expect(harness.footerStatus, LoadStatus.failed);
            expect(harness.loadCalls, 1);
          },
          variant: bothPlatforms,
        );
      });

      group('short list', () {
        testWidgets(
          'on a short list a user drag up triggers loading on iOS and on '
          'Android',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                await _pumpFooter(tester, kind, linkKey, itemCount: 5);

            await pullUp(tester, 200);
            await pumpUntil(
              tester,
              () => harness.footerStatus == LoadStatus.loading,
              harness: harness,
            );

            expect(harness.loadCalls, 1);
            await completeLoad(harness);
            expect(harness.loadCalls, 1);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'on a short list with hideFooterWhenNotFull the footer is not laid '
          'out and a drag never reaches onLoading',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpFooter(
              tester,
              kind,
              linkKey,
              itemCount: 5,
              configuration: (Widget child) => RefreshConfiguration(
                hideFooterWhenNotFull: true,
                child: child,
              ),
            );
            expect(visibleFooterExtent(tester), 0);

            final TestGesture gesture = await slowPullUp(tester, 200);
            expect(visibleFooterExtent(tester), 0);
            await release(tester, gesture);
            await pumpFor(tester, const Duration(seconds: 1));

            expect(harness.footerStatus, LoadStatus.idle);
            expect(harness.loadCalls, 0);
            harness.expectFooterLog(<LoadStatus>[]);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'shouldFooterFollowWhenNotFull decides where the footer is laid out '
          'on a short list',
          (WidgetTester tester) async {
            // Five 50 px items end at 250 px on the 800 px surface.
            await _pumpFooter(tester, kind, linkKey, itemCount: 5);
            // A footer that paints nothing is laid out at its scroll offset,
            // not at the end of the viewport, so only a painted footer has a
            // position to check.
            if (kind.paintedExtent > 0) {
              expect(footerRect(tester).top, 800);
            }
            expect(visibleFooterExtent(tester), 0);

            await _pumpFooter(
              tester,
              kind,
              GlobalKey(),
              refresherKey: const ValueKey<String>('follow'),
              itemCount: 5,
              configuration: (Widget child) => RefreshConfiguration(
                shouldFooterFollowWhenNotFull: (LoadStatus? status) => true,
                child: child,
              ),
            );
            expect(footerRect(tester).top, 250);
            expect(visibleFooterExtent(tester), kind.paintedExtent);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'by default only noMore makes the footer follow the content on a '
          'short list',
          (WidgetTester tester) async {
            final RefreshController controller =
                RefreshController(initialLoadStatus: LoadStatus.noMore);
            addTearDown(controller.dispose);
            await pumpRefresher(
              tester,
              controller: controller,
              header: const BaseHeader(),
              footer: kind.build(linkKey),
              enablePullUp: true,
              itemCount: 5,
              configuration: (Widget child) => kind.host(linkKey, child),
            );

            expect(controller.footerStatus, LoadStatus.noMore);
            expect(footerRect(tester).top, 250);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'on a short list in noMore a drag up never loads and clamping '
          'physics allow no overscroll past the end',
          (WidgetTester tester) async {
            final RefreshController controller =
                RefreshController(initialLoadStatus: LoadStatus.noMore);
            addTearDown(controller.dispose);
            final RefreshHarness harness = await pumpRefresher(
              tester,
              controller: controller,
              header: const BaseHeader(),
              footer: kind.build(linkKey),
              enablePullUp: true,
              itemCount: 5,
              configuration: (Widget child) => kind.host(linkKey, child),
            );

            final TestGesture gesture = await slowPullUp(tester, 200);
            if (defaultTargetPlatform == TargetPlatform.android) {
              expect(harness.position.pixels, 0);
            } else {
              expect(harness.position.pixels, greaterThan(0));
            }
            await release(tester, gesture);
            await pumpFor(tester, const Duration(seconds: 1));

            expect(harness.footerStatus, LoadStatus.noMore);
            expect(harness.loadCalls, 0);
          },
          variant: bothPlatforms,
        );
      });

      group('horizontal', () {
        for (final ({bool reverse, TextDirection textDirection}) layout
            in _horizontalLayouts) {
          testWidgets(
            'on a short horizontal list with hideFooterWhenNotFull a drag '
            'past the end and a fling never reach onLoading '
            '(${_layoutName(layout)})',
            (WidgetTester tester) async {
              final RefreshHarness harness = await _pumpFooter(
                tester,
                kind,
                linkKey,
                child: _horizontalList(5),
                scrollDirection: Axis.horizontal,
                reverse: layout.reverse,
                textDirection: layout.textDirection,
                configuration: (Widget child) => RefreshConfiguration(
                  hideFooterWhenNotFull: true,
                  child: child,
                ),
              );
              expect(visibleFooterExtent(tester), 0);

              final TestGesture gesture = await slowPullUp(tester, 200);
              expect(visibleFooterExtent(tester), 0);
              expect(
                harness.footerStatus,
                LoadStatus.idle,
                reason: 'a hidden footer is never armed by a drag',
              );
              await release(tester, gesture);
              await pumpFor(tester, const Duration(seconds: 1));
              expect(harness.footerStatus, LoadStatus.idle);
              expect(harness.loadCalls, 0);

              await flingToEnd(tester);
              await pumpFor(tester, const Duration(seconds: 1));

              expect(harness.footerStatus, LoadStatus.idle);
              expect(harness.loadCalls, 0);
              harness.expectFooterLog(<LoadStatus>[]);
            },
            variant: bothPlatforms,
          );
        }

        for (final bool reverse in <bool>[false, true]) {
          testWidgets(
            'a horizontal list that grows to fill the viewport loads once '
            'when dragged to the end with hideFooterWhenNotFull '
            '(${reverse ? 'reversed' : 'not reversed'})',
            (WidgetTester tester) async {
              final RefreshHarness harness = await _pumpFooter(
                tester,
                kind,
                linkKey,
                child: _horizontalList(5),
                scrollDirection: Axis.horizontal,
                reverse: reverse,
                configuration: (Widget child) => RefreshConfiguration(
                  hideFooterWhenNotFull: true,
                  child: child,
                ),
              );
              expect(visibleFooterExtent(tester), 0);

              await harness.rebuild(child: _horizontalList(30));
              expect(harness.position.maxScrollExtent, greaterThan(0));
              await flingToEnd(tester);

              expect(harness.footerStatus, LoadStatus.loading);
              expect(harness.loadCalls, 1);
              harness.expectFooterLog(<LoadStatus>[
                LoadStatus.canLoading,
                LoadStatus.loading,
              ]);
              await completeLoad(harness);
              expect(harness.loadCalls, 1);
            },
            variant: bothPlatforms,
          );
        }
      });

      group('requestLoading on a footer hidden by hideFooterWhenNotFull', () {
        for (final Axis axis in Axis.values) {
          final String axisName =
              axis == Axis.vertical ? 'vertical' : 'horizontal';

          Future<RefreshHarness> pumpHidden(
            WidgetTester tester, {
            bool enableBallisticLoad = true,
          }) {
            return _pumpFooter(
              tester,
              kind,
              linkKey,
              child:
                  axis == Axis.vertical ? _verticalList(5) : _horizontalList(5),
              scrollDirection: axis,
              configuration: (Widget child) => RefreshConfiguration(
                hideFooterWhenNotFull: true,
                enableBallisticLoad: enableBallisticLoad,
                child: child,
              ),
            );
          }

          for (final bool needMove in <bool>[true, false]) {
            testWidgets(
              'calls onLoading once and loadComplete returns the footer to '
              'idle ($axisName, needMove: $needMove)',
              (WidgetTester tester) async {
                final RefreshHarness harness = await pumpHidden(tester);
                expect(visibleFooterExtent(tester), 0);

                harness.controller.requestLoading(needMove: needMove);
                await pumpFor(tester, const Duration(seconds: 1));

                expect(harness.footerStatus, LoadStatus.loading);
                expect(harness.loadCalls, 1);
                harness.expectFooterLog(<LoadStatus>[LoadStatus.loading]);

                await completeLoad(harness);
                expect(harness.footerStatus, LoadStatus.idle);
                expect(harness.loadCalls, 1);
                harness.expectFooterLog(<LoadStatus>[
                  LoadStatus.loading,
                  LoadStatus.idle,
                ]);
              },
              variant: bothPlatforms,
            );
          }

          testWidgets(
            'with needCallback false starts loading without onLoading and '
            'loadComplete returns the footer to idle ($axisName)',
            (WidgetTester tester) async {
              final RefreshHarness harness = await pumpHidden(tester);

              harness.controller.requestLoading(needCallback: false);
              await pumpFor(tester, const Duration(seconds: 1));

              expect(harness.footerStatus, LoadStatus.loading);
              expect(harness.loadCalls, 0);

              await completeLoad(harness);
              expect(harness.footerStatus, LoadStatus.idle);
              expect(harness.loadCalls, 0);
            },
            variant: bothPlatforms,
          );

          testWidgets(
            'after a requested load ends, a list that grows to fill the '
            'viewport loads again when flung to the end ($axisName)',
            (WidgetTester tester) async {
              final RefreshHarness harness = await pumpHidden(tester);
              harness.controller.requestLoading();
              await pumpFor(tester, const Duration(seconds: 1));
              await completeLoad(harness);
              final int requestedLoads = harness.loadCalls;
              harness.clearLogs();

              await harness.rebuild(
                child: axis == Axis.vertical
                    ? _verticalList(30)
                    : _horizontalList(30),
              );
              await tester.pump(kStatusFadeSettle);
              expect(
                footerText(tester) ?? '',
                isNot(contains('Loading')),
                reason: 'the footer still shows a load that has ended',
              );
              await flingToEnd(tester);

              expect(harness.footerStatus, LoadStatus.loading);
              expect(harness.loadCalls, requestedLoads + 1);
              harness.expectFooterLog(
                <LoadStatus>[LoadStatus.canLoading, LoadStatus.loading],
                reason: 'a footer still floating from the request skips '
                    'canLoading: ${harness.footerLog}',
              );
              await completeLoad(harness);
            },
            variant: bothPlatforms,
          );

          testWidgets(
            'after a requested load ends, a list that grows to fill the '
            'viewport loads again on a drag and release with '
            'enableBallisticLoad false ($axisName)',
            (WidgetTester tester) async {
              final RefreshHarness harness =
                  await pumpHidden(tester, enableBallisticLoad: false);
              harness.controller.requestLoading();
              await pumpFor(tester, const Duration(seconds: 1));
              await completeLoad(harness);
              final int requestedLoads = harness.loadCalls;

              await harness.rebuild(
                child: axis == Axis.vertical
                    ? _verticalList(30)
                    : _horizontalList(30),
              );
              harness.position.jumpTo(harness.position.maxScrollExtent - 300);
              await tester.pump();
              final TestGesture gesture = await slowPullUp(tester, 500);
              expect(harness.footerStatus, LoadStatus.canLoading);
              await release(tester, gesture);
              await pumpUntil(
                tester,
                () => harness.footerStatus == LoadStatus.loading,
                harness: harness,
              );

              expect(harness.loadCalls, requestedLoads + 1);
              await completeLoad(harness);
            },
            variant: bothPlatforms,
          );
        }
      });

      group('loadNoData on a footer hidden by hideFooterWhenNotFull', () {
        for (final Axis axis in Axis.values) {
          final String axisName =
              axis == Axis.vertical ? 'vertical' : 'horizontal';

          Future<RefreshHarness> pumpHidden(WidgetTester tester) {
            return _pumpFooter(
              tester,
              kind,
              linkKey,
              child:
                  axis == Axis.vertical ? _verticalList(5) : _horizontalList(5),
              scrollDirection: axis,
              configuration: (Widget child) => RefreshConfiguration(
                hideFooterWhenNotFull: true,
                child: child,
              ),
            );
          }

          // The footer sliver takes a new status into account only when the
          // list is laid out again, so each check follows a pull towards the
          // header, which moves the list on both platforms without reaching
          // the refresh trigger, instead of pinning when the footer appears.
          Future<void> setStatusAndRelayout(
            WidgetTester tester,
            RefreshHarness harness,
            VoidCallback setStatus,
          ) async {
            setStatus();
            await tester.pump();
            await tester.pump();
            await pull(tester, kPullBelowTrigger);
            await pumpFor(tester, const Duration(seconds: 1));
            await tester.pump(kStatusFadeSettle);
            expect(harness.refreshCalls, 0);
          }

          testWidgets(
            'loadNoData and a relayout show the footer in noMore ($axisName)',
            (WidgetTester tester) async {
              final RefreshHarness harness = await pumpHidden(tester);
              expect(visibleFooterExtent(tester), 0);

              await setStatusAndRelayout(
                tester,
                harness,
                harness.controller.loadNoData,
              );

              expect(harness.footerStatus, LoadStatus.noMore);
              if (kind.paintedExtent > 0) {
                expect(
                  visibleFooterExtent(tester),
                  greaterThan(0),
                  reason: 'hideFooterWhenNotFull hides the footer only while '
                      'the status is not noMore',
                );
              }
              _expectFooterShows(tester, kind, linkKey, LoadStatus.noMore);
              expect(harness.loadCalls, 0);
            },
            variant: bothPlatforms,
          );

          testWidgets(
            'resetNoData and a relayout hide the footer again in idle '
            '($axisName)',
            (WidgetTester tester) async {
              final RefreshHarness harness = await pumpHidden(tester);
              await setStatusAndRelayout(
                tester,
                harness,
                harness.controller.loadNoData,
              );
              _expectFooterShows(tester, kind, linkKey, LoadStatus.noMore);

              await setStatusAndRelayout(
                tester,
                harness,
                harness.controller.resetNoData,
              );

              expect(harness.footerStatus, LoadStatus.idle);
              _expectFooterShows(tester, kind, linkKey, LoadStatus.idle);
              expect(visibleFooterExtent(tester), 0);
              expect(harness.loadCalls, 0);
            },
            variant: bothPlatforms,
          );

          testWidgets(
            'a drag towards the footer after loadNoData keeps noMore and '
            'never loads ($axisName)',
            (WidgetTester tester) async {
              final RefreshHarness harness = await pumpHidden(tester);
              harness.controller.loadNoData();
              await tester.pump();
              await tester.pump();

              await pullUp(tester, 100);
              await pumpFor(tester, const Duration(seconds: 1));
              await tester.pump(kStatusFadeSettle);

              expect(
                harness.footerStatus,
                LoadStatus.noMore,
                reason: 'only resetNoData leaves noMore',
              );
              harness.expectFooterLog(<LoadStatus>[LoadStatus.noMore]);
              _expectFooterShows(tester, kind, linkKey, LoadStatus.noMore);
              expect(harness.loadCalls, 0);
            },
            variant: bothPlatforms,
          );
        }
      });

      group('LoadStyle', () {
        final Map<LoadStyle, List<double>> extentsByStyle =
            <LoadStyle, List<double>>{
          LoadStyle.showAlways: <double>[
            _footerHeight,
            _footerHeight,
            _footerHeight,
          ],
          LoadStyle.hideAlways: <double>[0, 0, 0],
          LoadStyle.showWhenLoading: <double>[0, _footerHeight, 0],
        };
        for (final LoadStyle style in extentsByStyle.keys) {
          testWidgets(
            'LoadStyle showAlways, hideAlways and showWhenLoading give the '
            'documented layout extent per status '
            '(${style.toString().split('.').last}: idle, loading, noMore)',
            (WidgetTester tester) async {
              final RefreshHarness harness =
                  await _pumpFooter(tester, kind, linkKey, loadStyle: style);
              double footerExtent() =>
                  harness.position.maxScrollExtent - _contentMaxScrollExtent;

              final List<double> extents = <double>[footerExtent()];
              await flingToEnd(tester);
              expect(harness.footerStatus, LoadStatus.loading);
              extents.add(footerExtent());
              await completeLoad(harness, to: LoadStatus.noMore);
              extents.add(footerExtent());

              expect(extents, extentsByStyle[style]);
            },
            variant: bothPlatforms,
          );
        }
      });

      if (kind.supportsOnClick) {
        group('onClick', () {
          testWidgets(
            'tapping the footer calls onClick',
            (WidgetTester tester) async {
              int clicks = 0;
              final RefreshHarness harness = await _pumpFooter(
                tester,
                kind,
                linkKey,
                onClick: () => clicks++,
              );
              harness.position.jumpTo(harness.position.maxScrollExtent);
              await tester.pump();

              await tester.tap(
                find
                    .descendant(
                      of: findFooter(),
                      matching: find.byType(GestureDetector),
                    )
                    .first,
              );
              await tester.pump();

              expect(clicks, 1);
              expect(harness.footerStatus, LoadStatus.idle);
              expect(harness.loadCalls, 0);
            },
            variant: bothPlatforms,
          );
        });
      }

      group('haptics', () {
        testWidgets(
          'enableLoadMoreVibrate sends one haptic on loading and none by '
          'default',
          (WidgetTester tester) async {
            final PlatformCallRecorder calls = recordPlatformCalls(tester);
            RefreshHarness harness = await _pumpFooter(tester, kind, linkKey);
            await flingToEnd(tester);
            expect(harness.footerStatus, LoadStatus.loading);
            expect(calls.haptics, isEmpty);
            await completeLoad(harness);

            harness = await _pumpFooter(
              tester,
              kind,
              GlobalKey(),
              refresherKey: const ValueKey<String>('vibrate'),
              configuration: (Widget child) => RefreshConfiguration(
                enableLoadMoreVibrate: true,
                child: child,
              ),
            );
            await flingToEnd(tester);
            expect(harness.footerStatus, LoadStatus.loading);
            expect(calls.hapticTypes, <String?>[null]);
            await completeLoad(harness);
          },
          variant: bothPlatforms,
        );
      });
    });
  }

  group('BaseFooter', () {
    testWidgets(
      'BaseFooter shows the idle prompt immediately after loadComplete with '
      'LoadStyle.showAlways',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );
        await flingToEnd(tester);
        expect(footerText(tester), 'Loading…');

        harness.controller.loadComplete();
        await tester.pump();
        await tester.pump();
        await tester.pump(kStatusFadeSettle);

        expect(harness.footerStatus, LoadStatus.idle);
        expect(footerText(tester), 'Pull up to load more');
        expect(visibleFooterExtent(tester), greaterThan(0));
        await completeLoad(harness);
      },
      variant: bothPlatforms,
    );
  });
}
