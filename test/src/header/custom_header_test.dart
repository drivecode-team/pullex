import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../header_cases.dart';

void main() {
  group('CustomHeader', () {
    testWidgets(
      'the builder receives the current status',
      (WidgetTester tester) async {
        final List<RefreshStatus?> built = <RefreshStatus?>[];
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: CustomHeader(
            builder: (BuildContext context, RefreshStatus? mode) {
              built.add(mode);
              return SizedBox(height: 60, child: Text('header $mode'));
            },
          ),
        );
        expect(headerText(tester), 'header ${RefreshStatus.idle}');

        await pullToRefreshing(tester, harness);
        expect(headerText(tester), 'header ${RefreshStatus.refreshing}');
        await completeRefresh(harness);
        await tester.pump();

        expect(headerText(tester), 'header ${RefreshStatus.idle}');
        expect(
          built.toSet(),
          containsAll(<RefreshStatus>[
            RefreshStatus.idle,
            RefreshStatus.canRefresh,
            RefreshStatus.refreshing,
            RefreshStatus.completed,
          ]),
        );
      },
    );

    group('text scale', () {
      testWidgets(
        'every header and footer renders without overflow at text scale 2.0 '
        '(CustomHeader)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: CustomHeader(
              builder: (BuildContext context, RefreshStatus? mode) =>
                  SizedBox(height: 60, child: Center(child: Text('$mode'))),
            ),
            textScale: 2.0,
          );

          expect(await refreshCycleErrors(tester, harness), isEmpty);
        },
      );
    });
  });

  group('CustomFooter', () {
    group('text scale', () {
      testWidgets(
        'every header and footer renders without overflow at text scale 2.0 '
        '(CustomFooter)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: CustomFooter(
              builder: (BuildContext context, LoadStatus? mode) =>
                  SizedBox(height: 60, child: Center(child: Text('$mode'))),
            ),
            enablePullUp: true,
            textScale: 2.0,
          );

          expect(await loadCycleErrors(tester, harness), isEmpty);
        },
      );
    });
  });
}
