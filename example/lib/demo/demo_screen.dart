import 'package:flutter/material.dart';
import 'package:pullex_example/demo/demo_catalog.dart';
import 'package:pullex_example/demo/demo_config.dart';

/// The screen of a demo, running with the settings of a [DemoConfig].
///
/// The screens know nothing about the settings: they read them from the
/// theme, the text direction and the media query, as they would in any app.
class DemoScreen extends StatelessWidget {
  /// Creates the screen of [demo].
  const DemoScreen({super.key, required this.demo, required this.config});

  /// The demo to run.
  final Demo demo;

  /// The settings to run it with.
  final DemoConfig config;

  @override
  Widget build(BuildContext context) {
    final textScale = config.textScale;
    return Theme(
      data: Theme.of(context).copyWith(platform: config.scrollPlatform),
      child: Directionality(
        textDirection: config.direction ??
            // The direction of the device language: the page around the screen
            // is always left-to-right.
            WidgetsLocalizations.of(context).textDirection,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: textScale == null ? null : TextScaler.linear(textScale),
          ),
          child: KeyedSubtree(
            // A new scroll feel starts the screen afresh, so that a pull or a
            // refresh in progress never mixes two kinds of physics.
            key: ValueKey((demo.slug, config.scrollPlatform)),
            child: Builder(builder: demo.builder),
          ),
        ),
      ),
    );
  }
}
