import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// HeaderLinkProxy forwards to a State that implements RefreshProcessor and
// FooterLinkProxy to one that implements LoadingProcessor; neither type is
// exported by the barrel, so a linked indicator can only be written against
// the implementation file.
import 'package:pullex/src/internal/indicator_wrap.dart'
    show LoadingProcessor, RefreshProcessor;

import '../helpers/helpers.dart';

/// One header type that the shared header tests run against.
class HeaderCase {
  const HeaderCase._(
    this.name,
    this._build, {
    required this.refreshStyle,
    required this.height,
    this.completeDuration = kBaseHeaderCompleteDuration,
    this.linked = false,
  });

  /// The header class name, used in test descriptions.
  final String name;

  /// The refresh style the header passes to its indicator.
  final RefreshStyle? refreshStyle;

  /// The layout extent the header occupies while refreshing.
  final double height;

  /// How long the header stays completed or failed before it springs back.
  final Duration completeDuration;

  /// Whether the header is a [HeaderLinkProxy] that needs a linked header
  /// outside the scroll view.
  final bool linked;

  final Widget Function(GlobalKey<LinkedHeaderState> linkKey) _build;

  /// Wraps a refresher for this case: [configuration] outermost and, for
  /// [linked] cases, the linked header above the scroll view.
  ///
  /// The proxy has no height, so on clamping physics the default
  /// `maxOverScrollExtent` (60) can never reach the trigger distance (80);
  /// linked cases raise it on Android, as an app using the proxy must.
  ConfigurationWrapper? wrap(
    ConfigurationWrapper? configuration,
    GlobalKey<LinkedHeaderState> linkKey,
  ) {
    if (!linked) {
      return configuration;
    }
    return (Widget child) {
      final Widget hosted = Column(
        children: <Widget>[
          LinkedHeader(key: linkKey),
          Expanded(child: _ReachableTrigger(child: child)),
        ],
      );
      return configuration == null ? hosted : configuration(hosted);
    };
  }

  /// Pumps a refresher with this header and returns the harness and, for
  /// [linked] cases, the linked header's key.
  Future<HeaderSetup> pump(
    WidgetTester tester, {
    ConfigurationWrapper? configuration,
    bool enablePullDown = true,
    bool enableTwoLevel = false,
    int itemCount = 30,
    double textScale = 1.0,
    Widget? footer,
    bool enablePullUp = false,
  }) async {
    final GlobalKey<LinkedHeaderState> linkKey = GlobalKey<LinkedHeaderState>();
    final RefreshHarness harness = await pumpRefresher(
      tester,
      header: _build(linkKey),
      configuration: wrap(configuration, linkKey),
      enablePullDown: enablePullDown,
      enableTwoLevel: enableTwoLevel,
      itemCount: itemCount,
      textScale: textScale,
      footer: footer,
      enablePullUp: enablePullUp,
    );
    return HeaderSetup(this, harness, linkKey);
  }

  @override
  String toString() => name;
}

/// A pumped refresher for a [HeaderCase].
class HeaderSetup {
  /// Creates a setup of [headerCase] for [harness].
  const HeaderSetup(this.headerCase, this.harness, this.linkKey);

  /// The header case that was pumped.
  final HeaderCase headerCase;

  /// The refresher harness.
  final RefreshHarness harness;

  /// The key of the linked header; only mounted for [HeaderCase.linked].
  final GlobalKey<LinkedHeaderState> linkKey;

  /// Rebuilds the refresher with a new [configuration], keeping the linked
  /// header in place.
  Future<void> rebuildWith(ConfigurationWrapper configuration) {
    return harness.rebuild(
      configuration: headerCase.wrap(configuration, linkKey),
    );
  }
}

class _ReachableTrigger extends StatelessWidget {
  const _ReachableTrigger({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return child;
    }
    final RefreshConfiguration? ancestor = RefreshConfiguration.of(context);
    if (ancestor == null) {
      return RefreshConfiguration(maxOverScrollExtent: 100, child: child);
    }
    return RefreshConfiguration.copyAncestor(
      context: context,
      maxOverScrollExtent: ancestor.maxOverScrollExtent ?? 100,
      child: child,
    );
  }
}

/// Every header type the shared header tests cover, with default arguments.
final List<HeaderCase> headerCases = <HeaderCase>[
  HeaderCase._(
    'BaseHeader',
    (_) => const BaseHeader(),
    refreshStyle: RefreshStyle.follow,
    height: 60,
  ),
  HeaderCase._(
    'MaterialHeader',
    (_) => const MaterialHeader(),
    refreshStyle: RefreshStyle.front,
    height: 80,
    completeDuration: kIndicatorCompleteDuration,
  ),
  HeaderCase._(
    'WaterDropMaterialHeader',
    (_) => const WaterDropMaterialHeader(),
    refreshStyle: RefreshStyle.front,
    height: 80,
    completeDuration: kIndicatorCompleteDuration,
  ),
  HeaderCase._(
    'WaterDropHeader',
    (_) => const WaterDropHeader(),
    refreshStyle: RefreshStyle.unFollow,
    height: 60,
  ),
  HeaderCase._(
    'CustomHeader',
    (_) => CustomHeader(
      builder: (BuildContext context, RefreshStatus? mode) =>
          SizedBox(height: 60, child: Center(child: Text('custom $mode'))),
    ),
    refreshStyle: RefreshStyle.follow,
    height: 60,
  ),
  HeaderCase._(
    'StretchCircleHeader',
    (_) => StretchCircleHeader(),
    refreshStyle: RefreshStyle.unFollow,
    height: 70,
  ),
  HeaderCase._(
    'TwoLevelHeader',
    (_) => const TwoLevelHeader(),
    refreshStyle: RefreshStyle.follow,
    height: 80,
  ),
  HeaderCase._(
    'HeaderLinkProxy',
    (GlobalKey<LinkedHeaderState> linkKey) => HeaderLinkProxy(linkKey: linkKey),
    refreshStyle: null,
    height: 0,
    completeDuration: const Duration(milliseconds: 200),
    linked: true,
  ),
];

/// A header placed outside the scroll view and driven by [HeaderLinkProxy].
///
/// Records every call the proxy forwards and shows the last mode as text.
class LinkedHeader extends StatefulWidget {
  /// Creates a linked header.
  const LinkedHeader({super.key});

  @override
  LinkedHeaderState createState() => LinkedHeaderState();
}

/// The state of [LinkedHeader], which the proxy calls into.
class LinkedHeaderState extends State<LinkedHeader>
    implements RefreshProcessor {
  /// Every offset forwarded by the proxy.
  final List<double> offsets = <double>[];

  /// Every mode forwarded by the proxy.
  final List<RefreshStatus?> modes = <RefreshStatus?>[];

  /// How many times the proxy asked this header to get ready.
  int readyToRefreshCalls = 0;

  /// How many times the proxy asked this header to end the refresh.
  int endRefreshCalls = 0;

  /// How many times the proxy reset this header.
  int resetValueCalls = 0;

  @override
  void onOffsetChange(double offset) => offsets.add(offset);

  @override
  void onModeChange(RefreshStatus? mode) {
    modes.add(mode);
    setState(() {});
  }

  @override
  Future<void> readyToRefresh() {
    readyToRefreshCalls++;
    return Future<void>.value();
  }

  @override
  Future<void> endRefresh() {
    endRefreshCalls++;
    return Future<void>.value();
  }

  @override
  void resetValue() => resetValueCalls++;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Text(modes.isEmpty ? 'linked none' : 'linked ${modes.last}'),
    );
  }
}

/// A footer placed outside the scroll view and driven by [FooterLinkProxy].
class LinkedFooter extends StatefulWidget {
  /// Creates a linked footer.
  const LinkedFooter({super.key});

  @override
  LinkedFooterState createState() => LinkedFooterState();
}

/// The state of [LinkedFooter], which the proxy calls into.
class LinkedFooterState extends State<LinkedFooter>
    implements LoadingProcessor {
  /// Every offset forwarded by the proxy.
  final List<double> offsets = <double>[];

  /// Every mode forwarded by the proxy.
  final List<LoadStatus?> modes = <LoadStatus?>[];

  @override
  void onOffsetChange(double offset) => offsets.add(offset);

  @override
  void onModeChange(LoadStatus? mode) {
    modes.add(mode);
    setState(() {});
  }

  @override
  Future<void> readyToLoad() => Future<void>.value();

  @override
  Future<void> endLoading() => Future<void>.value();

  @override
  void resetValue() {}

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Text(modes.isEmpty ? 'linked none' : 'linked ${modes.last}'),
    );
  }
}

/// Pulls until the header refreshes, with the pointer released.
Future<void> pullToRefreshing(
  WidgetTester tester,
  RefreshHarness harness,
) async {
  final TestGesture gesture = await slowPull(tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh,
      reason: harness.describe());
  await release(tester, gesture);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    reason: 'the header did not start refreshing after release',
    harness: harness,
  );
}

/// Drives the header through canRefresh, refreshing, completed and failed
/// back to idle and returns the exceptions reported on the way, each
/// prefixed with the status it was reported in.
///
/// With [throughEndStates] `false` each refresh ends with `refreshToIdle`, so
/// the completed and failed content is never built.
Future<List<String>> refreshCycleErrors(
  WidgetTester tester,
  RefreshHarness harness, {
  bool throughEndStates = true,
}) async {
  final List<String> errors = <String>[];
  void check(String state) {
    final Object? error = tester.takeException();
    if (error != null) {
      errors.add('$state: ${error.toString().split('\n').first}');
    }
  }

  check('idle');
  for (final bool failed in <bool>[false, true]) {
    final TestGesture gesture = await slowPull(tester, kPullToRefresh);
    check('${harness.headerStatus}');
    await release(tester, gesture);
    await pumpUntil(
      tester,
      () => harness.headerStatus == RefreshStatus.refreshing,
      harness: harness,
    );
    await pumpFor(tester, const Duration(milliseconds: 600));
    check('refreshing');
    if (!throughEndStates) {
      harness.controller.refreshToIdle();
    } else if (failed) {
      harness.controller.refreshFailed();
    } else {
      harness.controller.refreshCompleted();
    }
    await tester.pump(const Duration(milliseconds: 100));
    check('${harness.headerStatus}');
    await pumpUntil(
      tester,
      () => harness.headerStatus == RefreshStatus.idle,
      harness: harness,
    );
    // Dragging is re-enabled one frame after the header becomes idle.
    await pumpFor(tester, const Duration(milliseconds: 500));
    check('idle');
  }
  return errors;
}

/// Ends the current load with [to] and pumps until the footer has settled.
Future<void> endLoad(RefreshHarness harness, LoadStatus to) async {
  final WidgetTester tester = harness.tester;
  switch (to) {
    case LoadStatus.idle:
      harness.controller.loadComplete();
      break;
    case LoadStatus.failed:
      harness.controller.loadFailed();
      break;
    case LoadStatus.noMore:
      harness.controller.loadNoData();
      break;
    case LoadStatus.canLoading:
    case LoadStatus.loading:
      throw ArgumentError.value(to, 'to');
  }
  await tester.pump();
  await tester.pump();
  expect(harness.footerStatus, to, reason: harness.describe());
  await pumpFor(tester, const Duration(seconds: 1));
}

/// Drives the footer through loading, failed, loading again and noMore and
/// returns the exceptions reported on the way.
Future<List<String>> loadCycleErrors(
  WidgetTester tester,
  RefreshHarness harness,
) async {
  final List<String> errors = <String>[];
  void check(String state) {
    final Object? error = tester.takeException();
    if (error != null) {
      errors.add('$state: ${error.toString().split('\n').first}');
    }
  }

  check('idle');
  await flingToEnd(tester);
  expect(harness.footerStatus, LoadStatus.loading, reason: harness.describe());
  check('loading');
  await endLoad(harness, LoadStatus.failed);
  check('failed');
  await flingToEnd(tester);
  expect(harness.footerStatus, LoadStatus.loading, reason: harness.describe());
  await endLoad(harness, LoadStatus.noMore);
  check('noMore');
  return errors;
}
