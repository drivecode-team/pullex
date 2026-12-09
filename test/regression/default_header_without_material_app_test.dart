import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show RefreshProgressIndicator;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// The default Android header is MaterialHeader. Apps built on CupertinoApp or
// WidgetsApp have no MaterialLocalizations, and the header must still work
// there.

const TargetPlatformVariant androidOnly =
    TargetPlatformVariant(<TargetPlatform>{TargetPlatform.android});

String hostName(RefresherHost host) => host.toString().split('.').last;

Future<void> pullToRefreshing(
  WidgetTester tester,
  RefreshHarness harness,
) async {
  await pull(tester, kPullToRefresh);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    reason: 'the pull did not start a refresh',
    harness: harness,
  );
}

void main() {
  group('default header without MaterialApp', () {
    for (final RefresherHost host in <RefresherHost>[
      RefresherHost.cupertino,
      RefresherHost.widgets,
    ]) {
      testWidgets(
        'the default header builds and completes a refresh under '
        '${hostName(host)} on Android',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, host: host);
          expect(tester.takeException(), isNull);
          expect(
              find.byType(MaterialHeader, skipOffstage: false), findsOneWidget);

          await pullToRefreshing(tester, harness);
          await completeRefresh(harness);

          expect(tester.takeException(), isNull);
          expect(harness.refreshCalls, 1, reason: harness.describe());
          harness.expectHeaderLog(<RefreshStatus>[
            RefreshStatus.canRefresh,
            RefreshStatus.refreshing,
            RefreshStatus.completed,
            RefreshStatus.idle,
          ]);
        },
        variant: androidOnly,
      );
    }
  });

  group('MaterialHeader semantics label', () {
    for (final RefresherHost host in RefresherHost.values) {
      testWidgets(
        'is not empty while refreshing under ${hostName(host)}',
        (WidgetTester tester) async {
          final SemanticsHandle semantics = tester.ensureSemantics();
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const MaterialHeader(),
            host: host,
          );
          expect(tester.takeException(), isNull);

          await pullToRefreshing(tester, harness);

          final Finder indicator = find.byType(RefreshProgressIndicator);
          expect(indicator, findsOneWidget);
          expect(tester.getSemantics(indicator).label, isNotEmpty);

          await completeRefresh(harness);
          semantics.dispose();
        },
        variant: androidOnly,
      );
    }
  });
}
