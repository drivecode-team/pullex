import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex_example/demo/browser.dart' as browser;
import 'package:pullex_example/demo/demo_catalog.dart';
import 'package:pullex_example/demo/demo_config.dart';
import 'package:pullex_example/demo/demo_shell.dart';
import 'package:pullex_example/demo/haptics_settings.dart';

/// Translates between the address of the app and a [DemoConfig].
class DemoRouteParser extends RouteInformationParser<DemoConfig> {
  /// Creates a parser.
  const DemoRouteParser();

  @override
  Future<DemoConfig> parseRouteInformation(RouteInformation routeInformation) =>
      SynchronousFuture(DemoConfig.fromUri(routeInformation.uri));

  @override
  RouteInformation restoreRouteInformation(DemoConfig configuration) =>
      RouteInformation(uri: configuration.toUri());
}

/// Keeps the address of the app and the address in the browser the same.
///
/// Flutter's [PlatformRouteInformationProvider] cannot start with an address
/// that is not a valid URI. When the app drops a part of an address that it
/// cannot read, that provider also adds a history entry, which keeps the Back
/// button of the browser from leaving the demo.
///
/// The state of every history entry that the app writes tells whether the
/// entry before it is the gallery. An address typed by hand has no state.
class DemoRouteInformationProvider extends RouteInformationProvider
    with ChangeNotifier, WidgetsBindingObserver {
  /// Creates a provider that starts with the address the app was opened at,
  /// or with the start page if that address is not valid.
  ///
  /// [goBack] goes back in the history of the browser, or returns false if
  /// there is none.
  DemoRouteInformationProvider({bool Function() goBack = browser.goBack})
      : _goBack = goBack {
    WidgetsBinding.instance.addObserver(this);
  }

  final bool Function() _goBack;

  RouteInformation _value = RouteInformation(
    uri: Uri.tryParse(
          WidgetsBinding.instance.platformDispatcher.defaultRouteName,
        ) ??
        Uri(path: '/'),
  );

  late final ValueNotifier<DemoConfig> _address = ValueNotifier(_config);

  /// The config in the address bar, which follows the config of the app.
  ValueListenable<DemoConfig> get address => _address;

  @override
  RouteInformation get value => _value;

  DemoConfig get _config => DemoConfig.fromUri(_value.uri);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _address.dispose();
    super.dispose();
  }

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) {
    final isTyped = routeInformation.state == null;
    final slug = DemoConfig.fromUri(routeInformation.uri).slug;
    // Back and Forward change the demo and keep the settings, which only
    // Reset clears.
    _value = isTyped
        ? routeInformation
        : RouteInformation(
            uri: _config.withSlug(slug).toUri(),
            state: routeInformation.state,
          );
    notifyListeners();
    return SynchronousFuture(true);
  }

  @override
  void routerReportsNewRouteInformation(
    RouteInformation routeInformation, {
    RouteInformationReportingType type = RouteInformationReportingType.none,
  }) {
    final previous = _config;
    final next = DemoConfig.fromUri(routeInformation.uri);
    final isReturn = previous.slug != null && next.slug == null;
    if (isReturn && _value.state == true && _goBack()) {
      // The browser now reports the entry of the gallery.
      _value = routeInformation;
      return;
    }

    final isReplacement = isReturn ||
        next == previous ||
        type == RouteInformationReportingType.neglect;
    _value = RouteInformation(
      uri: routeInformation.uri,
      state: isReplacement ? _value.state ?? false : previous.slug == null,
    );
    SystemNavigator.selectMultiEntryHistory();
    SystemNavigator.routeInformationUpdated(
      uri: _value.uri,
      state: _value.state,
      replace: isReplacement,
    );
    _address.value = next;
  }
}

/// Holds the current [DemoConfig] and shows it in a [DemoShell].
class DemoRouterDelegate extends RouterDelegate<DemoConfig>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<DemoConfig>
    implements ValueListenable<DemoConfig> {
  /// Creates a delegate that starts with [initialConfiguration].
  DemoRouterDelegate(DemoConfig initialConfiguration)
      : _configuration = initialConfiguration;

  static const LocalKey _galleryKey = ValueKey('gallery');
  static const LocalKey _demoKey = ValueKey('demo');

  // Kept here rather than in the shell, so that the switches survive a visit
  // to the gallery.
  final ValueNotifier<HapticsSettings> _haptics = ValueNotifier(defaultHaptics);

  DemoConfig _configuration;

  @override
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  @override
  DemoConfig get currentConfiguration => _configuration;

  @override
  DemoConfig get value => _configuration;

  @override
  void dispose() {
    _haptics.dispose();
    super.dispose();
  }

  @override
  Future<void> setNewRoutePath(DemoConfig configuration) {
    _show(configuration);
    return SynchronousFuture(null);
  }

  @override
  Widget build(BuildContext context) {
    final isWide = DemoShell.isWide(context);
    // The page is in English. Only the demo screen follows the language of
    // the device.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ValueListenableBuilder(
        valueListenable: _haptics,
        builder: (context, haptics, child) => RefreshConfiguration(
          enableRefreshVibrate: haptics.refresh,
          enableLoadMoreVibrate: haptics.loadMore,
          child: child!,
        ),
        child: Navigator(
          key: navigatorKey,
          pages: [
            if (!isWide)
              MaterialPage(
                key: _galleryKey,
                // An unknown slug stays, so the gallery can report it.
                child: _buildShell(
                  _hasDemo ? _configuration.withSlug(null) : _configuration,
                ),
              ),
            if (isWide || _hasDemo)
              MaterialPage(key: _demoKey, child: _buildShell(_configuration)),
          ],
          onDidRemovePage: _handlePageRemoved,
        ),
      ),
    );
  }

  bool get _hasDemo => findDemo(_configuration.slug) != null;

  Widget _buildShell(DemoConfig config) => DemoShell(
        config: config,
        currentConfig: this,
        haptics: _haptics,
        onConfigChanged: _changeSettings,
        onDemoSelected: (demo) => _show(_configuration.withSlug(demo.slug)),
      );

  void _show(DemoConfig configuration) {
    if (configuration == _configuration) return;
    _configuration = configuration;
    notifyListeners();
  }

  // Replaces the history entry, so that the Back button of the browser leaves
  // the demo instead of undoing every setting.
  void _changeSettings(DemoConfig configuration) {
    Router.neglect(
      navigatorKey.currentContext!,
      () => _show(configuration),
    );
  }

  // The Navigator also reports the pages that build left out. The demo page
  // is one of them only after the slug has changed, so a demo that is still
  // selected means that the user went back.
  void _handlePageRemoved(Page<Object?> page) {
    if (page.key == _demoKey && _hasDemo) _show(_configuration.withSlug(null));
  }
}
