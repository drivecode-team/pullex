import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';

// The example app is a separate package, so its screens are rebuilt here with
// the same app shell, theme, headers, footers and rows. These results are the
// baseline the screen reader refresh support must keep: every screen meets
// the tap target, labeled tap target and text contrast guidelines exactly as
// in 1.0.x.

/// One example screen: a refresher under an app bar, as the example app
/// builds it.
class _ExampleScreen {
  const _ExampleScreen(
    this.title, {
    required this.header,
    this.footer,
    this.enablePullUp = false,
    this.enableTwoLevel = false,
    this.withSegmentedButton = false,
    this.refreshingTextBelowContrast = false,
  });

  final String title;
  final Widget Function() header;
  final Widget? footer;
  final bool enablePullUp;
  final bool enableTwoLevel;
  final bool withSegmentedButton;

  // BaseHeader draws its status text grey, below 4.5:1 on a light
  // background, in every 1.0.x release. It is pinned so a change either way
  // is noticed.
  final bool refreshingTextBelowContrast;
}

enum _Choice { first, second }

final List<_ExampleScreen> _screens = <_ExampleScreen>[
  _ExampleScreen(
    'Base Indicator Example',
    header: () => const BaseHeader(),
    refreshingTextBelowContrast: true,
  ),
  _ExampleScreen(
    'Load More Base Header Example',
    header: () => const BaseHeader(),
    footer: const BaseFooter(),
    enablePullUp: true,
    refreshingTextBelowContrast: true,
  ),
  _ExampleScreen(
    'TwoLevel Refresh Example',
    header: () => TwoLevelHeader(
      displayAlignment: TwoLevelDisplayAlignment.fromTop,
      height: 100,
      canTwoLevelText: 'Pull even harder for a secret level',
      twoLevelWidget: const ColoredBox(color: Colors.deepOrangeAccent),
      decoration: const BoxDecoration(color: Colors.blueAccent),
    ),
    enablePullUp: true,
    enableTwoLevel: true,
    refreshingTextBelowContrast: true,
  ),
  _ExampleScreen(
    'Stretch Circle Header Example',
    header: () => StretchCircleHeader(
      stretchColor: Colors.blueAccent,
      circleColor: Colors.white,
      circleRadius: 16,
    ),
    withSegmentedButton: true,
  ),
  _ExampleScreen(
    'WaterDropHeader Example',
    header: () => const WaterDropHeader(
      waterDropColor: Colors.blueAccent,
      idleIcon: Icon(Icons.refresh, color: Colors.white, size: 20),
    ),
    enablePullUp: true,
  ),
  _ExampleScreen(
    'Material Header Example',
    header: () => const MaterialHeader(
      color: Colors.blue,
      backgroundColor: Colors.white,
    ),
    withSegmentedButton: true,
  ),
  _ExampleScreen(
    'Material Header Example (water drop)',
    header: () => const WaterDropMaterialHeader(
      color: Colors.blue,
      backgroundColor: Colors.white,
    ),
    withSegmentedButton: true,
  ),
  _ExampleScreen(
    'Custom Header Example',
    header: () => CustomHeader(
      height: 80,
      builder: (BuildContext context, RefreshStatus? mode) => Container(
        height: 80,
        color: Colors.blueAccent.withValues(alpha: 0.2),
        alignment: Alignment.center,
        child: Text(switch (mode) {
          RefreshStatus.refreshing => 'Refreshing',
          RefreshStatus.completed => 'Refresh completed!',
          _ => 'Pull down to refresh',
        }),
      ),
    ),
  ),
];

Widget _app(Widget home) {
  return MaterialApp(
    theme: ThemeData(primarySwatch: Colors.blue),
    localizationsDelegates: const <LocalizationsDelegate<Object?>>[
      PullexLocalizations.delegate,
    ],
    home: home,
  );
}

Widget _screen(_ExampleScreen screen, RefreshController controller) {
  return Scaffold(
    appBar: AppBar(title: Text(screen.title)),
    body: PullexRefresh(
      controller: controller,
      enablePullUp: screen.enablePullUp,
      enableTwoLevel: screen.enableTwoLevel,
      header: screen.header(),
      footer: screen.footer,
      onRefresh: () {},
      onLoading: () {},
      child: ListView(
        children: <Widget>[
          if (screen.withSegmentedButton)
            Padding(
              padding: const EdgeInsets.all(8),
              child: SegmentedButton<_Choice>(
                showSelectedIcon: false,
                segments: const <ButtonSegment<_Choice>>[
                  ButtonSegment<_Choice>(
                    value: _Choice.first,
                    label: Text('first'),
                  ),
                  ButtonSegment<_Choice>(
                    value: _Choice.second,
                    label: Text('second'),
                  ),
                ],
                selected: const <_Choice>{_Choice.first},
                onSelectionChanged: (Set<_Choice> selection) {},
              ),
            ),
          for (int index = 0; index < 20; index++)
            ListTile(title: Text('Item $index')),
        ],
      ),
    ),
  );
}

Future<void> _expectTapTargetGuidelines(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
}

void main() {
  group('Example screens accessibility guidelines', () {
    testWidgets(
      'the demo list meets all four guidelines',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _app(
            Scaffold(
              appBar: AppBar(title: const Text('Pullex Refresh Example')),
              body: ListView(
                children: <Widget>[
                  for (final _ExampleScreen screen in _screens)
                    ListTile(title: Text(screen.title), onTap: () {}),
                ],
              ),
            ),
          ),
        );

        await expectA11yGuidelines(tester);
      },
      variant: bothPlatforms,
    );

    for (final _ExampleScreen screen in _screens) {
      group(screen.title, () {
        testWidgets(
          'meets all four guidelines while idle',
          (WidgetTester tester) async {
            final RefreshController controller = RefreshController();
            addTearDown(controller.dispose);
            await tester.pumpWidget(_app(_screen(screen, controller)));
            await tester.pump(kFrame);

            await expectA11yGuidelines(tester);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          screen.refreshingTextBelowContrast
              ? 'meets the tap target guidelines while refreshing, and the '
                  'header text stays below the contrast guideline'
              : 'meets all four guidelines while refreshing',
          (WidgetTester tester) async {
            final RefreshController controller = RefreshController();
            addTearDown(controller.dispose);
            await tester.pumpWidget(_app(_screen(screen, controller)));
            controller.requestRefresh();
            await pumpFor(tester, kRequestRefreshSettle);
            expect(controller.headerStatus, RefreshStatus.refreshing);

            await _expectTapTargetGuidelines(tester);
            final Evaluation contrast =
                await textContrastGuideline.evaluate(tester);
            expect(
              contrast.passed,
              !screen.refreshingTextBelowContrast,
              reason: contrast.reason,
            );

            controller.refreshCompleted();
            await pumpUntil(
              tester,
              () => controller.headerStatus == RefreshStatus.idle,
              step: const Duration(milliseconds: 50),
            );
          },
          variant: bothPlatforms,
        );
      });
    }
  });
}
