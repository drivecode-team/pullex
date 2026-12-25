import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pullex_example/demo/demo_catalog.dart';
import 'package:pullex_example/demo/demo_config.dart';
import 'package:pullex_example/demo/demo_controls.dart';
import 'package:pullex_example/demo/demo_screen.dart';
import 'package:pullex_example/demo/device_frame.dart';
import 'package:pullex_example/demo/haptics_settings.dart';
import 'package:pullex_example/demo/open_link.dart';

/// The page around the demo screens.
///
/// A narrow window shows either the list of demos or, once
/// [DemoConfig.slug] names one, its screen. A wide window shows the list, the
/// screen in a phone frame and the controls side by side, and starts with the
/// first demo.
class DemoShell extends StatelessWidget {
  /// Creates a shell.
  const DemoShell({
    super.key,
    required this.config,
    required this.currentConfig,
    required this.haptics,
    required this.onConfigChanged,
    required this.onDemoSelected,
  });

  /// The demo and the settings to show.
  final DemoConfig config;

  /// The config of the app at any moment, for the controls sheet.
  ///
  /// The sheet is a route of its own, which does not rebuild with this shell.
  final ValueListenable<DemoConfig> currentConfig;

  /// The state of the haptics switches. Write to it to change them.
  final ValueNotifier<HapticsSettings> haptics;

  /// Called with the new config when the user changes a setting.
  final ValueChanged<DemoConfig> onConfigChanged;

  /// Called when the user picks a demo from the list.
  final ValueChanged<Demo> onDemoSelected;

  /// Whether the window has room for the list beside the demo screen.
  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 960;

  @override
  Widget build(BuildContext context) {
    final isWide = DemoShell.isWide(context);
    final demo = isWide && config.slug == null
        ? demoCatalog.first
        : findDemo(config.slug);
    final isMissing = demo == null && config.slug != null;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      body: switch (demo) {
        _ when isWide => _buildWideLayout(context, demo),
        null => _buildGallery(isMissing: isMissing),
        final demo => FocusTraversalGroup(
            child: DemoScreen(demo: demo, config: config),
          ),
      },
      bottomNavigationBar: isWide || demo == null
          ? null
          : FocusTraversalGroup(
              child: _DemoBar(
                hint: demo.hint,
                onControlsPressed: () => showDemoControls(
                  context,
                  config: currentConfig,
                  haptics: haptics,
                  onConfigChanged: onConfigChanged,
                ),
                onViewSource: () => _openLink(context, demo.sourceUrl),
              ),
            ),
    );
  }

  Widget _buildGallery({required bool isMissing}) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: _DemoList(
            notice: isMissing ? const _MissingDemo() : null,
            onDemoSelected: onDemoSelected,
          ),
        ),
      );

  Widget _buildWideLayout(BuildContext context, Demo? demo) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 240,
            child: FocusTraversalGroup(
              child: _DemoList(selected: demo, onDemoSelected: onDemoSelected),
            ),
          ),
          if (demo == null)
            const Expanded(child: Center(child: _MissingDemo()))
          else ...[
            Expanded(
              child: FocusTraversalGroup(
                child: DeviceFrame(
                  hint: demo.hint,
                  child: _buildFadingScreen(demo),
                ),
              ),
            ),
            SizedBox(
              width: 300,
              child: FocusTraversalGroup(
                child: SafeArea(
                  child: SingleChildScrollView(
                    primary: false,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 24,
                    ),
                    child: DemoControls(
                      // The start page shows the first demo. Naming it makes
                      // a copied link open the same screen on a phone.
                      config: config.withSlug(demo.slug),
                      haptics: haptics,
                      onConfigChanged: onConfigChanged,
                      onViewSource: () => _openLink(context, demo.sourceUrl),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      );

  // Flutter shortens the fade to almost nothing when the device asks for
  // reduced motion.
  Widget _buildFadingScreen(Demo demo) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        switchInCurve: const Cubic(0.05, 0.7, 0.1, 1),
        switchOutCurve: const Cubic(0.05, 0.7, 0.1, 1),
        child: DemoScreen(
          key: ValueKey(demo.slug),
          demo: demo,
          config: config,
        ),
      );
}

// Only the web build opens links, so elsewhere the user can copy the address.
void _openLink(BuildContext context, Uri url) {
  if (openLink(url)) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('$url'),
        action: SnackBarAction(
          label: 'Copy',
          onPressed: () =>
              unawaited(Clipboard.setData(ClipboardData(text: '$url'))),
        ),
      ),
    );
}

class _DemoList extends StatelessWidget {
  const _DemoList({this.selected, this.notice, required this.onDemoSelected});

  final Demo? selected;
  final Widget? notice;
  final ValueChanged<Demo> onDemoSelected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        // Leaves the primary scroll controller to the list in the demo.
        primary: false,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Introduction(),
            if (notice case final notice?) notice,
            for (final demo in demoCatalog)
              _DemoTile(
                demo: demo,
                isSelected: demo == selected,
                onTap: () => onDemoSelected(demo),
              ),
            const _Links(),
          ],
        ),
      ),
    );
  }
}

class _Introduction extends StatelessWidget {
  const _Introduction();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text('pullex', style: theme.textTheme.headlineMedium),
          ),
          const SizedBox(height: 8),
          Text(
            'Pull-to-refresh and load-more for any Flutter scroll view.',
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _DemoTile extends StatelessWidget {
  const _DemoTile({
    required this.demo,
    required this.isSelected,
    required this.onTap,
  });

  final Demo demo;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      title: Text(
        demo.title,
        style: isSelected ? const TextStyle(fontWeight: FontWeight.w700) : null,
      ),
      subtitle: Text(demo.hint),
      selected: isSelected,
      selectedColor: colors.onSecondaryContainer,
      selectedTileColor: colors.secondaryContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
      onTap: onTap,
    );
  }
}

class _MissingDemo extends StatelessWidget {
  const _MissingDemo();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Semantics(
          liveRegion: true,
          child: Text(
            "That demo doesn't exist.",
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      );
}

class _Links extends StatelessWidget {
  const _Links();

  static const Map<String, String> _urls = {
    'pub.dev': packageUrl,
    'GitHub': repositoryUrl,
    'Built by DriveCode': 'https://drivecode.ai',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (demoVersion.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Version $demoVersion',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
          Padding(
            // Lines the button labels up with the text of the rows.
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Wrap(
              children: [
                for (final MapEntry(key: label, value: url) in _urls.entries)
                  TextButton(
                    onPressed: () => _openLink(context, Uri.parse(url)),
                    child: Text(label),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Sits at the bottom, clear of the pull.
class _DemoBar extends StatelessWidget {
  const _DemoBar({
    required this.hint,
    required this.onControlsPressed,
    required this.onViewSource,
  });

  final String hint;
  final VoidCallback onControlsPressed;
  final VoidCallback onViewSource;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.only(left: 16, right: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    hint,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  key: const ValueKey('controls'),
                  tooltip: 'Controls',
                  icon: const Icon(Icons.tune),
                  onPressed: onControlsPressed,
                ),
                IconButton(
                  key: const ValueKey('view-source'),
                  tooltip: 'View source',
                  icon: const Icon(Icons.code),
                  onPressed: onViewSource,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
