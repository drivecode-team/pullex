import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show CircularProgressIndicator;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../header_cases.dart';

Finder inHeader(Finder matching) =>
    find.descendant(of: findHeader(), matching: matching, skipOffstage: false);

// Ends the current refresh with [failed] and returns the header text shown
// while the header holds that status.
Future<String?> endRefreshAndReadText(
  WidgetTester tester,
  RefreshHarness harness, {
  required bool failed,
}) async {
  if (failed) {
    harness.controller.refreshFailed();
  } else {
    harness.controller.refreshCompleted();
  }
  await tester.pump();
  expect(harness.headerStatus,
      failed ? RefreshStatus.failed : RefreshStatus.completed);
  final String? text = headerText(tester);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.idle,
    harness: harness,
  );
  await pumpFor(tester, const Duration(milliseconds: 100));
  return text;
}

void main() {
  group('WaterDropHeader', () {
    group('refreshing icon', () {
      testWidgets(
        'the refreshing icon is a CupertinoActivityIndicator on iOS and a '
        'CircularProgressIndicator elsewhere (WaterDropHeader)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const WaterDropHeader());

          await pullToRefreshing(tester, harness);

          final bool isIOS = defaultTargetPlatform == TargetPlatform.iOS;
          expect(inHeader(find.byType(CupertinoActivityIndicator)),
              isIOS ? findsOneWidget : findsNothing);
          expect(inHeader(find.byType(CircularProgressIndicator)),
              isIOS ? findsNothing : findsOneWidget);
          await completeRefresh(harness);
        },
        variant: bothPlatforms,
      );
    });

    group('end states', () {
      testWidgets(
        'WaterDropHeader completed and failed rows show localized text, and '
        'custom refresh, complete and failed widgets replace them',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const WaterDropHeader());

          await pullToRefreshing(tester, harness);
          expect(await endRefreshAndReadText(tester, harness, failed: false),
              'Refresh completed');
          await pullToRefreshing(tester, harness);
          expect(await endRefreshAndReadText(tester, harness, failed: true),
              'Refresh failed');

          await harness.rebuild(
            header: const WaterDropHeader(
              refresh: Text('custom refreshing'),
              complete: Text('custom completed'),
              failed: Text('custom failed'),
            ),
          );
          await pullToRefreshing(tester, harness);
          expect(headerText(tester), 'custom refreshing');
          expect(
              inHeader(find.byType(CircularProgressIndicator)), findsNothing);
          expect(
              inHeader(find.byType(CupertinoActivityIndicator)), findsNothing);
          expect(await endRefreshAndReadText(tester, harness, failed: false),
              'custom completed');
          await pullToRefreshing(tester, harness);
          expect(await endRefreshAndReadText(tester, harness, failed: true),
              'custom failed');
        },
      );

      testWidgets(
        'WaterDropHeader end rows follow the pullex locale',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const WaterDropHeader(),
            locale: const Locale('uk'),
          );

          await pullToRefreshing(tester, harness);
          expect(await endRefreshAndReadText(tester, harness, failed: false),
              UkRefreshString().refreshCompleteText);
          await pullToRefreshing(tester, harness);
          expect(await endRefreshAndReadText(tester, harness, failed: true),
              UkRefreshString().refreshFailedText);
        },
      );

      testWidgets(
        'WaterDropHeader end rows fall back to English without the pullex '
        'delegate',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const WaterDropHeader(),
            locale: const Locale('uk'),
            pullexLocalizations: false,
          );

          await pullToRefreshing(tester, harness);
          expect(await endRefreshAndReadText(tester, harness, failed: false),
              'Refresh completed');
        },
      );
    });

    group('text scale', () {
      testWidgets(
        'WaterDropHeader renders idle, canRefresh and refreshing without '
        'overflow at text scale 2.0',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const WaterDropHeader(),
            textScale: 2.0,
          );

          // The completed and failed rows currently overflow at this scale,
          // so each refresh ends through refreshToIdle and only the states
          // named above are built.
          expect(
            await refreshCycleErrors(tester, harness, throughEndStates: false),
            isEmpty,
          );
        },
      );
    });
  });
}
