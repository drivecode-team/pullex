import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../header_cases.dart';

final HeaderCase linkedHeaderCase =
    headerCases.singleWhere((HeaderCase c) => c.linked);

Future<RefreshHarness> pumpLinkedFooter(
  WidgetTester tester,
  GlobalKey<LinkedFooterState> linkKey, {
  double textScale = 1.0,
}) {
  return pumpRefresher(
    tester,
    header: const BaseHeader(),
    footer: FooterLinkProxy(linkKey: linkKey),
    enablePullUp: true,
    textScale: textScale,
    configuration: (Widget child) => Column(
      children: <Widget>[
        Expanded(child: child),
        LinkedFooter(key: linkKey),
      ],
    ),
  );
}

void main() {
  group('HeaderLinkProxy', () {
    testWidgets(
      'HeaderLinkProxy forwards mode, offset, readyToRefresh, endRefresh and '
      'resetValue to the linked state',
      (WidgetTester tester) async {
        final HeaderSetup setup = await linkedHeaderCase.pump(tester);
        final RefreshHarness harness = setup.harness;
        final LinkedHeaderState linked = setup.linkKey.currentState!;
        expect(find.text('linked none'), findsOneWidget);

        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        expect(linked.offsets, isNotEmpty);
        for (int i = 1; i < linked.offsets.length; i++) {
          expect(linked.offsets[i], greaterThanOrEqualTo(linked.offsets[i - 1]),
              reason: 'offsets were ${linked.offsets}');
        }
        expect(linked.offsets.last,
            moreOrLessEquals(-harness.position.pixels, epsilon: 0.01));
        expect(linked.modes, <RefreshStatus>[RefreshStatus.canRefresh]);
        expect(find.text('linked ${RefreshStatus.canRefresh}'), findsOneWidget);
        expect(linked.readyToRefreshCalls, 0);

        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        expect(linked.readyToRefreshCalls, 1);
        expect(linked.endRefreshCalls, 0);
        await completeRefresh(harness);
        await tester.pump();

        expect(linked.modes, <RefreshStatus>[
          RefreshStatus.canRefresh,
          RefreshStatus.refreshing,
          RefreshStatus.completed,
          RefreshStatus.idle,
        ]);
        expect(linked.readyToRefreshCalls, 1);
        expect(linked.endRefreshCalls, 1);
        // resetValue runs when the header arms in canRefresh and again in idle.
        expect(linked.resetValueCalls, 2);
        expect(find.text('linked ${RefreshStatus.idle}'), findsOneWidget);
        expect(harness.refreshCalls, 1);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'the proxy itself takes no space in the scroll view',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            (await linkedHeaderCase.pump(tester)).harness;
        final double listTop = tester.getTopLeft(harness.scrollable).dy;

        await pullToRefreshing(tester, harness);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(tester.getTopLeft(find.text('item 0')).dy, listTop);
        expect(visibleHeaderExtent(tester), 0);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'every header and footer renders without overflow at text scale 2.0 '
      '(HeaderLinkProxy)',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            (await linkedHeaderCase.pump(tester, textScale: 2.0)).harness;

        expect(await refreshCycleErrors(tester, harness), isEmpty);
      },
    );
  });

  group('FooterLinkProxy', () {
    testWidgets(
      'FooterLinkProxy forwards mode and offset to the linked state',
      (WidgetTester tester) async {
        final GlobalKey<LinkedFooterState> linkKey =
            GlobalKey<LinkedFooterState>();
        final RefreshHarness harness = await pumpLinkedFooter(tester, linkKey);
        final LinkedFooterState linked = linkKey.currentState!;
        expect(find.text('linked none'), findsOneWidget);

        await flingToEnd(tester);
        expect(harness.footerStatus, LoadStatus.loading);
        expect(harness.loadCalls, 1);
        expect(linked.offsets, isNotEmpty);
        if (defaultTargetPlatform == TargetPlatform.iOS) {
          expect(linked.offsets.reduce((double a, double b) => a > b ? a : b),
              greaterThan(0));
        }
        expect(linked.modes.last, LoadStatus.loading);
        expect(find.text('linked ${LoadStatus.loading}'), findsOneWidget);

        await endLoad(harness, LoadStatus.idle);

        expect(linked.modes, harness.footerLog);
        expect(linked.modes.last, LoadStatus.idle);
        expect(find.text('linked ${LoadStatus.idle}'), findsOneWidget);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'every header and footer renders without overflow at text scale 2.0 '
      '(FooterLinkProxy)',
      (WidgetTester tester) async {
        final GlobalKey<LinkedFooterState> linkKey =
            GlobalKey<LinkedFooterState>();
        final RefreshHarness harness =
            await pumpLinkedFooter(tester, linkKey, textScale: 2.0);

        expect(await loadCycleErrors(tester, harness), isEmpty);
      },
    );
  });
}
