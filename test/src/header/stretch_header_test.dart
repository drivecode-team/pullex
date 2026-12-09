import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../header_cases.dart';

String enumName(Object value) => value.toString().split('.').last;

void main() {
  group('StretchCircleHeader', () {
    group('full cycle', () {
      for (final StretchDismissType dismissType in StretchDismissType.values) {
        for (final StretchCircleType circleType in StretchCircleType.values) {
          testWidgets(
            'StretchCircleHeader completes a full cycle without exceptions '
            'for every dismissType and circleType '
            '(${enumName(dismissType)}, ${enumName(circleType)})',
            (WidgetTester tester) async {
              final RefreshHarness harness = await pumpRefresher(
                tester,
                header: StretchCircleHeader(
                  dismissType: dismissType,
                  circleType: circleType,
                ),
              );

              await pullToRefreshing(tester, harness);
              await pumpFor(tester, const Duration(seconds: 2));
              await completeRefresh(harness);
              await pumpFor(tester, const Duration(milliseconds: 500));

              expect(tester.takeException(), isNull);
              harness.expectHeaderLog(<RefreshStatus>[
                RefreshStatus.canRefresh,
                RefreshStatus.refreshing,
                RefreshStatus.completed,
                RefreshStatus.idle,
              ]);
              expect(harness.refreshCalls, 1);
              expect(harness.position.pixels, 0);
              expect(visibleHeaderExtent(tester), 0);
            },
            variant: bothPlatforms,
          );
        }
      }
    });

    group('layout', () {
      testWidgets(
        'rectHeight sets the layout extent while refreshing',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: StretchCircleHeader(rectHeight: 50),
          );

          await pullToRefreshing(tester, harness);
          await pumpFor(tester, const Duration(seconds: 1));

          expect(
            tester.getTopLeft(find.text('item 0')).dy -
                tester.getTopLeft(harness.scrollable).dy,
            moreOrLessEquals(50, epsilon: 0.5),
          );
          await completeRefresh(harness);
        },
      );

      // The ready animation moves the circle from the bottom of the band to
      // its centre; requestRefresh must run it like a pull does.
      testWidgets(
        'requestRefresh leaves the circle where a pull leaves it',
        (WidgetTester tester) async {
          Future<Rect> circleWhileRefreshing(
            Future<void> Function(RefreshHarness harness) start,
          ) async {
            final RefreshHarness harness = await pumpRefresher(
              tester,
              header: StretchCircleHeader(),
            );
            await start(harness);
            await pumpFor(tester, const Duration(seconds: 1));
            final Rect circle = tester.getRect(find
                .descendant(
                  of: find.descendant(
                    of: findHeader(),
                    matching: find.byType(AlignTransition),
                  ),
                  matching: find.byType(Container),
                )
                .first);
            final Rect content = tester.getRect(find.text('item 0'));
            await completeRefresh(harness);
            await tester.pumpWidget(const SizedBox());
            return circle.shift(Offset(0, -content.top));
          }

          final Rect pulled = await circleWhileRefreshing(
            (RefreshHarness harness) => pullToRefreshing(tester, harness),
          );
          final Rect requested =
              await circleWhileRefreshing((RefreshHarness harness) async {
            harness.controller.requestRefresh();
            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.refreshing,
              harness: harness,
            );
          });

          expect(requested.center.dy,
              moreOrLessEquals(pulled.center.dy, epsilon: 0.5),
              reason: 'pull $pulled, requestRefresh $requested');
        },
        variant: bothPlatforms,
      );
    });

    group('text scale', () {
      testWidgets(
        'every header and footer renders without overflow at text scale 2.0 '
        '(StretchCircleHeader)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: StretchCircleHeader(),
            textScale: 2.0,
          );

          expect(await refreshCycleErrors(tester, harness), isEmpty);
        },
      );
    });
  });

  group('StretchHeader', () {
    group('dismissType', () {
      testWidgets(
        'changing dismissType on a mounted header replaces its dismiss clip',
        (WidgetTester tester) async {
          final ValueNotifier<StretchDismissType> dismissType =
              ValueNotifier<StretchDismissType>(StretchDismissType.rectSpread);
          addTearDown(dismissType.dispose);
          await pumpRefresher(
            tester,
            header: ValueListenableBuilder<StretchDismissType>(
              valueListenable: dismissType,
              builder: (_, StretchDismissType value, __) =>
                  StretchHeader(dismissType: value),
            ),
          );
          CustomClipper<Path> dismissClipper() => tester
              .widget<ClipPath>(find
                  .descendant(
                    of: find.byType(StretchHeader, skipOffstage: false),
                    matching: find.byType(ClipPath, skipOffstage: false),
                  )
                  .first)
              .clipper!;
          final CustomClipper<Path> before = dismissClipper();

          dismissType.value = StretchDismissType.scaleToCenter;
          await tester.pump();

          expect(dismissClipper().shouldReclip(before), isTrue);
        },
      );
    });
  });
}
