import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump_refresher.dart';

/// The global rect of the semantics node that [finder] belongs to.
///
/// Semantics rects are built from `applyPaintTransform`, the same transforms
/// `localToGlobal` uses, so this is where assistive technology draws the
/// focus outline. Requires an active semantics handle.
Rect globalSemanticsRect(WidgetTester tester, Finder finder) {
  SemanticsNode? node = tester.getSemantics(finder);
  Rect rect = node.rect;
  while (node != null) {
    final Matrix4? transform = node.transform;
    if (transform != null) {
      rect = MatrixUtils.transformRect(transform, rect);
    }
    node = node.parent;
  }
  final double devicePixelRatio = tester.view.devicePixelRatio;
  return Rect.fromLTRB(
    rect.left / devicePixelRatio,
    rect.top / devicePixelRatio,
    rect.right / devicePixelRatio,
    rect.bottom / devicePixelRatio,
  );
}

/// The global bounding rect of the pixels painted in exactly [color] inside
/// the refresher pumped by `pumpRefresher`, or `null` when there are none.
///
/// This reads the rendered frame, so it reports where something is painted
/// even when a render object's paint offset and paint transform disagree.
/// Pick a [color] nothing else in the refresher paints.
Future<Rect?> paintedRectOfColor(WidgetTester tester, Color color) async {
  final Finder boundary = find.byKey(refresherBoundaryKey);
  final Offset origin = tester.getTopLeft(boundary);
  final Element element = boundary.evaluate().single;
  final _PixelBounds? bounds = await tester.runAsync<_PixelBounds?>(() async {
    final ui.Image image = await captureImage(element);
    try {
      final ByteData? bytes =
          await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bytes == null) {
        return null;
      }
      return _PixelBounds.of(bytes, image.width, image.height, color);
    } finally {
      image.dispose();
    }
  });
  if (bounds == null) {
    return null;
  }
  final double devicePixelRatio = tester.view.devicePixelRatio;
  return Rect.fromLTRB(
    origin.dx + bounds.left / devicePixelRatio,
    origin.dy + bounds.top / devicePixelRatio,
    origin.dx + (bounds.right + 1) / devicePixelRatio,
    origin.dy + (bounds.bottom + 1) / devicePixelRatio,
  );
}

class _PixelBounds {
  _PixelBounds(this.left, this.top, this.right, this.bottom);

  final int left;
  final int top;
  final int right;
  final int bottom;

  static _PixelBounds? of(ByteData bytes, int width, int height, Color color) {
    final int red = (color.r * 255).round();
    final int green = (color.g * 255).round();
    final int blue = (color.b * 255).round();
    int left = width;
    int top = height;
    int right = -1;
    int bottom = -1;
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final int index = (y * width + x) * 4;
        if (bytes.getUint8(index) == red &&
            bytes.getUint8(index + 1) == green &&
            bytes.getUint8(index + 2) == blue &&
            bytes.getUint8(index + 3) == 0xFF) {
          if (x < left) left = x;
          if (x > right) right = x;
          if (y < top) top = y;
          if (y > bottom) bottom = y;
        }
      }
    }
    if (right < 0) {
      return null;
    }
    return _PixelBounds(left, top, right, bottom);
  }
}
