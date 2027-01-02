import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Outlines the control with the keyboard focus, anywhere in [child].
///
/// The theme can only tint most focused controls, and a tint is hard to see.
/// The outline has two colors with a strong contrast between them, so it shows
/// on any background. It appears once the user presses a key that moves or uses
/// the focus, and goes away with the next click or tap.
class FocusRing extends StatefulWidget {
  /// Creates a focus ring for the controls in [child].
  const FocusRing({super.key, required this.child});

  /// The app.
  final Widget child;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  static final Set<LogicalKeyboardKey> _focusKeys = {
    LogicalKeyboardKey.tab,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.escape,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
  };

  final PlatformDispatcher _dispatcher =
      WidgetsBinding.instance.platformDispatcher;

  // The handler of the binding, which still has to get every action. The
  // binding has a listener for this only in Flutter versions after 3.27.
  SemanticsActionEventCallback? _performSemanticsAction;

  bool _isKeyboardInUse = false;
  _Outline? _outline;
  FocusNode? _outlinedNode;

  @override
  void initState() {
    super.initState();
    _performSemanticsAction = _dispatcher.onSemanticsActionEvent;
    _dispatcher.onSemanticsActionEvent = _handleSemanticsAction;
    HardwareKeyboard.instance.addHandler(_handleKey);
    WidgetsBinding.instance.addPostFrameCallback(_followFocus);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    _dispatcher.onSemanticsActionEvent = _performSemanticsAction;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final outline = _isKeyboardInUse ? _outline : null;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setKeyboardInUse(false),
      child: CustomPaint(
        foregroundPainter: outline == null
            ? null
            : _FocusRingPainter(
                outline: outline,
                outerColor: colors.onSurface,
                innerColor: colors.surface,
              ),
        child: widget.child,
      ),
    );
  }

  bool _handleKey(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    final isShortcut = keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed;
    if (event is! KeyUpEvent &&
        !isShortcut &&
        _focusKeys.contains(event.logicalKey)) {
      _setKeyboardInUse(true);
    }
    return false;
  }

  // The web engine holds back a press on a control. If it turns out to be a
  // quick click, the app gets these actions instead and no pointer event.
  void _handleSemanticsAction(SemanticsActionEvent event) {
    _performSemanticsAction?.call(event);
    if (event.type == SemanticsAction.tap) {
      _setKeyboardInUse(false);
    } else if (event.type == SemanticsAction.focus) {
      // The focus manager moves the focus in a microtask, too.
      scheduleMicrotask(_handleFocusAction);
    }
  }

  // The browser also gives the focus back to the same control when the user
  // returns from another window. That is not a click.
  void _handleFocusAction() {
    if (!mounted || FocusManager.instance.primaryFocus == _outlinedNode) return;
    _setKeyboardInUse(false);
  }

  void _setKeyboardInUse(bool isKeyboardInUse) {
    if (isKeyboardInUse == _isKeyboardInUse) return;
    setState(() => _isKeyboardInUse = isKeyboardInUse);
  }

  // Scrolling and transitions move a control without any notification, so its
  // place is checked after every frame. This does not ask for new frames.
  void _followFocus(Duration _) {
    if (!mounted) return;
    final outline = _isKeyboardInUse ? _findOutline() : null;
    if (outline != null) _outlinedNode = FocusManager.instance.primaryFocus;
    if (outline != _outline) setState(() => _outline = outline);
    WidgetsBinding.instance.addPostFrameCallback(_followFocus);
  }

  _Outline? _findOutline() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null || !focusContext.mounted) return null;
    // Every Material control handles its focus in an ink well, which knows the
    // shape. Focus elsewhere belongs to a page or a sheet, not to a control.
    final inkWell = focusContext.findAncestorWidgetOfExactType<InkWell>();
    final box = focusContext.findRenderObject();
    if (inkWell == null || box is! RenderBox || !box.hasSize) return null;

    final app = context.findRenderObject()! as RenderBox;
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(app),
      Offset.zero & box.size,
    );
    // A list keeps a focused row alive after it has scrolled far away, but the
    // row then has no place on the screen, and its coordinates are not numbers.
    if (!rect.isFinite) return null;

    return (
      rect: rect,
      clip: _findClip(box, app),
      shape: inkWell.customBorder ?? const RoundedRectangleBorder(),
    );
  }

  // The outline is above the app, where the edges of a list or of the phone
  // frame would not cut it off.
  Rect _findClip(RenderObject control, RenderBox app) {
    var clip = Offset.zero & app.size;
    var child = control;
    while (child != app) {
      final parent = child.parent!;
      final parentClip = parent.describeApproximatePaintClip(child);
      if (parentClip != null) {
        clip = clip.intersect(
          MatrixUtils.transformRect(parent.getTransformTo(app), parentClip),
        );
      }
      child = parent;
    }
    return clip;
  }
}

typedef _Outline = ({Rect rect, Rect clip, ShapeBorder shape});

class _FocusRingPainter extends CustomPainter {
  const _FocusRingPainter({
    required this.outline,
    required this.outerColor,
    required this.innerColor,
  });

  final _Outline outline;
  final Color outerColor;
  final Color innerColor;

  static const double _lineWidth = 2;

  @override
  void paint(Canvas canvas, Size size) {
    if (outline.clip.isEmpty) return;
    final path = outline.shape.getOuterPath(outline.rect);
    final paint = Paint()..style = PaintingStyle.stroke;
    // The clip hides the outer half of each stroke, so that the outline fits
    // into a control that touches the edge of the screen.
    canvas
      ..save()
      ..clipRect(outline.clip)
      ..clipPath(path)
      ..drawPath(
        path,
        paint
          ..color = innerColor
          ..strokeWidth = _lineWidth * 4,
      )
      ..drawPath(
        path,
        paint
          ..color = outerColor
          ..strokeWidth = _lineWidth * 2,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_FocusRingPainter oldDelegate) =>
      oldDelegate.outline != outline ||
      oldDelegate.outerColor != outerColor ||
      oldDelegate.innerColor != innerColor;
}
