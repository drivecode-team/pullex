import 'package:flutter/cupertino.dart'
    show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import 'semantics.dart';

/// How long node S keeps a result label (completed, failed, load failed, no
/// more data) before it clears it, unless a screen reader focuses it.
const Duration kStatusResultHold = Duration(milliseconds: 2000);

/// The longest node S keeps a result label while a screen reader focuses it,
/// counted from the moment the label was set.
const Duration kStatusFocusedHoldCap = Duration(milliseconds: 10000);

/// The sort key name both nodes of the refresher use, so the keys are
/// compared with each other only.
const String kPullexSortKeyName = 'pullex';

/// The status live region; fails when the tree has none.
///
/// Use it to assert on node S: a missing node S is the failure, not a label.
SemanticsNode requireStatusNode(WidgetTester tester) {
  final SemanticsNode? node = statusNode(tester);
  if (node == null) {
    fail('The tree has no status live region: the refresher must keep one '
        'node flagged as a live region from its first frame.');
  }
  return node;
}

/// The label of the status live region; fails when the tree has none.
String statusLabel(WidgetTester tester) => requireStatusNode(tester).label;

/// Pumps one frame at a time and returns the status label after each one.
///
/// Fails as soon as a frame has no status live region.
Future<List<String>> statusLabelsOverFrames(
  WidgetTester tester,
  int frames, {
  Duration step = Duration.zero,
}) async {
  final List<String> labels = <String>[];
  for (int frame = 0; frame < frames; frame++) {
    await tester.pump(step);
    labels.add(statusLabel(tester));
  }
  return labels;
}

/// Moves screen reader focus onto [node], the way the Android and iOS
/// embedders report it: through the semantics owner by node id.
///
/// Does nothing on a node that offers no such action, like the platform.
/// Does not pump.
void performAccessibilityFocus(WidgetTester tester, SemanticsNode node) {
  semanticsOwnerOf(tester)
      .performAction(node.id, SemanticsAction.didGainAccessibilityFocus);
}

/// Moves screen reader focus away from [node]; see
/// [performAccessibilityFocus]. Does not pump.
void performAccessibilityBlur(WidgetTester tester, SemanticsNode node) {
  semanticsOwnerOf(tester)
      .performAction(node.id, SemanticsAction.didLoseAccessibilityFocus);
}

/// Whether [node] reports screen reader focus changes to the framework.
bool hasFocusActions(SemanticsNode node) {
  final SemanticsData data = node.getSemanticsData();
  return data.hasAction(SemanticsAction.didGainAccessibilityFocus) ||
      data.hasAction(SemanticsAction.didLoseAccessibilityFocus);
}

/// Every node that reports screen reader focus changes.
List<SemanticsNode> nodesWithFocusActions(WidgetTester tester) =>
    <SemanticsNode>[
      for (final SemanticsNode node in allSemanticsNodes(tester))
        if (hasFocusActions(node)) node,
    ];

/// The nodes a screen reader moves through, in order.
List<SemanticsNode> screenReaderTraversal(WidgetTester tester) =>
    tester.semantics.simulatedAccessibilityTraversal().toList();

/// Whether [node] is one of the nodes a screen reader stops at.
bool isFocusStop(WidgetTester tester, SemanticsNode node) =>
    screenReaderTraversal(tester).contains(node);

/// Whether [node] carries an [OrdinalSortKey] named [kPullexSortKeyName].
bool hasPullexSortKey(SemanticsNode node) {
  final SemanticsSortKey? key = node.sortKey;
  return key is OrdinalSortKey && key.name == kPullexSortKeyName;
}

/// Whether [node] lies below [ancestor] in the semantics tree.
bool isInsideNode(SemanticsNode node, SemanticsNode ancestor) {
  for (SemanticsNode? parent = node.parent;
      parent != null;
      parent = parent.parent) {
    if (identical(parent, ancestor)) {
      return true;
    }
  }
  return false;
}

/// The rect of [node] in the coordinates of the root node.
Rect nodeRectInRoot(SemanticsNode node) {
  Rect rect = node.rect;
  for (SemanticsNode? current = node;
      current != null;
      current = current.parent) {
    final Matrix4? transform = current.transform;
    if (transform != null) {
      rect = MatrixUtils.transformRect(transform, rect);
    }
  }
  return rect;
}

/// Loads the English Material and Cupertino strings for any locale, so an
/// app can run in a language Flutter's defaults do not cover.
class AnyLocaleDelegate<T> extends LocalizationsDelegate<T> {
  /// Creates a delegate that loads with [load] for every locale.
  const AnyLocaleDelegate(this._load);

  final Future<T> Function(Locale locale) _load;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<T> load(Locale locale) => _load(locale);

  @override
  bool shouldReload(AnyLocaleDelegate<T> old) => false;
}

/// The Material and Cupertino delegates an app in any [Locale] needs.
const List<LocalizationsDelegate<Object?>> anyLocaleShellDelegates =
    <LocalizationsDelegate<Object?>>[
  AnyLocaleDelegate<MaterialLocalizations>(DefaultMaterialLocalizations.load),
  AnyLocaleDelegate<CupertinoLocalizations>(DefaultCupertinoLocalizations.load),
];

/// Pumps [body] as the home of a `MaterialApp` in [locale], with an ambient
/// [textDirection] and the given pullex [delegates] ahead of the Material
/// and Cupertino ones.
Future<void> pumpLocalizedApp(
  WidgetTester tester,
  Widget body, {
  Locale locale = const Locale('en'),
  TextDirection textDirection = TextDirection.ltr,
  List<LocalizationsDelegate<Object?>> delegates =
      const <LocalizationsDelegate<Object?>>[PullexLocalizations.delegate],
}) {
  return tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: <Locale>[locale],
      localizationsDelegates: <LocalizationsDelegate<Object?>>[
        ...delegates,
        ...anyLocaleShellDelegates,
      ],
      home: Scaffold(
        body: Directionality(textDirection: textDirection, child: body),
      ),
    ),
  );
}

/// A [PullexLocalizations] delegate that serves [strings] for every locale,
/// as an app's own translation does.
class FixedStringsDelegate extends LocalizationsDelegate<PullexLocalizations> {
  /// Creates a delegate that serves [strings].
  const FixedStringsDelegate(this.strings);

  /// The strings every locale gets.
  final RefreshString strings;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<PullexLocalizations> load(Locale locale) {
    final PullexLocalizations localizations = PullexLocalizations(locale);
    localizations.values[locale.languageCode] = strings;
    return SynchronousFuture<PullexLocalizations>(localizations);
  }

  @override
  bool shouldReload(FixedStringsDelegate old) =>
      !identical(old.strings, strings);
}
