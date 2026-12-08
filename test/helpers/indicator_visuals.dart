import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart' show CircularProgressIndicator;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import 'pump_refresher.dart';
import 'pump_until.dart';

/// Fake time after which the status cross-fade of `BaseHeader` and
/// `BaseFooter` (200 ms in, 100 ms out) has ended.
const Duration kStatusFadeSettle = Duration(milliseconds: 300);

/// Puts the header of [harness] into [status] without a gesture and pumps
/// until any status cross-fade has ended.
///
/// `completed` and `failed` go through `refreshing`, as a real refresh does,
/// and leave a timer that [returnHeaderToIdle] drains.
Future<void> showHeaderStatus(
  RefreshHarness harness,
  RefreshStatus status,
) async {
  final RefreshController controller = harness.controller;
  if (status == RefreshStatus.completed || status == RefreshStatus.failed) {
    controller.headerMode!.value = RefreshStatus.refreshing;
    await harness.tester.pump();
    if (status == RefreshStatus.completed) {
      controller.refreshCompleted();
    } else {
      controller.refreshFailed();
    }
  } else {
    controller.headerMode!.value = status;
  }
  await harness.tester.pump();
  await harness.tester.pump(kStatusFadeSettle);
  expect(harness.headerStatus, status, reason: harness.describe());
}

/// Ends whatever [showHeaderStatus] started and pumps until the header is
/// `idle`.
Future<void> returnHeaderToIdle(RefreshHarness harness) async {
  final RefreshController controller = harness.controller;
  final RefreshStatus? status = controller.headerStatus;
  if (status == RefreshStatus.refreshing) {
    controller.refreshCompleted();
  } else if (status == RefreshStatus.canRefresh ||
      status == RefreshStatus.canTwoLevel) {
    controller.headerMode!.value = RefreshStatus.idle;
  }
  await pumpUntil(
    harness.tester,
    () => harness.headerStatus == RefreshStatus.idle,
    harness: harness,
  );
  await harness.tester.pump(kStatusFadeSettle);
}

/// Puts the footer of [harness] into [status] without a gesture and pumps
/// until any status cross-fade has ended.
Future<void> showFooterStatus(
  RefreshHarness harness,
  LoadStatus status,
) async {
  harness.controller.footerMode!.value = status;
  await harness.tester.pump();
  await harness.tester.pump(kStatusFadeSettle);
  expect(harness.footerStatus, status, reason: harness.describe());
}

/// Puts the footer of [harness] back to `idle` and lets it settle.
Future<void> returnFooterToIdle(RefreshHarness harness) async {
  harness.controller.footerMode!.value = LoadStatus.idle;
  await pumpFor(harness.tester, const Duration(seconds: 1));
}

/// Finds the [Text] widgets inside [indicator], including offstage ones.
Finder textsIn(Finder indicator) {
  return find.descendant(
    of: indicator,
    matching: find.byType(Text, skipOffstage: false),
    skipOffstage: false,
  );
}

/// Finds the [Text] inside [indicator] that shows exactly [data].
Finder textIn(Finder indicator, String data) {
  return find.descendant(
    of: indicator,
    matching: find.text(data, skipOffstage: false),
    skipOffstage: false,
  );
}

/// Finds the [Icon] widgets inside [indicator], including offstage ones.
Finder iconsIn(Finder indicator) {
  return find.descendant(
    of: indicator,
    matching: find.byType(Icon, skipOffstage: false),
    skipOffstage: false,
  );
}

/// Finds the icon of the current status inside [indicator]: an [Icon] or the
/// default platform spinner.
Finder statusIconIn(Finder indicator) {
  return find.descendant(
    of: indicator,
    matching: find.byWidgetPredicate(
      (Widget widget) =>
          widget is Icon ||
          widget is CircularProgressIndicator ||
          widget is CupertinoActivityIndicator,
      skipOffstage: false,
    ),
    skipOffstage: false,
  );
}

/// The strings of every [Text] inside [indicator], in tree order.
List<String> textDataIn(Finder indicator) {
  return textsIn(indicator)
      .evaluate()
      .map((Element element) => (element.widget as Text).data ?? '')
      .toList();
}

/// The paragraph that paints the single [Text] or [Icon] found by [finder].
RenderParagraph paragraphOf(WidgetTester tester, Finder finder) {
  final Finder paragraph = find.descendant(
    of: finder,
    matching: find.byType(RichText, skipOffstage: false),
    skipOffstage: false,
  );
  expect(paragraph, findsOneWidget, reason: 'one paragraph in $finder');
  return tester.renderObject<RenderParagraph>(paragraph);
}

/// The color the single [Text] or [Icon] found by [finder] is painted with,
/// after the ambient [DefaultTextStyle] and [IconTheme] are applied.
///
/// A paragraph without a color paints black.
Color paintedColorOf(WidgetTester tester, Finder finder) {
  return paragraphOf(tester, finder).text.style?.color ??
      const Color(0xFF000000);
}

/// The background the harness paints behind the refresher.
Color refresherBackground(WidgetTester tester) {
  final Finder box = find.descendant(
    of: find.byKey(refresherBoundaryKey),
    matching: find.byType(ColoredBox),
  );
  return tester.widget<ColoredBox>(box.first).color;
}

/// The product of every [FadeTransition] and [Opacity] between the widget
/// found by [finder] and the [within] ancestor, which is not included.
double opacityWithin(Finder finder, Finder within) {
  final Element stop = within.evaluate().first;
  double opacity = 1;
  finder.evaluate().single.visitAncestorElements((Element ancestor) {
    if (ancestor == stop) {
      return false;
    }
    final Widget widget = ancestor.widget;
    if (widget is FadeTransition) {
      opacity *= widget.opacity.value;
    } else if (widget is Opacity) {
      opacity *= widget.opacity;
    }
    return true;
  });
  return opacity;
}

/// The painted font size of the single [Text] found by [finder] in logical
/// pixels: its scaled font size times the scale of its ancestors' paint
/// transforms.
double effectiveFontSize(WidgetTester tester, Finder finder) {
  final RenderParagraph paragraph = paragraphOf(tester, finder);
  final double fontSize = paragraph.text.style?.fontSize ?? 14;
  final double scaledFontSize = paragraph.textScaler.scale(fontSize);
  final Rect painted = tester.getRect(finder);
  return scaledFontSize * painted.height / paragraph.size.height;
}

/// The global horizontal center of the glyphs on each line of the single
/// [Text] found by [finder], from the first line to the last.
///
/// Whitespace is left out, so a space that ends a wrapped line does not
/// shift the center of that line.
List<double> lineCentersOf(WidgetTester tester, Finder finder) {
  final RenderParagraph paragraph = paragraphOf(tester, finder);
  final String text = paragraph.text.toPlainText();
  final Map<double, Rect> lines = <double, Rect>{};
  for (int index = 0; index < text.length; index++) {
    if (text[index].trim().isEmpty) {
      continue;
    }
    final List<TextBox> boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: index, extentOffset: index + 1),
    );
    for (final TextBox box in boxes) {
      final double line = box.top.roundToDouble();
      final Rect glyph = box.toRect();
      lines[line] = lines[line]?.expandToInclude(glyph) ?? glyph;
    }
  }
  final Matrix4 toGlobal = paragraph.getTransformTo(null);
  final List<double> tops = lines.keys.toList()..sort();
  return <double>[
    for (final double top in tops)
      MatrixUtils.transformPoint(toGlobal, lines[top]!.center).dx,
  ];
}
