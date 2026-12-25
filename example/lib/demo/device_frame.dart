import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

/// A plain phone frame around a demo screen, with a hint below it.
///
/// The frame is never scaled: in a low window the screen gets shorter, the
/// hint goes away first, and below 560 pixels the bezel does too.
class DeviceFrame extends StatelessWidget {
  /// Creates a frame around [child].
  const DeviceFrame({super.key, required this.hint, required this.child});

  /// One line that says what to try.
  final String hint;

  /// The screen in the frame.
  final Widget child;

  static const Size _screenSize = Size(390, 844);
  static const double _bezelWidth = 8;
  static const double _hintGap = 12;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hintStyle = theme.textTheme.bodyMedium!
        .copyWith(color: theme.colorScheme.onSurfaceVariant);
    final hintHeight = _hintGap +
        MediaQuery.textScalerOf(context).scale(hintStyle.fontSize!) *
            hintStyle.height!;

    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final hasBezel = height >= 560;
        final bezelWidth = hasBezel ? _bezelWidth : 0.0;
        final screenSize = Size(
          _screenSize.width,
          hasBezel ? math.min(_screenSize.height, height - 48) : height,
        );
        final freeHeight = height - screenSize.height - 2 * bezelWidth;

        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Bezel(
              width: bezelWidth,
              child: SizedBox.fromSize(
                size: screenSize,
                child: _buildScreen(context, screenSize),
              ),
            ),
            if (freeHeight >= hintHeight + 16) ...[
              const SizedBox(height: _hintGap),
              Text(
                hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: hintStyle,
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildScreen(BuildContext context, Size size) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          size: size,
          padding: EdgeInsets.zero,
          viewPadding: EdgeInsets.zero,
          viewInsets: EdgeInsets.zero,
        ),
        child: ScrollConfiguration(
          behavior: _GrabScrollBehavior(
            ScrollConfiguration.of(context).dragDevices,
          ),
          child: ListTileTheme.merge(
            // A row that cannot be tapped shows the hand of the list below it.
            mouseCursor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? MouseCursor.defer
                  : SystemMouseCursors.click,
            ),
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              label: 'Demo screen',
              child: child,
            ),
          ),
        ),
      );
}

class _Bezel extends StatelessWidget {
  const _Bezel({required this.width, required this.child});

  /// The width of the bezel, or zero to show only the child.
  final double width;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isVisible = width > 0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.inverseSurface,
        borderRadius: BorderRadius.circular(isVisible ? 40 : 0),
        boxShadow: [
          if (isVisible)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              offset: const Offset(0, 8),
              blurRadius: 32,
            ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(width),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(isVisible ? 32 : 0),
          // Keeps the bezel from showing through while two screens cross-fade.
          child: ColoredBox(color: colors.surface, child: child),
        ),
      ),
    );
  }
}

// Shows that the mouse can drag the lists, but not what surrounds them.
class _GrabScrollBehavior extends MaterialScrollBehavior {
  const _GrabScrollBehavior(this.dragDevices);

  @override
  final Set<PointerDeviceKind> dragDevices;

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      super.buildScrollbar(context, _GrabCursor(child: child), details);
}

class _GrabCursor extends StatefulWidget {
  const _GrabCursor({required this.child});

  final Widget child;

  @override
  State<_GrabCursor> createState() => _GrabCursorState();
}

class _GrabCursorState extends State<_GrabCursor> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor:
            _isPressed ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
        child: Listener(
          onPointerDown: (_) => _setPressed(true),
          onPointerUp: (_) => _setPressed(false),
          onPointerCancel: (_) => _setPressed(false),
          child: widget.child,
        ),
      );

  // A press that started here still ends here after the browser has switched
  // to another demo.
  void _setPressed(bool isPressed) {
    if (mounted) setState(() => _isPressed = isPressed);
  }
}
