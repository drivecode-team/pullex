import 'package:flutter/widgets.dart';
import 'package:pullex_example/ui/base_header/base_header_example.dart';
import 'package:pullex_example/ui/custom_header/custom_header_example.dart';
import 'package:pullex_example/ui/load_more_base_header/load_more_base_header_example.dart';
import 'package:pullex_example/ui/material_header/material_header_example.dart';
import 'package:pullex_example/ui/stretch_header/stretch_header_example.dart';
import 'package:pullex_example/ui/two_level_refresh/two_level_refresh_example.dart';
import 'package:pullex_example/ui/water_drop_header/water_drop_header_example.dart';

/// Where the web build of this app is published.
const String demoUrl = 'https://drivecode-team.github.io/pullex/';

/// The page of the package on pub.dev.
const String packageUrl = 'https://pub.dev/packages/pullex';

/// The repository of the package.
const String repositoryUrl = 'https://github.com/drivecode-team/pullex';

/// The package version the app was built with, or empty when the build does
/// not define `DEMO_VERSION`.
const String demoVersion = String.fromEnvironment('DEMO_VERSION');

// A published build links to the commit it was built from, so the source it
// opens is the code that is running.
const String _sourceRef =
    String.fromEnvironment('DEMO_REF', defaultValue: 'main');

/// One screen of the demo app.
class Demo {
  /// Creates a demo.
  const Demo({
    required this.slug,
    required this.title,
    required this.hint,
    required this.sourcePath,
    required this.builder,
  });

  /// The name of the demo in the address of the app.
  ///
  /// Published documentation links to it, so it never changes.
  final String slug;

  /// The name of the demo in the list.
  final String title;

  /// One line that says what to try.
  final String hint;

  /// The file with the screen, relative to the root of the repository.
  final String sourcePath;

  /// Builds the screen.
  final WidgetBuilder builder;

  /// The address of the file with the screen on GitHub.
  Uri get sourceUrl => Uri.parse('$repositoryUrl/blob/$_sourceRef/$sourcePath');
}

/// Every demo, in the order of the list.
final List<Demo> demoCatalog = List.unmodifiable([
  Demo(
    slug: 'base-header',
    title: 'Base Header',
    hint: 'Pull the list down, then let go.',
    sourcePath: 'example/lib/ui/base_header/base_header_example.dart',
    builder: (_) => const BaseHeaderExample(),
  ),
  Demo(
    slug: 'load-more',
    title: 'Load More',
    hint: 'Scroll to the end, then pull up or tap the footer.',
    sourcePath:
        'example/lib/ui/load_more_base_header/load_more_base_header_example.dart',
    builder: (_) => const LoadMoreBaseHeaderExample(),
  ),
  Demo(
    slug: 'material-header',
    title: 'Material',
    hint: 'Pick one of the two Material headers, then pull.',
    sourcePath: 'example/lib/ui/material_header/material_header_example.dart',
    builder: (_) => const MaterialHeaderExample(),
  ),
  Demo(
    slug: 'water-drop',
    title: 'Water Drop',
    hint: 'Pull slowly and watch the drop stretch.',
    sourcePath:
        'example/lib/ui/water_drop_header/water_drop_header_example.dart',
    builder: (_) => const WaterDropHeaderExample(),
  ),
  Demo(
    slug: 'stretch-header',
    title: 'Stretch',
    hint: 'Pick a dismiss type and a circle type, then pull.',
    sourcePath: 'example/lib/ui/stretch_header/stretch_header_example.dart',
    builder: (_) => const StretchHeaderExample(),
  ),
  Demo(
    slug: 'two-level',
    title: 'Two Level',
    hint: 'Start near the top and keep pulling.',
    sourcePath:
        'example/lib/ui/two_level_refresh/two_level_refresh_example.dart',
    builder: (_) => const TwoLevelRefreshExample(),
  ),
  Demo(
    slug: 'custom-header',
    title: 'Custom',
    hint: 'Pull and watch the offset and the status change.',
    sourcePath: 'example/lib/ui/custom_header/custom_header_example.dart',
    builder: (_) => const CustomHeaderExample(),
  ),
]);

/// Returns the demo with [slug], or null if there is none.
Demo? findDemo(String? slug) {
  for (final demo in demoCatalog) {
    if (demo.slug == slug) return demo;
  }
  return null;
}
