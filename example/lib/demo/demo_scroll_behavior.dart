import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Lets a mouse drag the lists, which Flutter does not do by default, and
/// shows a scrollbar on every desktop.
class DemoScrollBehavior extends MaterialScrollBehavior {
  /// Creates a scroll behavior.
  const DemoScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices =>
      {...super.dragDevices, PointerDeviceKind.mouse};

  // The scroll feel is a platform in the theme, a phone, but the scrollbar
  // belongs to the device that the demo runs on.
  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(platform: defaultTargetPlatform),
      child: Builder(
        builder: (context) => super.buildScrollbar(
          context,
          Theme(data: theme, child: child),
          details,
        ),
      ),
    );
  }
}
