import 'package:flutter/cupertino.dart'
    show
        CupertinoApp,
        CupertinoLocalizations,
        CupertinoPageScaffold,
        CupertinoTheme,
        CupertinoThemeData,
        DefaultCupertinoLocalizations;
import 'package:flutter/foundation.dart' show AsyncCallback;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import 'finders.dart';

/// The app shell that [pumpRefresher] builds around the refresher.
enum RefresherHost {
  /// `MaterialApp` with a `Scaffold`. The default.
  material,

  /// `CupertinoApp` with a `CupertinoPageScaffold` and no Material
  /// localizations.
  cupertino,

  /// `WidgetsApp` only, with no Material or Cupertino ancestors.
  widgets,
}

/// Wraps the refresher, typically in a [RefreshConfiguration].
///
/// Changing between `null` and a wrapper in [RefreshHarness.rebuild] changes
/// the tree shape and remounts the refresher, so pass a wrapper to both builds
/// when a test changes configuration at runtime.
typedef ConfigurationWrapper = Widget Function(Widget child);

/// Key of the [RepaintBoundary] around the refresher. Goldens capture it.
const Key refresherBoundaryKey =
    ValueKey<String>('pullex-test-refresher-boundary');

/// The default test surface in logical pixels, at device pixel ratio 1.0.
const Size kDefaultSurfaceSize = Size(400, 800);

/// Pumps a [PullexRefresh] inside an app shell and returns a harness that
/// records every header and footer transition and every callback.
///
/// The default child is a `ListView.builder` with [itemCount] items of
/// [itemExtent] logical pixels. [scrollDirection] and [reverse] are passed to
/// [PullexRefresh], so they also apply to a custom [child]. When [builder] is
/// set, [PullexRefresh.builder] is used and [child], [header] and [footer]
/// are ignored.
///
/// The harness wraps [onRefresh], [onLoading] and [onTwoLevel] to count calls,
/// so [PullexRefresh] always receives non-null callbacks. Set
/// [countCallbacks] to `false` to pass them through unchanged.
///
/// [onRefreshAsync] and [onLoadingAsync] are counted the same way and passed
/// only when set. A side with an async callback gets no plain one, since
/// [PullexRefresh] asserts that at most one of the two is passed.
///
/// A controller created here is disposed in teardown; a passed [controller]
/// is owned by the caller.
Future<RefreshHarness> pumpRefresher(
  WidgetTester tester, {
  RefreshController? controller,
  Widget? header,
  Widget? footer,
  bool enablePullDown = true,
  bool enablePullUp = false,
  bool enableTwoLevel = false,
  VoidCallback? onRefresh,
  VoidCallback? onLoading,
  AsyncCallback? onRefreshAsync,
  AsyncCallback? onLoadingAsync,
  OnTwoLevel? onTwoLevel,
  bool countCallbacks = true,
  ConfigurationWrapper? configuration,
  Widget? child,
  RefresherBuilder? builder,
  int itemCount = 30,
  double itemExtent = 50,
  Axis? scrollDirection,
  bool? reverse,
  ScrollPhysics? physics,
  ScrollController? scrollController,
  Key? refresherKey,
  TextDirection textDirection = TextDirection.ltr,
  Brightness theme = Brightness.light,
  double textScale = 1.0,
  bool disableAnimations = false,
  Locale? locale,
  bool pullexLocalizations = true,
  RefresherHost host = RefresherHost.material,
  Size surfaceSize = kDefaultSurfaceSize,
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final RefreshController effectiveController;
  if (controller == null) {
    effectiveController = RefreshController();
    addTearDown(effectiveController.dispose);
  } else {
    effectiveController = controller;
  }

  final RefreshHarness harness = RefreshHarness._(
    tester,
    _RefresherSpec(
      controller: effectiveController,
      header: header,
      footer: footer,
      enablePullDown: enablePullDown,
      enablePullUp: enablePullUp,
      enableTwoLevel: enableTwoLevel,
      onRefresh: onRefresh,
      onLoading: onLoading,
      onRefreshAsync: onRefreshAsync,
      onLoadingAsync: onLoadingAsync,
      onTwoLevel: onTwoLevel,
      countCallbacks: countCallbacks,
      configuration: configuration,
      child: child,
      builder: builder,
      itemCount: itemCount,
      itemExtent: itemExtent,
      scrollDirection: scrollDirection,
      reverse: reverse,
      physics: physics,
      scrollController: scrollController,
      refresherKey: refresherKey,
      textDirection: textDirection,
      theme: theme,
      textScale: textScale,
      disableAnimations: disableAnimations,
      locale: locale,
      pullexLocalizations: pullexLocalizations,
      host: host,
      isMounted: true,
    ),
  );
  harness._listenTo(effectiveController);
  await tester.pumpWidget(harness._buildApp());
  return harness;
}

/// A pumped [PullexRefresh] with its controller, call counters and the log of
/// every status the controller's notifiers emitted.
///
/// Logs start empty and record emissions only, beginning before the first
/// frame, so a status change caused by mounting is recorded too. Values set
/// without notification (`requestRefresh(needCallback: false)`) are not.
class RefreshHarness {
  RefreshHarness._(this.tester, this._spec);

  /// The tester that pumped this harness.
  final WidgetTester tester;

  _RefresherSpec _spec;
  RefreshNotifier<RefreshStatus>? _headerNotifier;
  RefreshNotifier<LoadStatus>? _footerNotifier;
  int _refreshCalls = 0;
  int _loadCalls = 0;
  int _refreshAsyncCalls = 0;
  int _loadAsyncCalls = 0;

  /// Every value the header notifier emitted, in order.
  final List<RefreshStatus> headerLog = <RefreshStatus>[];

  /// Every value the footer notifier emitted, in order.
  final List<LoadStatus> footerLog = <LoadStatus>[];

  /// The `isOpen` argument of every `onTwoLevel` call, in order.
  final List<bool> twoLevelCalls = <bool>[];

  /// The controller currently passed to the refresher.
  RefreshController get controller => _spec.controller;

  /// How many times `onRefresh` was called.
  int get refreshCalls => _refreshCalls;

  /// How many times `onLoading` was called.
  int get loadCalls => _loadCalls;

  /// How many times `onRefreshAsync` was called.
  int get refreshAsyncCalls => _refreshAsyncCalls;

  /// How many times `onLoadingAsync` was called.
  int get loadAsyncCalls => _loadAsyncCalls;

  /// The current header status of [controller].
  RefreshStatus? get headerStatus => controller.headerStatus;

  /// The current footer status of [controller].
  LoadStatus? get footerStatus => controller.footerStatus;

  /// The scroll position bound to [controller].
  ///
  /// Throws a [StateError] when no indicator has bound a position yet.
  ScrollPosition get position {
    final ScrollPosition? position = controller.position;
    if (position == null) {
      throw StateError('The controller has no scroll position yet.\n'
          '${describe()}');
    }
    return position;
  }

  /// The main [Scrollable] of the refresher.
  Finder get scrollable => refresherScrollable();

  /// Asserts that the header emitted exactly [expected], in order.
  void expectHeaderLog(List<RefreshStatus> expected, {String? reason}) {
    expect(
      headerLog,
      equals(expected),
      reason: reason ?? 'Header transitions were $headerLog.',
    );
  }

  /// Asserts that the footer emitted exactly [expected], in order.
  void expectFooterLog(List<LoadStatus> expected, {String? reason}) {
    expect(
      footerLog,
      equals(expected),
      reason: reason ?? 'Footer transitions were $footerLog.',
    );
  }

  /// Empties both logs and the two-level call list. Counters are kept.
  void clearLogs() {
    headerLog.clear();
    footerLog.clear();
    twoLevelCalls.clear();
  }

  /// A multi-line summary of statuses, logs and counters for failure messages.
  String describe() {
    return 'header: $headerStatus, log $headerLog\n'
        'footer: $footerStatus, log $footerLog\n'
        'onRefresh x$refreshCalls, onLoading x$loadCalls, '
        'onRefreshAsync x$refreshAsyncCalls, '
        'onLoadingAsync x$loadAsyncCalls, '
        'onTwoLevel $twoLevelCalls';
  }

  /// Pumps the same tree with the given values replaced; `null` keeps the
  /// current value.
  ///
  /// The refresher keeps its state unless [refresherKey] changes or
  /// [configuration] switches between absent and present. A new [controller]
  /// is owned by the caller; the logs follow it from this call on.
  Future<void> rebuild({
    RefreshController? controller,
    Widget? header,
    Widget? footer,
    bool? enablePullDown,
    bool? enablePullUp,
    bool? enableTwoLevel,
    ConfigurationWrapper? configuration,
    Widget? child,
    Key? refresherKey,
    TextDirection? textDirection,
    Brightness? theme,
    double? textScale,
  }) async {
    final RefreshController? previous =
        controller == null ? null : _spec.controller;
    _spec = _spec.copyWith(
      controller: controller,
      header: header,
      footer: footer,
      enablePullDown: enablePullDown,
      enablePullUp: enablePullUp,
      enableTwoLevel: enableTwoLevel,
      configuration: configuration,
      child: child,
      refresherKey: refresherKey,
      textDirection: textDirection,
      theme: theme,
      textScale: textScale,
      isMounted: true,
    );
    if (controller != null && !identical(controller, previous)) {
      _stopListening();
      _listenTo(controller);
    }
    await tester.pumpWidget(_buildApp());
  }

  /// Replaces the refresher with an empty box and keeps the app shell, which
  /// disposes the refresher and its indicators.
  Future<void> unmount() async {
    _spec = _spec.copyWith(isMounted: false);
    await tester.pumpWidget(_buildApp());
  }

  void _listenTo(RefreshController controller) {
    _headerNotifier = controller.headerMode;
    _footerNotifier = controller.footerMode;
    _headerNotifier?.addListener(_recordHeader);
    _footerNotifier?.addListener(_recordFooter);
  }

  void _stopListening() {
    _headerNotifier?.removeListener(_recordHeader);
    _footerNotifier?.removeListener(_recordFooter);
    _headerNotifier = null;
    _footerNotifier = null;
  }

  void _recordHeader() {
    final RefreshNotifier<RefreshStatus>? notifier = _headerNotifier;
    if (notifier != null) {
      headerLog.add(notifier.value);
    }
  }

  void _recordFooter() {
    final RefreshNotifier<LoadStatus>? notifier = _footerNotifier;
    if (notifier != null) {
      footerLog.add(notifier.value);
    }
  }

  void _handleRefresh() {
    _refreshCalls++;
    _spec.onRefresh?.call();
  }

  void _handleLoading() {
    _loadCalls++;
    _spec.onLoading?.call();
  }

  Future<void> _handleRefreshAsync() {
    _refreshAsyncCalls++;
    final AsyncCallback? callback = _spec.onRefreshAsync;
    return callback == null ? Future<void>.value() : callback();
  }

  Future<void> _handleLoadingAsync() {
    _loadAsyncCalls++;
    final AsyncCallback? callback = _spec.onLoadingAsync;
    return callback == null ? Future<void>.value() : callback();
  }

  void _handleTwoLevel(bool isOpen) {
    twoLevelCalls.add(isOpen);
    _spec.onTwoLevel?.call(isOpen);
  }

  Widget _buildRefresher() {
    final _RefresherSpec spec = _spec;
    final AsyncCallback? onRefreshAsync = spec.onRefreshAsync == null
        ? null
        : spec.countCallbacks
            ? _handleRefreshAsync
            : spec.onRefreshAsync;
    final AsyncCallback? onLoadingAsync = spec.onLoadingAsync == null
        ? null
        : spec.countCallbacks
            ? _handleLoadingAsync
            : spec.onLoadingAsync;
    final VoidCallback? onRefresh = onRefreshAsync != null
        ? null
        : spec.countCallbacks
            ? _handleRefresh
            : spec.onRefresh;
    final VoidCallback? onLoading = onLoadingAsync != null
        ? null
        : spec.countCallbacks
            ? _handleLoading
            : spec.onLoading;
    final OnTwoLevel? onTwoLevel =
        spec.countCallbacks ? _handleTwoLevel : spec.onTwoLevel;
    final RefresherBuilder? builder = spec.builder;
    if (builder != null) {
      return PullexRefresh.builder(
        key: spec.refresherKey,
        controller: spec.controller,
        builder: builder,
        enablePullDown: spec.enablePullDown,
        enablePullUp: spec.enablePullUp,
        enableTwoLevel: spec.enableTwoLevel,
        onRefresh: onRefresh,
        onLoading: onLoading,
        onRefreshAsync: onRefreshAsync,
        onLoadingAsync: onLoadingAsync,
        onTwoLevel: onTwoLevel,
      );
    }
    return PullexRefresh(
      key: spec.refresherKey,
      controller: spec.controller,
      header: spec.header,
      footer: spec.footer,
      enablePullDown: spec.enablePullDown,
      enablePullUp: spec.enablePullUp,
      enableTwoLevel: spec.enableTwoLevel,
      onRefresh: onRefresh,
      onLoading: onLoading,
      onRefreshAsync: onRefreshAsync,
      onLoadingAsync: onLoadingAsync,
      onTwoLevel: onTwoLevel,
      scrollDirection: spec.scrollDirection,
      reverse: spec.reverse,
      physics: spec.physics,
      scrollController: spec.scrollController,
      child: spec.child ??
          ListView.builder(
            itemCount: spec.itemCount,
            itemExtent: spec.itemExtent,
            itemBuilder: (BuildContext context, int index) =>
                Text('item $index'),
          ),
    );
  }

  Widget _buildBody() {
    final _RefresherSpec spec = _spec;
    // The background is painted inside the boundary so goldens capture it.
    Widget content = RepaintBoundary(
      key: refresherBoundaryKey,
      child: Builder(
        builder: (BuildContext context) => ColoredBox(
          color: _backgroundColor(context, spec),
          child: spec.isMounted ? _buildRefresher() : const SizedBox.expand(),
        ),
      ),
    );
    final ConfigurationWrapper? configuration = spec.configuration;
    if (configuration != null) {
      content = configuration(content);
    }
    return Directionality(textDirection: spec.textDirection, child: content);
  }

  Widget _buildApp() {
    final _RefresherSpec spec = _spec;
    final Locale locale = spec.locale ?? const Locale('en', 'US');
    final List<LocalizationsDelegate<Object?>> delegates =
        <LocalizationsDelegate<Object?>>[
      if (spec.pullexLocalizations) PullexLocalizations.delegate,
      if (spec.host == RefresherHost.material)
        const _AnyLocaleDelegate<MaterialLocalizations>(
          DefaultMaterialLocalizations.load,
        ),
      if (spec.host != RefresherHost.widgets)
        const _AnyLocaleDelegate<CupertinoLocalizations>(
          DefaultCupertinoLocalizations.load,
        ),
    ];
    Widget mediaQueryOverrides(BuildContext context, Widget? child) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(spec.textScale),
          disableAnimations: spec.disableAnimations,
        ),
        child: child ?? const SizedBox.shrink(),
      );
    }

    switch (spec.host) {
      case RefresherHost.material:
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(brightness: spec.theme),
          locale: locale,
          supportedLocales: <Locale>[locale],
          localizationsDelegates: delegates,
          builder: mediaQueryOverrides,
          home: Scaffold(body: _buildBody()),
        );
      case RefresherHost.cupertino:
        return CupertinoApp(
          debugShowCheckedModeBanner: false,
          theme: CupertinoThemeData(brightness: spec.theme),
          locale: locale,
          supportedLocales: <Locale>[locale],
          localizationsDelegates: delegates,
          builder: mediaQueryOverrides,
          home: CupertinoPageScaffold(child: _buildBody()),
        );
      case RefresherHost.widgets:
        return WidgetsApp(
          debugShowCheckedModeBanner: false,
          color: const Color(0xFF2196F3),
          locale: locale,
          supportedLocales: <Locale>[locale],
          localizationsDelegates: delegates,
          builder: mediaQueryOverrides,
          pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) {
            return PageRouteBuilder<T>(
              settings: settings,
              pageBuilder: (BuildContext context, Animation<double> animation,
                      Animation<double> secondaryAnimation) =>
                  builder(context),
            );
          },
          home: _buildBody(),
        );
    }
  }

  static Color _backgroundColor(BuildContext context, _RefresherSpec spec) {
    switch (spec.host) {
      case RefresherHost.material:
        return Theme.of(context).scaffoldBackgroundColor;
      case RefresherHost.cupertino:
        return CupertinoTheme.of(context).scaffoldBackgroundColor;
      case RefresherHost.widgets:
        return spec.theme == Brightness.dark
            ? const Color(0xFF000000)
            : const Color(0xFFFFFFFF);
    }
  }
}

// Loads the English defaults for any locale, so tests can switch the pullex
// locale without depending on flutter_localizations.
class _AnyLocaleDelegate<T> extends LocalizationsDelegate<T> {
  const _AnyLocaleDelegate(this._load);

  final Future<T> Function(Locale locale) _load;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<T> load(Locale locale) => _load(locale);

  @override
  bool shouldReload(_AnyLocaleDelegate<T> old) => false;
}

class _RefresherSpec {
  const _RefresherSpec({
    required this.controller,
    required this.header,
    required this.footer,
    required this.enablePullDown,
    required this.enablePullUp,
    required this.enableTwoLevel,
    required this.onRefresh,
    required this.onLoading,
    required this.onRefreshAsync,
    required this.onLoadingAsync,
    required this.onTwoLevel,
    required this.countCallbacks,
    required this.configuration,
    required this.child,
    required this.builder,
    required this.itemCount,
    required this.itemExtent,
    required this.scrollDirection,
    required this.reverse,
    required this.physics,
    required this.scrollController,
    required this.refresherKey,
    required this.textDirection,
    required this.theme,
    required this.textScale,
    required this.disableAnimations,
    required this.locale,
    required this.pullexLocalizations,
    required this.host,
    required this.isMounted,
  });

  final RefreshController controller;
  final Widget? header;
  final Widget? footer;
  final bool enablePullDown;
  final bool enablePullUp;
  final bool enableTwoLevel;
  final VoidCallback? onRefresh;
  final VoidCallback? onLoading;
  final AsyncCallback? onRefreshAsync;
  final AsyncCallback? onLoadingAsync;
  final OnTwoLevel? onTwoLevel;
  final bool countCallbacks;
  final ConfigurationWrapper? configuration;
  final Widget? child;
  final RefresherBuilder? builder;
  final int itemCount;
  final double itemExtent;
  final Axis? scrollDirection;
  final bool? reverse;
  final ScrollPhysics? physics;
  final ScrollController? scrollController;
  final Key? refresherKey;
  final TextDirection textDirection;
  final Brightness theme;
  final double textScale;
  final bool disableAnimations;
  final Locale? locale;
  final bool pullexLocalizations;
  final RefresherHost host;
  final bool isMounted;

  _RefresherSpec copyWith({
    RefreshController? controller,
    Widget? header,
    Widget? footer,
    bool? enablePullDown,
    bool? enablePullUp,
    bool? enableTwoLevel,
    ConfigurationWrapper? configuration,
    Widget? child,
    Key? refresherKey,
    TextDirection? textDirection,
    Brightness? theme,
    double? textScale,
    bool? isMounted,
  }) {
    return _RefresherSpec(
      controller: controller ?? this.controller,
      header: header ?? this.header,
      footer: footer ?? this.footer,
      enablePullDown: enablePullDown ?? this.enablePullDown,
      enablePullUp: enablePullUp ?? this.enablePullUp,
      enableTwoLevel: enableTwoLevel ?? this.enableTwoLevel,
      onRefresh: onRefresh,
      onLoading: onLoading,
      onRefreshAsync: onRefreshAsync,
      onLoadingAsync: onLoadingAsync,
      onTwoLevel: onTwoLevel,
      countCallbacks: countCallbacks,
      configuration: configuration ?? this.configuration,
      child: child ?? this.child,
      builder: builder,
      itemCount: itemCount,
      itemExtent: itemExtent,
      scrollDirection: scrollDirection,
      reverse: reverse,
      physics: physics,
      scrollController: scrollController,
      refresherKey: refresherKey ?? this.refresherKey,
      textDirection: textDirection ?? this.textDirection,
      theme: theme ?? this.theme,
      textScale: textScale ?? this.textScale,
      disableAnimations: disableAnimations,
      locale: locale,
      pullexLocalizations: pullexLocalizations,
      host: host,
      isMounted: isMounted ?? this.isMounted,
    );
  }
}
