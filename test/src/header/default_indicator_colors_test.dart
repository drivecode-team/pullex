import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/contrast.dart';
import '../../helpers/helpers.dart';
import '../../helpers/indicator_visuals.dart';

// The default status text and icons of the built-in indicators were grey
// #9E9E9E on every theme: 2.55:1 on the Material 3 light surface, below the
// 4.5:1 that WCAG asks of text. They now follow the theme brightness, light
// #616161 and dark #9E9E9E, and an explicit user color is never changed.

const Color lightForeground = Color(0xFF616161);
const Color darkForeground = Color(0xFF9E9E9E);
const Color twoLevelForeground = Color(0xFF212121);
const Color waterDropDefault = Color(0xFF858585);

/// One app shell and theme the indicators must read well on.
class ThemeCase {
  const ThemeCase(
    this.name, {
    required this.host,
    required this.brightness,
    required this.platformBrightness,
  });

  final String name;
  final RefresherHost host;
  final Brightness brightness;
  final Brightness platformBrightness;

  Color get expectedForeground =>
      brightness == Brightness.dark ? darkForeground : lightForeground;

  Future<RefreshHarness> pump(
    WidgetTester tester, {
    Widget? header,
    Widget? footer,
    bool enablePullUp = false,
    int itemCount = 30,
  }) {
    tester.platformDispatcher.platformBrightnessTestValue = platformBrightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    return pumpRefresher(
      tester,
      header: header,
      footer: footer,
      enablePullUp: enablePullUp,
      itemCount: itemCount,
      host: host,
      theme: brightness,
    );
  }

  @override
  String toString() => name;
}

const List<ThemeCase> themes = <ThemeCase>[
  ThemeCase(
    'a light MaterialApp',
    host: RefresherHost.material,
    brightness: Brightness.light,
    platformBrightness: Brightness.light,
  ),
  ThemeCase(
    'a light MaterialApp on a dark platform',
    host: RefresherHost.material,
    brightness: Brightness.light,
    platformBrightness: Brightness.dark,
  ),
  ThemeCase(
    'a dark MaterialApp',
    host: RefresherHost.material,
    brightness: Brightness.dark,
    platformBrightness: Brightness.dark,
  ),
  ThemeCase(
    'a dark MaterialApp on a light platform',
    host: RefresherHost.material,
    brightness: Brightness.dark,
    platformBrightness: Brightness.light,
  ),
  ThemeCase(
    'a light CupertinoApp',
    host: RefresherHost.cupertino,
    brightness: Brightness.light,
    platformBrightness: Brightness.light,
  ),
  ThemeCase(
    'a dark CupertinoApp',
    host: RefresherHost.cupertino,
    brightness: Brightness.dark,
    platformBrightness: Brightness.dark,
  ),
  ThemeCase(
    'a WidgetsApp on a light platform',
    host: RefresherHost.widgets,
    brightness: Brightness.light,
    platformBrightness: Brightness.light,
  ),
  ThemeCase(
    'a WidgetsApp on a dark platform',
    host: RefresherHost.widgets,
    brightness: Brightness.dark,
    platformBrightness: Brightness.dark,
  ),
];

const List<RefreshStatus> headerStatuses = <RefreshStatus>[
  RefreshStatus.idle,
  RefreshStatus.canRefresh,
  RefreshStatus.canTwoLevel,
  RefreshStatus.refreshing,
  RefreshStatus.completed,
  RefreshStatus.failed,
];

const List<LoadStatus> footerStatuses = <LoadStatus>[
  LoadStatus.idle,
  LoadStatus.canLoading,
  LoadStatus.loading,
  LoadStatus.noMore,
  LoadStatus.failed,
];

void expectPainted(WidgetTester tester, Finder finder, Color expected) {
  expect(hexColor(paintedColorOf(tester, finder)), hexColor(expected));
}

String statusName(Object status) => status.toString().split('.').last;

/// The contrast shortfalls of the status text and every icon inside
/// [indicator] against [background], one line each.
List<String> contrastFailures(
  WidgetTester tester,
  Finder indicator,
  Color background,
  String status,
) {
  final List<String> failures = <String>[];
  final Finder text = textsIn(indicator);
  expect(text, findsOneWidget,
      reason: 'the $status status shows one text once its fade has ended');
  final Color textColor = paintedColorOf(tester, text);
  final double textRatio = contrastRatio(textColor, background);
  if (textRatio < kMinTextContrast) {
    failures.add('$status text ${hexColor(textColor)} on '
        '${hexColor(background)} is ${textRatio.toStringAsFixed(2)}:1');
  }
  final Finder icons = iconsIn(indicator);
  for (int index = 0; index < icons.evaluate().length; index++) {
    final Color iconColor = paintedColorOf(tester, icons.at(index));
    final double iconRatio = contrastRatio(iconColor, background);
    if (iconRatio < kMinIconContrast) {
      failures.add('$status icon ${hexColor(iconColor)} on '
          '${hexColor(background)} is ${iconRatio.toStringAsFixed(2)}:1');
    }
  }
  return failures;
}

void main() {
  group('contrastRatio', () {
    test('matches the WCAG ratios of the design note', () {
      expect(contrastRatio(darkForeground, const Color(0xFFFEF7FF)),
          closeTo(2.55, 0.01));
      expect(contrastRatio(lightForeground, const Color(0xFFFFFFFF)),
          closeTo(6.19, 0.01));
      expect(contrastRatio(darkForeground, const Color(0xFF303030)),
          closeTo(4.93, 0.01));
      expect(contrastRatio(const Color(0xFF555555), const Color(0xFF448AFF)),
          closeTo(2.25, 0.01));
      expect(contrastRatio(const Color(0xFF000000), const Color(0xFFFFFFFF)),
          closeTo(21, 0.01));
    });

    test('blends a translucent foreground over the background first', () {
      expect(
        contrastRatio(const Color(0x00000000), const Color(0xFFFFFFFF)),
        closeTo(1, 0.001),
      );
    });
  });

  group('BaseHeader default colors', () {
    for (final ThemeCase theme in themes) {
      testWidgets(
        'the text reaches 4.5:1 and the icons 3:1 in every status on $theme',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await theme.pump(tester, header: const BaseHeader());
          final Color background = refresherBackground(tester);
          final List<String> failures = <String>[];

          for (final RefreshStatus status in headerStatuses) {
            await showHeaderStatus(harness, status);
            failures.addAll(contrastFailures(
              tester,
              findHeader().first,
              background,
              statusName(status),
            ));
            await returnHeaderToIdle(harness);
          }

          expect(failures, isEmpty);
        },
      );

      testWidgets(
        'the text and icons are ${hexColor(theme.expectedForeground)} on '
        '$theme',
        (WidgetTester tester) async {
          await theme.pump(tester, header: const BaseHeader());

          expectPainted(
              tester, textsIn(findHeader().first), theme.expectedForeground);
          expectPainted(
              tester, iconsIn(findHeader().first), theme.expectedForeground);
        },
      );
    }

    testWidgets('the colors follow a theme change at runtime',
        (WidgetTester tester) async {
      final RefreshHarness harness =
          await themes.first.pump(tester, header: const BaseHeader());
      await harness.rebuild(theme: Brightness.dark);
      await tester.pump(kThemeAnimationDuration);
      await tester.pump();

      expectPainted(tester, textsIn(findHeader().first), darkForeground);

      await harness.rebuild(theme: Brightness.light);
      await tester.pump(kThemeAnimationDuration);
      await tester.pump();

      expectPainted(tester, textsIn(findHeader().first), lightForeground);
    });
  });

  group('BaseFooter default colors', () {
    for (final ThemeCase theme in themes) {
      testWidgets(
        'the text reaches 4.5:1 and the icons 3:1 in every status on $theme',
        (WidgetTester tester) async {
          final RefreshHarness harness = await theme.pump(
            tester,
            footer: const BaseFooter(),
            enablePullUp: true,
            itemCount: 3,
          );
          final Color background = refresherBackground(tester);
          final List<String> failures = <String>[];

          for (final LoadStatus status in footerStatuses) {
            await showFooterStatus(harness, status);
            failures.addAll(contrastFailures(
              tester,
              findFooter().first,
              background,
              statusName(status),
            ));
          }
          await returnFooterToIdle(harness);

          expect(failures, isEmpty);
        },
      );
    }

    testWidgets('the text and icons are #616161 on a light theme',
        (WidgetTester tester) async {
      await themes.first.pump(
        tester,
        footer: const BaseFooter(),
        enablePullUp: true,
        itemCount: 3,
      );

      expectPainted(tester, textsIn(findFooter().first), lightForeground);
      expectPainted(tester, iconsIn(findFooter().first), lightForeground);
    });
  });

  group('explicit colors are never changed', () {
    testWidgets('an explicit grey textStyle stays #9E9E9E on a light theme',
        (WidgetTester tester) async {
      await themes.first.pump(
        tester,
        header: const BaseHeader(textStyle: TextStyle(color: Colors.grey)),
        footer: const BaseFooter(textStyle: TextStyle(color: Colors.grey)),
        enablePullUp: true,
        itemCount: 3,
      );

      expectPainted(tester, textsIn(findHeader().first), darkForeground);
      expectPainted(tester, textsIn(findFooter().first), darkForeground);
    });

    testWidgets(
        'an explicit color equal to the light default stays on a dark theme',
        (WidgetTester tester) async {
      await themes[2].pump(
        tester,
        header: const BaseHeader(
          textStyle: TextStyle(color: lightForeground),
          idleIcon: Icon(Icons.arrow_downward, color: lightForeground),
        ),
      );

      expectPainted(tester, textsIn(findHeader().first), lightForeground);
      expectPainted(tester, iconsIn(findHeader().first), lightForeground);
    });

    testWidgets('explicit grey icons stay #9E9E9E on a light theme',
        (WidgetTester tester) async {
      final RefreshHarness harness = await themes.first.pump(
        tester,
        header: const BaseHeader(
          idleIcon: Icon(Icons.arrow_downward, color: Colors.grey),
          failedIcon: Icon(Icons.error, color: Colors.grey),
        ),
        footer: const BaseFooter(
          idleIcon: Icon(Icons.arrow_upward, color: Colors.grey),
        ),
        enablePullUp: true,
        itemCount: 3,
      );

      expectPainted(tester, iconsIn(findHeader().first), darkForeground);
      expectPainted(tester, iconsIn(findFooter().first), darkForeground);

      await showHeaderStatus(harness, RefreshStatus.failed);
      expectPainted(tester, iconsIn(findHeader().first), darkForeground);
      await returnHeaderToIdle(harness);
    });

    testWidgets('an icon without a color keeps the ambient IconTheme color',
        (WidgetTester tester) async {
      await themes.first.pump(
        tester,
        header: const BaseHeader(idleIcon: Icon(Icons.arrow_downward)),
      );
      final Finder icon = iconsIn(findHeader().first);

      expect(paintedColorOf(tester, icon),
          IconTheme.of(tester.element(icon)).color);
    });

    testWidgets('a textStyle without a color keeps the DefaultTextStyle color',
        (WidgetTester tester) async {
      await themes.first.pump(
        tester,
        header: const BaseHeader(textStyle: TextStyle(fontSize: 18)),
      );
      final Finder text = textsIn(findHeader().first);

      expect(paintedColorOf(tester, text),
          DefaultTextStyle.of(tester.element(text)).style.color);
    });

    testWidgets('a null idleIcon still shows no icon',
        (WidgetTester tester) async {
      await themes.first.pump(
        tester,
        header: const BaseHeader(idleIcon: null),
        footer: const BaseFooter(idleIcon: null),
        enablePullUp: true,
        itemCount: 3,
      );

      expect(iconsIn(findHeader().first), findsNothing);
      expect(iconsIn(findFooter().first), findsNothing);
    });

    testWidgets('a style derived from the default textStyle follows the theme',
        (WidgetTester tester) async {
      await themes.first.pump(
        tester,
        header: BaseHeader(
          textStyle: const BaseHeader().textStyle.copyWith(fontSize: 18),
        ),
        footer: BaseFooter(
          textStyle: const BaseFooter().textStyle.copyWith(fontSize: 18),
        ),
        enablePullUp: true,
        itemCount: 3,
      );

      expectPainted(tester, textsIn(findHeader().first), lightForeground);
      expectPainted(tester, textsIn(findFooter().first), lightForeground);
    });
  });

  group('WaterDropHeader default colors', () {
    for (final ThemeCase theme in <ThemeCase>[themes.first, themes[2]]) {
      testWidgets(
        'the completed and failed text reaches 4.5:1 and the icon 3:1 on '
        '$theme',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await theme.pump(tester, header: const WaterDropHeader());
          final Color background = refresherBackground(tester);
          final List<String> failures = <String>[];

          for (final RefreshStatus status in <RefreshStatus>[
            RefreshStatus.completed,
            RefreshStatus.failed,
          ]) {
            await showHeaderStatus(harness, status);
            failures.addAll(contrastFailures(
              tester,
              findHeader().first,
              background,
              statusName(status),
            ));
            await returnHeaderToIdle(harness);
          }

          expect(failures, isEmpty);
        },
      );

      testWidgets('the drop is painted #858585 on $theme',
          (WidgetTester tester) async {
        final RefreshHarness harness =
            await theme.pump(tester, header: const WaterDropHeader());
        final TestGesture gesture =
            await pullAndHold(tester, kPullBelowTrigger);

        expect(await paintedRectOfColor(tester, waterDropDefault), isNotNull,
            reason: 'no pixel of the drop is ${hexColor(waterDropDefault)}');
        final Color background = refresherBackground(tester);
        expect(contrastRatio(waterDropDefault, background),
            greaterThanOrEqualTo(kMinIconContrast),
            reason: 'the drop ${hexColor(waterDropDefault)} on '
                '${hexColor(background)} is below 3:1');

        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
      });
    }

    test('the default waterDropColor is #858585', () {
      expect(hexColor(const WaterDropHeader().waterDropColor),
          hexColor(waterDropDefault));
    });

    test('the default white idle icon reaches 3:1 on the default drop', () {
      const WaterDropHeader header = WaterDropHeader();
      final Icon icon = header.idleIcon as Icon;

      expect(contrastRatio(icon.color!, header.waterDropColor),
          greaterThanOrEqualTo(kMinIconContrast));
    });

    testWidgets('an explicit waterDropColor is painted unchanged',
        (WidgetTester tester) async {
      const Color blue = Color(0xFF2196F3);
      final RefreshHarness harness = await themes.first
          .pump(tester, header: const WaterDropHeader(waterDropColor: blue));
      final TestGesture gesture = await pullAndHold(tester, kPullBelowTrigger);

      expect(await paintedRectOfColor(tester, blue), isNotNull);
      expect(await paintedRectOfColor(tester, waterDropDefault), isNull);

      await release(tester, gesture);
      await pumpUntil(
        tester,
        () => harness.headerStatus == RefreshStatus.idle,
        harness: harness,
      );
    });
  });

  group('TwoLevelHeader default colors', () {
    const List<RefreshStatus> twoLevelStatuses = <RefreshStatus>[
      RefreshStatus.idle,
      RefreshStatus.canRefresh,
      RefreshStatus.refreshing,
      RefreshStatus.completed,
      RefreshStatus.failed,
    ];

    final Map<String, TwoLevelHeader> decorations = <String, TwoLevelHeader>{
      'the default redAccent decoration': const TwoLevelHeader(),
      'the blueAccent decoration of the example screen': const TwoLevelHeader(
        decoration: BoxDecoration(color: Colors.blueAccent),
      ),
    };
    final Map<String, Color> decorationColors = <String, Color>{
      'the default redAccent decoration': Colors.redAccent,
      'the blueAccent decoration of the example screen': Colors.blueAccent,
    };

    for (final ThemeCase theme in <ThemeCase>[themes.first, themes[2]]) {
      for (final String decoration in decorations.keys) {
        testWidgets(
          'the text reaches 4.5:1 and the icons 3:1 on $decoration on $theme',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                await theme.pump(tester, header: decorations[decoration]);
            final Color background = decorationColors[decoration]!;
            final List<String> failures = <String>[];

            for (final RefreshStatus status in twoLevelStatuses) {
              await showHeaderStatus(harness, status);
              failures.addAll(contrastFailures(
                tester,
                findHeader().first,
                background,
                statusName(status),
              ));
              await returnHeaderToIdle(harness);
            }

            expect(failures, isEmpty);
          },
        );
      }
    }

    testWidgets('the text and icons are #212121 on a dark theme too',
        (WidgetTester tester) async {
      await themes[2].pump(tester, header: const TwoLevelHeader());

      expectPainted(tester, textsIn(findHeader().first), twoLevelForeground);
      expectPainted(tester, iconsIn(findHeader().first), twoLevelForeground);
    });

    testWidgets('an explicit textStyle and icon stay unchanged',
        (WidgetTester tester) async {
      await themes.first.pump(
        tester,
        header: const TwoLevelHeader(
          textStyle: TextStyle(color: Colors.white),
          idleIcon: Icon(Icons.arrow_downward, color: Colors.white),
        ),
      );

      expect(paintedColorOf(tester, textsIn(findHeader().first)), Colors.white);
      expect(paintedColorOf(tester, iconsIn(findHeader().first)), Colors.white);
    });
  });
}
