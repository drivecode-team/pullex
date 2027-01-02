import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pullex_example/demo/demo_catalog.dart';
import 'package:pullex_example/demo/demo_config.dart';
import 'package:pullex_example/demo/device_language.dart';
import 'package:pullex_example/demo/haptics_settings.dart';

/// Opens [DemoControls] in a bottom sheet that leaves the top of the demo
/// screen in view.
///
/// The sheet follows [config], which can change while it is open: the browser
/// can go to another address.
Future<void> showDemoControls(
  BuildContext context, {
  required ValueListenable<DemoConfig> config,
  required ValueNotifier<HapticsSettings> haptics,
  required ValueChanged<DemoConfig> onConfigChanged,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      // The default scrim would hide what a setting changes.
      barrierColor: Colors.black.withValues(alpha: 0.12),
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: MediaQuery.sizeOf(context).height * 0.6,
      ),
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 24),
          child: ValueListenableBuilder(
            valueListenable: config,
            builder: (context, config, _) => DemoControls(
              config: config,
              haptics: haptics,
              showHaptics: true,
              onConfigChanged: onConfigChanged,
            ),
          ),
        ),
      ),
    );

/// The settings of the demo screen and the actions for what it shows.
///
/// A setting that is not in [config] shows the value the device gives it.
class DemoControls extends StatelessWidget {
  /// Creates the controls.
  const DemoControls({
    super.key,
    required this.config,
    required this.haptics,
    required this.onConfigChanged,
    this.showHaptics = false,
    this.onViewSource,
  });

  /// The demo and the settings that are shown now.
  final DemoConfig config;

  /// Called with the new config when the user changes a setting.
  final ValueChanged<DemoConfig> onConfigChanged;

  /// The state of the haptics switches, which Reset turns off.
  final ValueNotifier<HapticsSettings> haptics;

  /// Whether to show the haptics switches.
  final bool showHaptics;

  /// Called when the user asks for the source of the screen, or null to leave
  /// the button out.
  final VoidCallback? onViewSource;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Setting(
          title: 'Theme',
          parameter: 'theme',
          options: const {
            'light': ('Light', Brightness.light),
            'dark': ('Dark', Brightness.dark),
          },
          current: config.theme ?? MediaQuery.platformBrightnessOf(context),
          onSelected: (theme) => onConfigChanged(config.copyWith(theme: theme)),
        ),
        _Setting(
          title: 'Direction',
          parameter: 'dir',
          options: const {
            'ltr': ('Left to right', TextDirection.ltr),
            'rtl': ('Right to left', TextDirection.rtl),
          },
          current: config.direction ?? deviceTextDirection,
          onSelected: (direction) =>
              onConfigChanged(config.copyWith(direction: direction)),
        ),
        _Setting(
          title: 'Text size',
          parameter: 'textScale',
          options: const {
            '1': ('100%', 1.0),
            '1.5': ('150%', 1.5),
            '2': ('200%', 2.0),
          },
          current:
              config.textScale ?? MediaQuery.textScalerOf(context).scale(1),
          onSelected: (textScale) =>
              onConfigChanged(config.copyWith(textScale: textScale)),
        ),
        _Setting(
          title: 'Scroll feel',
          parameter: 'platform',
          options: const {
            'ios': ('iOS bounce', TargetPlatform.iOS),
            'android': ('Android clamp', TargetPlatform.android),
          },
          current: config.scrollPlatform,
          onSelected: (platform) =>
              onConfigChanged(config.copyWith(platform: platform)),
        ),
        Wrap(
          spacing: 8,
          children: [
            _CopyLinkButton(
              // A new address makes the "Link copied" label outdated.
              key: ValueKey(config),
              url: '$demoUrl#${config.toUri()}',
            ),
            // Moves to the next line as one, so that Reset is never left alone
            // there.
            Wrap(
              spacing: 8,
              children: [
                if (onViewSource case final onViewSource?)
                  TextButton.icon(
                    key: const ValueKey('view-source'),
                    icon: const Icon(Icons.code),
                    label: const Text('View source'),
                    onPressed: onViewSource,
                  ),
                TextButton.icon(
                  key: const ValueKey('reset'),
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Reset'),
                  onPressed: _reset,
                ),
              ],
            ),
          ],
        ),
        if (showHaptics) _HapticsSwitches(haptics: haptics),
      ],
    );
  }

  void _reset() {
    haptics.value = defaultHaptics;
    onConfigChanged(DemoConfig(slug: config.slug));
  }
}

class _Setting<T> extends StatelessWidget {
  const _Setting({
    required this.title,
    required this.parameter,
    required this.options,
    required this.current,
    required this.onSelected,
  });

  final String title;

  /// The name of the setting in the address of the app.
  final String parameter;

  /// The label and the value of every option, by its name in the address.
  final Map<String, (String, T)> options;

  /// The value in effect, which no option has to match.
  final T current;

  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: title,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Text(title, style: theme.textTheme.titleSmall),
            ),
            // Chips move to the next line when large text makes them wider.
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final MapEntry(key: name, value: (label, value))
                    in options.entries)
                  MergeSemantics(
                    child: Semantics(
                      inMutuallyExclusiveGroup: true,
                      child: ChoiceChip(
                        key: ValueKey('$parameter=$name'),
                        label: Text(label),
                        selected: value == current,
                        // Tapping the value of the device keeps it from
                        // changing with the device.
                        onSelected: (_) => onSelected(value),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HapticsSwitches extends StatelessWidget {
  const _HapticsSwitches({required this.haptics});

  final ValueNotifier<HapticsSettings> haptics;

  // Leaves room for the outline of the keyboard focus.
  static const EdgeInsets _rowPadding = EdgeInsets.symmetric(horizontal: 8);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: haptics,
        builder: (context, settings, _) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: _rowPadding,
                title: const Text('Refresh haptics'),
                value: settings.refresh,
                onChanged: (value) => haptics.value =
                    (refresh: value, loadMore: settings.loadMore),
              ),
              SwitchListTile(
                contentPadding: _rowPadding,
                title: const Text('Load-more haptics'),
                value: settings.loadMore,
                onChanged: (value) => haptics.value =
                    (refresh: settings.refresh, loadMore: value),
              ),
            ],
          ),
        ),
      );
}

class _CopyLinkButton extends StatefulWidget {
  const _CopyLinkButton({super.key, required this.url});

  final String url;

  @override
  State<_CopyLinkButton> createState() => _CopyLinkButtonState();
}

class _CopyLinkButtonState extends State<_CopyLinkButton> {
  bool _isCopied = false;

  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
        key: const ValueKey('copy-link'),
        icon: Icon(_isCopied ? Icons.check : Icons.link),
        // A live region around the button would be a node of its own, without
        // the label to announce.
        label: Semantics(
          liveRegion: _isCopied,
          child: Text(_isCopied ? 'Link copied' : 'Copy link'),
        ),
        onPressed: _copy,
      );

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.url));
    if (mounted) setState(() => _isCopied = true);
  }
}
