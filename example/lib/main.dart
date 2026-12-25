import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex_example/arabic_pullex_localizations.dart';
import 'package:pullex_example/demo/demo_catalog.dart';
import 'package:pullex_example/demo/demo_config.dart';
import 'package:pullex_example/demo/demo_router.dart';
import 'package:pullex_example/demo/demo_scroll_behavior.dart';
import 'package:pullex_example/demo/focus_ring.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // On the web, Flutter otherwise waits for the user to find its hidden
  // "Enable accessibility" button.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final DemoRouteInformationProvider _routeInformationProvider =
      DemoRouteInformationProvider();

  // The Router reads the first address while it builds, too late to change
  // the theme above it, so the delegate starts with that address.
  late final DemoRouterDelegate _routerDelegate = DemoRouterDelegate(
    DemoConfig.fromUri(_routeInformationProvider.value.uri),
  );

  @override
  void dispose() {
    _routerDelegate.dispose();
    _routeInformationProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _routerDelegate,
        _routeInformationProvider.address,
      ]),
      builder: (context, _) => MaterialApp.router(
        debugShowCheckedModeBanner: false,
        title: _title,
        theme: _buildTheme(Brightness.light),
        darkTheme: _buildTheme(Brightness.dark),
        themeMode: switch (_routerDelegate.currentConfiguration.theme) {
          Brightness.light => ThemeMode.light,
          Brightness.dark => ThemeMode.dark,
          null => ThemeMode.system,
        },
        scrollBehavior: const DemoScrollBehavior(),
        localizationsDelegates: const [
          ArabicPullexLocalizationsDelegate(),
          PullexLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [
          Locale('en'),
          Locale('uk'),
          Locale('fr'),
          Locale('de'),
          Locale('es'),
          Locale('it'),
          Locale('zh'),
          // Traditional Chinese devices report a script (zh_Hant_TW) or only
          // a region (zh_TW, zh_HK). Listed after `zh`, so other Chinese
          // locales still resolve to Simplified.
          Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
          Locale('zh', 'TW'),
          Locale('zh', 'HK'),
          Locale('ja'),
          Locale('ko'),
          Locale('pt'),
          Locale('sv'),
          Locale('nl'),
          Locale('ar'),
        ],
        builder: (context, child) => FocusRing(child: child!),
        routerDelegate: _routerDelegate,
        routeInformationParser: const DemoRouteParser(),
        routeInformationProvider: _routeInformationProvider,
      ),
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
