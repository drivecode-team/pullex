import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// The indicator base classes are not exported by the barrel, but every public
// header and footer extends them, so they are the only type-safe way to find
// "the header" regardless of which header a test uses.
import 'package:pullex/src/internal/indicator_wrap.dart' as indicators;

/// Finds the [PullexRefresh] widgets in the tree.
Finder findRefresher() => find.byType(PullexRefresh);

/// Finds the main [Scrollable] of a refresher: the first [Scrollable] inside
/// [of] (defaults to [findRefresher]), so nested scrollables are skipped.
Finder refresherScrollable({Finder? of}) {
  return find
      .descendant(of: of ?? findRefresher(), matching: find.byType(Scrollable))
      .first;
}

/// Finds the header indicators inside [of] (defaults to [findRefresher]),
/// including while they are laid out above the viewport (offstage).
///
/// Matches `RefreshIndicator` subclasses, so it works for every built-in
/// header and for `CustomHeader` and `HeaderLinkProxy`. The finder is not
/// narrowed with `.first`, so `findsNothing` works; with nested refreshers
/// pass [of] and use `.first` for the outer one.
Finder findHeader({Finder? of}) {
  // The matching finder's own skipOffstage filters the result too, so both
  // finders must include offstage elements.
  return find.descendant(
    of: of ?? findRefresher(),
    matching: find.byWidgetPredicate(
      (Widget widget) => widget is indicators.RefreshIndicator,
      skipOffstage: false,
    ),
    skipOffstage: false,
  );
}

/// Finds the footer indicators inside [of], including while they are
/// offstage. Not narrowed with `.first`, like [findHeader].
Finder findFooter({Finder? of}) {
  return find.descendant(
    of: of ?? findRefresher(),
    matching: find.byWidgetPredicate(
      (Widget widget) => widget is indicators.LoadIndicator,
      skipOffstage: false,
    ),
    skipOffstage: false,
  );
}

/// The text the header currently shows, or `null` when it shows none.
///
/// Several [Text] widgets are joined with a single space.
String? headerText(WidgetTester tester, {Finder? of}) =>
    _textIn(findHeader(of: of).first);

/// The text the footer currently shows, or `null` when it shows none.
String? footerText(WidgetTester tester, {Finder? of}) =>
    _textIn(findFooter(of: of).first);

/// The global rect of the header's outermost box.
///
/// The indicator slivers do not report their paint offset to
/// `localToGlobal`, so this is where the box is laid out, which can differ
/// from where it is painted; prefer [visibleHeaderExtent] for visibility.
Rect headerRect(WidgetTester tester, {Finder? of}) =>
    tester.getRect(_firstBoxIn(findHeader(of: of).first));

/// The global rect of the footer's outermost box.
Rect footerRect(WidgetTester tester, {Finder? of}) =>
    tester.getRect(_firstBoxIn(findFooter(of: of).first));

/// How many logical pixels of the header are inside the viewport, measured
/// along the scroll axis. Zero when the header sliver paints nothing.
double visibleHeaderExtent(WidgetTester tester, {Finder? of}) {
  final Finder header = findHeader(of: of).first;
  if (!_paints(tester, header)) {
    return 0;
  }
  return _visibleExtent(tester, headerRect(tester, of: of), of);
}

/// How many logical pixels of the footer are inside the viewport, measured
/// along the scroll axis. Zero when the footer sliver paints nothing.
double visibleFooterExtent(WidgetTester tester, {Finder? of}) {
  final Finder footer = findFooter(of: of).first;
  if (!_paints(tester, footer)) {
    return 0;
  }
  return _visibleExtent(tester, footerRect(tester, of: of), of);
}

// The indicator slivers keep their box at the sliver origin even when their
// geometry is empty, so the box rect alone would report a collapsed header
// as visible.
bool _paints(WidgetTester tester, Finder indicator) {
  final RenderObject renderObject = tester.renderObject(indicator);
  if (renderObject is RenderSliver) {
    final SliverGeometry? geometry = renderObject.geometry;
    return geometry != null && geometry.visible;
  }
  return true;
}

double _visibleExtent(WidgetTester tester, Rect indicator, Finder? of) {
  final Finder scrollable = refresherScrollable(of: of);
  final Rect viewport = tester.getRect(scrollable);
  final Axis axis =
      axisDirectionToAxis(tester.widget<Scrollable>(scrollable).axisDirection);
  if (!indicator.overlaps(viewport)) {
    return 0;
  }
  final Rect visible = indicator.intersect(viewport);
  return math.max(0, axis == Axis.vertical ? visible.height : visible.width);
}

Finder _firstBoxIn(Finder indicator) {
  return find
      .descendant(
        of: indicator,
        matching: find.byElementPredicate(
          (Element element) =>
              element is RenderObjectElement &&
              element.renderObject is RenderBox,
          skipOffstage: false,
        ),
        skipOffstage: false,
      )
      .first;
}

String? _textIn(Finder indicator) {
  final List<String> texts = find
      .descendant(
        of: indicator,
        matching: find.byType(Text, skipOffstage: false),
        skipOffstage: false,
      )
      .evaluate()
      .map((Element element) {
        final Text text = element.widget as Text;
        return text.data ?? text.textSpan?.toPlainText() ?? '';
      })
      .where((String text) => text.isNotEmpty)
      .toList();
  return texts.isEmpty ? null : texts.join(' ');
}
