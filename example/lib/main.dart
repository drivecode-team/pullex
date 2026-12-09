import 'package:flutter/material.dart';
import 'package:pullex/pullex.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:pullex_example/arabic_pullex_localizations.dart';
import 'package:pullex_example/ui/base_header/base_header_example.dart';
import 'package:pullex_example/ui/custom_header/custom_header_example.dart';
import 'package:pullex_example/ui/load_more_base_header/load_more_base_header_example.dart';
import 'package:pullex_example/ui/material_header/material_header_example.dart';
import 'package:pullex_example/ui/stretch_header/stretch_header_example.dart';
import 'package:pullex_example/ui/two_level_refresh/two_level_refresh_example.dart';
import 'package:pullex_example/ui/water_drop_header/water_drop_header_example.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool _enableRefreshHaptics = false;
  bool _enableLoadMoreHaptics = false;

  @override
  Widget build(BuildContext context) {
    return RefreshConfiguration(
      enableRefreshVibrate: _enableRefreshHaptics,
      enableLoadMoreVibrate: _enableLoadMoreHaptics,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Pullex Refresh Example',
        theme: ThemeData(
          primarySwatch: Colors.blue,
        ),
        darkTheme: ThemeData(
          primarySwatch: Colors.blue,
          brightness: Brightness.dark,
        ),
        themeMode: ThemeMode.system,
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
        home: ExampleHomePage(
          enableRefreshHaptics: _enableRefreshHaptics,
          enableLoadMoreHaptics: _enableLoadMoreHaptics,
          onRefreshHapticsChanged: (value) {
            setState(() => _enableRefreshHaptics = value);
          },
          onLoadMoreHapticsChanged: (value) {
            setState(() => _enableLoadMoreHaptics = value);
          },
        ),
      ),
    );
  }
}

class ExampleHomePage extends StatelessWidget {
  const ExampleHomePage({
    super.key,
    required this.enableRefreshHaptics,
    required this.enableLoadMoreHaptics,
    required this.onRefreshHapticsChanged,
    required this.onLoadMoreHapticsChanged,
  });

  final bool enableRefreshHaptics;
  final bool enableLoadMoreHaptics;
  final ValueChanged<bool> onRefreshHapticsChanged;
  final ValueChanged<bool> onLoadMoreHapticsChanged;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pullex Refresh Example')),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Refresh haptics'),
            subtitle: const Text('Vibrate when a refresh starts'),
            value: enableRefreshHaptics,
            onChanged: onRefreshHapticsChanged,
          ),
          SwitchListTile(
            title: const Text('Load-more haptics'),
            subtitle: const Text('Vibrate when loading more starts'),
            value: enableLoadMoreHaptics,
            onChanged: onLoadMoreHapticsChanged,
          ),
          const Divider(),
          ListTile(
            title: const Text('Base Header Example'),
            onTap: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => const BaseHeaderExample(),
              ));
            },
          ),
          ListTile(
            title: const Text('Load More Base Header Example'),
            onTap: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => const LoadMoreBaseHeaderExample(),
              ));
            },
          ),
          ListTile(
            title: const Text('TwoLevel Header Example'),
            onTap: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => const TwoLevelRefreshExample(),
              ));
            },
          ),
          ListTile(
            title: const Text('Stretch Header Example'),
            onTap: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => const StretchHeaderExample(),
              ));
            },
          ),
          ListTile(
            title: const Text('Water Drop Header Example'),
            onTap: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => const WaterDropHeaderExample(),
              ));
            },
          ),
          ListTile(
            title: const Text('Material Header Example'),
            onTap: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => const MaterialHeaderExample(),
              ));
            },
          ),
          ListTile(
            title: const Text('Custom Header Example'),
            onTap: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => const CustomHeaderExample(),
              ));
            },
          ),
        ],
      ),
    );
  }
}
