import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex_example/main.dart';
import 'package:pullex_example/ui/base_header/base_header_example.dart';
import 'package:pullex_example/ui/custom_header/custom_header_example.dart';
import 'package:pullex_example/ui/load_more_base_header/load_more_base_header_example.dart';
import 'package:pullex_example/ui/material_header/material_header_example.dart';
import 'package:pullex_example/ui/stretch_header/stretch_header_example.dart';
import 'package:pullex_example/ui/two_level_refresh/two_level_refresh_example.dart';
import 'package:pullex_example/ui/water_drop_header/water_drop_header_example.dart';

/// The title and the screen of every demo, by slug.
///
/// Published READMEs link to the slugs, so they are written out here: a
/// renamed slug has to fail a test.
const Map<String, (String, Type)> demos = {
  'base-header': ('Base Header', BaseHeaderExample),
  'load-more': ('Load More', LoadMoreBaseHeaderExample),
  'material-header': ('Material', MaterialHeaderExample),
  'water-drop': ('Water Drop', WaterDropHeaderExample),
  'stretch-header': ('Stretch', StretchHeaderExample),
  'two-level': ('Two Level', TwoLevelRefreshExample),
  'custom-header': ('Custom', CustomHeaderExample),
};

/// A phone-sized window, which gets the compact layout.
const Size compactWindow = Size(390, 844);

/// A desktop-sized window with room for the full 844-pixel frame.
const Size wideWindow = Size(1280, 900);

const Duration _frame = Duration(milliseconds: 50);

/// Opens the app at [location] (`/<slug>?<settings>`) in a window of [size].
Future<void> pumpDemo(
  WidgetTester tester,
  String location, {
  Size size = compactWindow,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.defaultRouteNameTestValue = location;
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  await tester.pumpWidget(const MyApp());
  await settle(tester);
}

/// Pumps one second, which outlasts the route, sheet and theme transitions.
///
/// `pumpAndSettle` would hang on a spinning indicator.
Future<void> settle(WidgetTester tester) async {
  for (var elapsed = Duration.zero;
      elapsed < const Duration(seconds: 1);
      elapsed += _frame) {
    await tester.pump(_frame);
  }
}

/// Pumps until [condition] holds and returns the time it took.
Future<Duration> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  required String reason,
  Duration timeout = const Duration(seconds: 5),
}) async {
  var elapsed = Duration.zero;
  while (!condition() && elapsed < timeout) {
    await tester.pump(_frame);
    elapsed += _frame;
  }
  expect(condition(), isTrue, reason: reason);
  return elapsed;
}

/// The screen of the demo with [slug].
Finder screenOf(String slug) => find.byType(demos[slug]!.$2);

/// The row of the demo with [title] in the list of demos.
///
/// The app bar of an open demo shows the same title.
Finder demoRow(String title) =>
    find.descendant(of: find.byType(ListTile), matching: find.text(title));

/// The option of a setting, keyed like its URL parameter: `theme=dark`.
Finder option(String parameter) => find.byKey(ValueKey<String>(parameter));

RefreshController controllerOf(WidgetTester tester) =>
    tester.widget<PullexRefresh>(find.byType(PullexRefresh)).controller;

/// Scrolls [finder] into view, taps it and waits for the transition.
Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
}

/// Presses Tab until [isReached] and fails if no control does.
Future<void> tabUntil(WidgetTester tester, bool Function() isReached) async {
  for (var presses = 0; presses < 40 && !isReached(); presses++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
  }
  expect(isReached(), isTrue, reason: 'Tab reaches the control');
}

/// Whether the control around [finder] has the keyboard focus.
bool hasFocus(WidgetTester tester, Finder finder) =>
    Focus.of(tester.element(finder)).hasPrimaryFocus;

/// The icon of the button with [tooltip].
Finder iconOf(String tooltip) => find.descendant(
      of: find.byTooltip(tooltip),
      matching: find.byType(Icon),
    );

/// Opens the controls sheet of the compact layout.
Future<void> openControls(WidgetTester tester) =>
    tapAndSettle(tester, option('controls'));

/// Drags the list down with a mouse, one pixel per frame, until the header
/// reaches [status]. Releases it and returns the distance dragged.
Future<double> mousePullUntil(WidgetTester tester, RefreshStatus status) async {
  final controller = controllerOf(tester);
  final list = tester.getRect(find.byType(PullexRefresh));
  final gesture = await tester.startGesture(
    list.topCenter + const Offset(0, 8),
    kind: PointerDeviceKind.mouse,
  );
  addTearDown(gesture.removePointer);
  var distance = 0.0;
  while (controller.headerStatus != status && distance < 500) {
    await gesture.moveBy(const Offset(0, 1));
    distance += 1;
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(
    controller.headerStatus,
    status,
    reason: 'a mouse drag of $distance px reaches $status',
  );
  await gesture.up();
  await tester.pump();
  return distance;
}

/// Waits until the running refresh ends and the header has collapsed.
Future<void> expectRefreshCompletes(WidgetTester tester) async {
  final controller = controllerOf(tester);
  await pumpUntil(
    tester,
    () => controller.headerStatus == RefreshStatus.refreshing,
    reason: 'the refresh starts',
  );
  await pumpUntil(
    tester,
    () => controller.headerStatus == RefreshStatus.idle,
    reason: 'the demo completes the refresh and the header resets',
  );
  await settle(tester);
  expect(tester.takeException(), isNull);
}

/// A URL the app reported to the browser.
typedef HistoryReport = ({Uri uri, bool replace, Object? state});

/// Records the URLs the app reports to the browser from now on.
List<HistoryReport> recordHistory(WidgetTester tester) {
  final reports = <HistoryReport>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.navigation, (call) async {
    if (call.method == 'routeInformationUpdated') {
      final arguments = call.arguments as Map<Object?, Object?>;
      reports.add((
        uri: Uri.parse(arguments['uri']! as String),
        replace: arguments['replace']! as bool,
        state: arguments['state'],
      ));
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.navigation, null),
  );
  return reports;
}

/// Records the texts the app copies to the clipboard from now on.
List<String> recordClipboard(WidgetTester tester) {
  final copied = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      final arguments = call.arguments as Map<Object?, Object?>;
      copied.add(arguments['text']! as String);
    }
    return null;
  });
  addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  return copied;
}

/// Sends [location] to a running app, as the browser does for Back, Forward
/// and an edited address.
///
/// [state] is what the app stored with the history entry. An edited address
/// has none.
Future<void> browseTo(
  WidgetTester tester,
  String location, {
  Object? state,
}) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      MethodCall('pushRouteInformation', <String, Object?>{
        'location': location,
        'state': state,
      }),
    ),
    (_) {},
  );
  await settle(tester);
}
