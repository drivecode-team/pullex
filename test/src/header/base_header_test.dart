import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show CircularProgressIndicator, Icons;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../../helpers/indicator_visuals.dart' show kStatusFadeSettle;
import '../header_cases.dart';

Finder idleIcon() => find.byIcon(Icons.arrow_downward, skipOffstage: false);

Finder idleText() => find.text('Pull down to refresh', skipOffstage: false);

Finder inHeader(Finder matching) =>
    find.descendant(of: findHeader(), matching: matching, skipOffstage: false);

Finder inFooter(Finder matching) =>
    find.descendant(of: findFooter(), matching: matching, skipOffstage: false);

void main() {
  group('BaseHeader', () {
    group('iconPos', () {
      testWidgets(
        'BaseHeader orders icon and text for iconPos left, right, top and '
        'bottom',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
          );
          final Map<IconPosition, bool Function(Rect icon, Rect text)>
              expectedOrder = <IconPosition, bool Function(Rect, Rect)>{
            IconPosition.left: (Rect icon, Rect text) =>
                icon.right <= text.left,
            IconPosition.right: (Rect icon, Rect text) =>
                icon.left >= text.right,
            IconPosition.top: (Rect icon, Rect text) => icon.bottom <= text.top,
            IconPosition.bottom: (Rect icon, Rect text) =>
                icon.top >= text.bottom,
          };

          for (final IconPosition position in IconPosition.values) {
            await harness.rebuild(header: BaseHeader(iconPos: position));
            final Rect icon = tester.getRect(idleIcon());
            final Rect text = tester.getRect(idleText());
            expect(expectedOrder[position]!(icon, text), isTrue,
                reason: '$position placed the icon at $icon and the text at '
                    '$text');
          }
        },
      );

      testWidgets(
        'iconPos left keeps the icon on the physical left in RTL',
        (WidgetTester tester) async {
          await pumpRefresher(
            tester,
            header: const BaseHeader(),
            textDirection: TextDirection.rtl,
          );

          expect(tester.getRect(idleIcon()).right,
              lessThanOrEqualTo(tester.getRect(idleText()).left));
        },
      );

      testWidgets(
        'spacing separates the icon and the text',
        (WidgetTester tester) async {
          await pumpRefresher(
            tester,
            header: const BaseHeader(spacing: 40),
          );

          expect(
            tester.getRect(idleText()).left - tester.getRect(idleIcon()).right,
            moreOrLessEquals(40, epsilon: 0.01),
          );
        },
      );
    });

    group('outerBuilder', () {
      testWidgets(
        'BaseHeader and BaseFooter wrap their content with outerBuilder',
        (WidgetTester tester) async {
          const Key headerOuter = ValueKey<String>('header outer');
          const Key footerOuter = ValueKey<String>('footer outer');
          await pumpRefresher(
            tester,
            header: BaseHeader(
              outerBuilder: (Widget child) => SizedBox(
                key: headerOuter,
                height: 90,
                child: Center(child: child),
              ),
            ),
            footer: BaseFooter(
              outerBuilder: (Widget child) => SizedBox(
                key: footerOuter,
                height: 70,
                child: Center(child: child),
              ),
            ),
            enablePullUp: true,
          );

          expect(
            find.descendant(
              of: find.byKey(headerOuter, skipOffstage: false),
              matching: idleText(),
              skipOffstage: false,
            ),
            findsOneWidget,
          );
          expect(inHeader(find.byKey(headerOuter, skipOffstage: false)),
              findsOneWidget);
          expect(
            find.descendant(
              of: find.byKey(footerOuter, skipOffstage: false),
              matching: find.text('Pull up to load more', skipOffstage: false),
              skipOffstage: false,
            ),
            findsOneWidget,
          );
          expect(inFooter(find.byKey(footerOuter, skipOffstage: false)),
              findsOneWidget);
          // The builder replaces the default box of the indicator's height.
          expect(headerRect(tester).height, 90);
          expect(footerRect(tester).height, 70);
        },
      );

      testWidgets(
        'without outerBuilder the content is centred in a box of the '
        'indicator height',
        (WidgetTester tester) async {
          await pumpRefresher(
            tester,
            header: const BaseHeader(height: 75),
            footer: const BaseFooter(height: 65),
            enablePullUp: true,
          );

          expect(headerRect(tester).height, 75);
          expect(footerRect(tester).height, 65);
          expect(tester.getCenter(idleText()).dy,
              moreOrLessEquals(headerRect(tester).center.dy, epsilon: 0.5));
        },
      );
    });

    group('refreshing icon', () {
      testWidgets(
        'the refreshing icon is a CupertinoActivityIndicator on iOS and a '
        'CircularProgressIndicator elsewhere (BaseHeader)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());
          expect(
              inHeader(find.byType(CupertinoActivityIndicator)), findsNothing);
          expect(
              inHeader(find.byType(CircularProgressIndicator)), findsNothing);

          await pullToRefreshing(tester, harness);
          await tester.pump(kStatusFadeSettle);

          final bool isIOS = defaultTargetPlatform == TargetPlatform.iOS;
          expect(inHeader(find.byType(CupertinoActivityIndicator)),
              isIOS ? findsOneWidget : findsNothing);
          expect(inHeader(find.byType(CircularProgressIndicator)),
              isIOS ? findsNothing : findsOneWidget);
          expect(headerText(tester), 'Refreshing…');
          await completeRefresh(harness);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'the refreshing icon is a CupertinoActivityIndicator on iOS and a '
        'CircularProgressIndicator elsewhere (BaseFooter)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: const BaseFooter(),
            enablePullUp: true,
          );

          await flingToEnd(tester);
          expect(harness.footerStatus, LoadStatus.loading);

          final bool isIOS = defaultTargetPlatform == TargetPlatform.iOS;
          expect(inFooter(find.byType(CupertinoActivityIndicator)),
              isIOS ? findsOneWidget : findsNothing);
          expect(inFooter(find.byType(CircularProgressIndicator)),
              isIOS ? findsNothing : findsOneWidget);
          expect(footerText(tester), 'Loading…');
          await completeLoad(harness);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'refreshingIcon and loadingIcon replace the platform spinner',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(refreshingIcon: Text('header spinner')),
            footer: const BaseFooter(loadingIcon: Text('footer spinner')),
            enablePullUp: true,
          );

          await pullToRefreshing(tester, harness);
          await tester.pump(kStatusFadeSettle);
          expect(headerText(tester), 'header spinner Refreshing…');
          expect(
              inHeader(find.byType(CircularProgressIndicator)), findsNothing);
          await completeRefresh(harness);

          await flingToEnd(tester);
          expect(footerText(tester), 'footer spinner Loading…');
          await endLoad(harness, LoadStatus.idle);
        },
      );
    });

    group('texts', () {
      testWidgets(
        'BaseHeader shows the default English text for every status',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());
          final Map<RefreshStatus, String?> seen = <RefreshStatus, String?>{};
          void sample() {
            final RefreshStatus? status = harness.headerStatus;
            if (status != null) {
              seen[status] = headerText(tester);
            }
          }

          sample();
          final TestGesture gesture = await slowPull(tester, kPullToRefresh);
          await tester.pump(kStatusFadeSettle);
          sample();
          await release(tester, gesture);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.refreshing,
            harness: harness,
          );
          await tester.pump(kStatusFadeSettle);
          sample();
          harness.controller.refreshCompleted();
          await tester.pump();
          await tester.pump(kStatusFadeSettle);
          sample();
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
          await tester.pump();
          await pullToRefreshing(tester, harness);
          harness.controller.refreshFailed();
          await tester.pump();
          await tester.pump(kStatusFadeSettle);
          sample();
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );

          expect(seen, <RefreshStatus, String>{
            RefreshStatus.idle: 'Pull down to refresh',
            RefreshStatus.canRefresh: 'Release to refresh',
            RefreshStatus.refreshing: 'Refreshing…',
            RefreshStatus.completed: 'Refresh completed',
            RefreshStatus.failed: 'Refresh failed',
          });
        },
      );
    });

    group('text scale', () {
      testWidgets(
        'every header and footer renders without overflow at text scale 2.0 '
        '(BaseHeader)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            textScale: 2.0,
          );

          expect(await refreshCycleErrors(tester, harness), isEmpty);
        },
      );

      testWidgets(
        'every header and footer renders without overflow at text scale 2.0 '
        '(BaseFooter)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: const BaseFooter(),
            enablePullUp: true,
            textScale: 2.0,
          );

          expect(await loadCycleErrors(tester, harness), isEmpty);
        },
      );
    });
  });

  group('BaseFooter', () {
    group('semantics', () {
      Future<void> expectFailedFooterSemantics(
        WidgetTester tester, {
        required BaseFooter footer,
        required Matcher matcher,
      }) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        try {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: footer,
            enablePullUp: true,
          );
          await flingToEnd(tester);
          expect(harness.footerStatus, LoadStatus.loading,
              reason: harness.describe());
          await completeLoad(harness, to: LoadStatus.failed);
          harness.position.jumpTo(harness.position.maxScrollExtent);
          await tester.pump();
          expect(visibleFooterExtent(tester), greaterThan(0),
              reason: 'the footer must be on screen, otherwise this test '
                  'checks nothing');

          expect(
            tester.getSemantics(inFooter(find.text('Load failed'))),
            matcher,
          );
        } finally {
          semantics.dispose();
        }
      }

      testWidgets(
        'a failed footer with onClick is announced as a "Load failed" button',
        (WidgetTester tester) async {
          await expectFailedFooterSemantics(
            tester,
            footer: BaseFooter(onClick: () {}),
            matcher: matchesSemantics(
              label: 'Load failed',
              isButton: true,
              hasTapAction: true,
              hasDidGainAccessibilityFocusAction: true,
              hasDidLoseAccessibilityFocusAction: true,
            ),
          );
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'a failed footer without onClick is announced as "Load failed" with '
        'no tap action',
        (WidgetTester tester) async {
          await expectFailedFooterSemantics(
            tester,
            footer: const BaseFooter(),
            matcher: matchesSemantics(
              label: 'Load failed',
              hasTapAction: false,
            ),
          );
        },
        variant: bothPlatforms,
      );
    });
  });
}
