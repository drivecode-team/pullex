import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Outlines the control with the keyboard focus, anywhere in [child].
///
/// The theme can only tint most focused controls, and a tint is hard to see.
/// The outline has two colors with a strong contrast between them, so it shows
/// on any background. It goes away once the user turns to the mouse or touch.
class FocusRing extends StatefulWidget {
  /// Creates a focus ring for the controls in [child].
  const FocusRing({super.key, required this.child});

  /// The app.
  final Widget child;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  bool _isPointerInUse = false;
  _Outline? _outline;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKey);
    WidgetsBinding.instance.addPostFrameCallback(_followFocus);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final outline = _isPointerInUse ? null : _outline;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPointerInUse(true),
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
    _setPointerInUse(false);
    return false;
  }

  void _setPointerInUse(bool isPointerInUse) {
    if (isPointerInUse == _isPointerInUse) return;
    setState(() => _isPointerInUse = isPointerInUse);
  }

  // Scrolling and transitions move a control without any notification, so its
  // place is checked after every frame. This does not ask for new frames.
  void _followFocus(Duration _) {
    if (!mounted) return;
    final outline = _isPointerInUse ? null : _findOutline();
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
    return (
      rect: MatrixUtils.transformRect(
        box.getTransformTo(app),
        Offset.zero & box.size,
      ),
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
