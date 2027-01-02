import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:pullex_example/demo/demo_catalog.dart';
import 'package:pullex_example/demo/demo_config.dart';
import 'package:pullex_example/demo/demo_router.dart';
import 'package:pullex_example/demo/demo_scroll_behavior.dart';
import 'package:pullex_example/demo/device_language.dart';
import 'package:pullex_example/demo/focus_ring.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // On the web, Flutter otherwise waits for the user to find its hidden
  // "Enable accessibility" button.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();
  runApp(const MyApp());
}

/// The app around the examples: their list, settings and addresses.
///
/// To see how to use pullex, start with the screens in `lib/ui/`.
class MyApp extends StatefulWidget {
  /// Creates the app.
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final DemoRouteInformationProvider _routeInformationProvider =
      DemoRouteInformationProvider();

  // The Router reads the first address while it builds, too late to change
  // the theme above it, so the delegate starts with that address.
  late final DemoRouterDelegate _routerDelegate = DemoRouterDelegate(
    DemoConfig.fromUri(_routeInformationProvider.value.uri),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    setState(() {
      // The demo screen follows the language of the device.
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _routerDelegate.dispose();
    _routeInformationProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deviceBrightness = MediaQuery.platformBrightnessOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        _routerDelegate,
        _routeInformationProvider.address,
      ]),
      builder: (context, _) {
        final theme = _buildTheme(
          _routerDelegate.currentConfiguration.theme ?? deviceBrightness,
        );
        return MaterialApp.router(
          debugShowCheckedModeBanner: false,
          title: _title,
          // Phone browsers paint their toolbar in this color.
          color: theme.colorScheme.surfaceContainerLow,
          theme: theme,
          scrollBehavior: const DemoScrollBehavior(),
          localizationsDelegates: [
            IndicatorLocalizationsDelegate(deviceLocale),
          ],
          builder: (context, child) => FocusRing(child: child!),
          routerDelegate: _routerDelegate,
          routeInformationParser: const DemoRouteParser(),
          routeInformationProvider: _routeInformationProvider,
        );
      },
    );
  }

  // The browser names its history entries after the title, so the title has to
  // wait for the address: an early one would rename the entry before.
  String get _title {
    final demo = findDemo(_routeInformationProvider.address.value.slug);
    return [if (demo != null) demo.title, 'pullex demo'].join(' · ');
  }

  ThemeData _buildTheme(Brightness brightness) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: Colors.blue,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: colorScheme,
      chipTheme: ChipThemeData(side: BorderSide(color: colorScheme.outline)),
      // Desktop browsers get compact controls by default, but the demo shows
      // a phone screen, and its buttons keep their 48-pixel targets.
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}
