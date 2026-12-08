import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

/// Checks the Android and iOS tap target, labeled tap target and text
/// contrast guidelines on the current frame.
Future<void> expectA11yGuidelines(WidgetTester tester) async {
  final SemanticsHandle handle = tester.ensureSemantics();
  try {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  } finally {
    handle.dispose();
  }
}

/// The messages announced since the last call, in order.
List<String> announcements(WidgetTester tester) {
  return tester
      .takeAnnouncements()
      .map((CapturedAccessibilityAnnouncement announcement) =>
          announcement.message)
      .toList();
}

/// The semantics owner of the test view.
///
/// Fails when semantics are off; call `tester.ensureSemantics()` first.
SemanticsOwner semanticsOwnerOf(WidgetTester tester) {
  for (final RenderView view in tester.binding.renderViews) {
    final SemanticsOwner? owner = view.owner?.semanticsOwner;
    if (owner != null) {
      return owner;
    }
  }
  fail('Semantics are off. Call tester.ensureSemantics() before reading the '
      'semantics tree.');
}

/// The root of the semantics tree of the test view.
SemanticsNode semanticsRootOf(WidgetTester tester) {
  final SemanticsNode? root = semanticsOwnerOf(tester).rootSemanticsNode;
  if (root == null) {
    fail('The semantics tree has no root yet. Pump a frame first.');
  }
  return root;
}

/// Every node of the semantics tree in paint order, the root first.
///
/// Nodes merged into an ancestor are left out: their label and actions are
/// part of that ancestor, which is what a screen reader sees.
List<SemanticsNode> allSemanticsNodes(WidgetTester tester) {
  final List<SemanticsNode> nodes = <SemanticsNode>[];
  void collect(SemanticsNode node) {
    nodes.add(node);
    node.visitChildren((SemanticsNode child) {
      if (!child.isMergedIntoParent) {
        collect(child);
      }
      return true;
    });
  }

  collect(semanticsRootOf(tester));
  return nodes;
}

/// The semantics node of the scroll view of the refresher inside [of]
/// (defaults to the first [PullexRefresh]).
///
/// The lookup starts at the [Viewport]: the first render object of a
/// [Scrollable] is the overscroll indicator on Android, which has no node of
/// its own, so a lookup from the [Scrollable] would return its parent.
SemanticsNode scrollViewNode(WidgetTester tester, {Finder? of}) {
  final Finder refresher = of ?? find.byType(PullexRefresh);
  if (refresher.evaluate().isEmpty) {
    fail('No refresher in the tree.');
  }
  final Finder viewport = find.descendant(
    of: refresher.first,
    matching: find.byType(Viewport),
  );
  if (viewport.evaluate().isEmpty) {
    fail('No Viewport inside the refresher.');
  }
  return tester.getSemantics(viewport.first);
}

/// The node that carries the screen reader refresh action: the parent of the
/// scroll view's node (see [scrollViewNode]).
///
/// Without the action this is whatever node encloses the scroll view, so
/// assert its properties rather than its existence.
SemanticsNode refreshActionNode(WidgetTester tester, {Finder? of}) {
  final SemanticsNode scrollView = scrollViewNode(tester, of: of);
  final SemanticsNode? parent = scrollView.parent;
  if (parent == null) {
    fail('The scroll view node #${scrollView.id} has no parent.');
  }
  return parent;
}

/// Every node flagged as a live region, in paint order.
List<SemanticsNode> liveRegionNodes(WidgetTester tester) {
  return <SemanticsNode>[
    for (final SemanticsNode node in allSemanticsNodes(tester))
      if (isLiveRegionNode(node)) node,
  ];
}

/// Whether [node] is flagged as a live region.
///
/// The refresher's status live region repeats the status text of the header
/// or footer, so checks that count an indicator's label over the whole tree
/// skip it.
bool isLiveRegionNode(SemanticsNode node) =>
    semanticsWith(isLiveRegion: true).matches(node, <Object?, Object?>{});

/// The status live region, or `null` when the tree has none.
///
/// Fails when the tree has more than one live region, because a second one
/// would make the status ambiguous; use [liveRegionNodes] for such trees.
SemanticsNode? statusNode(WidgetTester tester) {
  final List<SemanticsNode> nodes = liveRegionNodes(tester);
  if (nodes.length > 1) {
    fail('Expected at most one live region, found ${nodes.length}: '
        '${nodes.map((SemanticsNode node) => '#${node.id} '
            '"${node.label}"').join(', ')}.');
  }
  return nodes.isEmpty ? null : nodes.single;
}

/// Matches a semantics node on the named properties only; every property
/// left `null` is ignored.
///
/// A thin layer over `containsSemantics` that exposes the properties the
/// refresher's semantics are specified by, and the only place the tests call
/// it. [customActions] lists the labels
/// of the node's custom actions in any order and must match exactly, so an
/// empty list asserts that the node offers none.
Matcher semanticsWith({
  String? label,
  bool? isButton,
  bool? isHeader,
  bool? isHidden,
  bool? isLiveRegion,
  bool? hasImplicitScrolling,
  bool? hasTapAction,
  bool? hasLongPressAction,
  List<String>? customActions,
}) {
  // The replacement, isSemantics, needs Flutter 3.41; the package supports
  // Flutter 3.27.
  // ignore: deprecated_member_use
  return containsSemantics(
    label: label,
    isButton: isButton,
    isHeader: isHeader,
    isHidden: isHidden,
    isLiveRegion: isLiveRegion,
    hasImplicitScrolling: hasImplicitScrolling,
    hasTapAction: hasTapAction,
    hasLongPressAction: hasLongPressAction,
    customActions: customActions
        ?.map((String label) => CustomSemanticsAction(label: label))
        .toList(),
  );
}

/// The labels of the custom actions [node] offers, sorted.
List<String> customActionLabels(SemanticsNode node) {
  final List<int> ids =
      node.getSemanticsData().customSemanticsActionIds ?? const <int>[];
  return <String>[
    for (final int id in ids) CustomSemanticsAction.getAction(id)?.label ?? '?',
  ]..sort();
}

/// Performs the custom action labelled [label] on [node] the way a screen
/// reader does, through the semantics owner by node id.
///
/// Fails when [node] does not offer the action, unless [requireOffered] is
/// `false`: then it replays an action from a stale menu, which a screen
/// reader can still send after the node dropped it. Does not pump.
void performCustomAction(
  WidgetTester tester,
  SemanticsNode node,
  String label, {
  bool requireOffered = true,
}) {
  if (requireOffered && !customActionLabels(node).contains(label)) {
    fail('Node #${node.id} "${node.label}" does not offer the custom action '
        '"$label"; it offers ${customActionLabels(node)}.');
  }
  semanticsOwnerOf(tester).performAction(
    node.id,
    SemanticsAction.customAction,
    CustomSemanticsAction.getIdentifier(CustomSemanticsAction(label: label)),
  );
}

/// Performs a semantics tap on [node] (a screen reader double tap), through
/// the semantics owner by node id.
///
/// Fails when [node] has no tap action, unless [requireOffered] is `false`.
/// Does not pump.
void performTap(
  WidgetTester tester,
  SemanticsNode node, {
  bool requireOffered = true,
}) {
  if (requireOffered &&
      !node.getSemanticsData().hasAction(SemanticsAction.tap)) {
    fail('Node #${node.id} "${node.label}" has no tap action.');
  }
  semanticsOwnerOf(tester).performAction(node.id, SemanticsAction.tap);
}

/// Records the label of the status live region (see [statusNode]) after
/// every semantics update, keeping only changes.
///
/// A screen reader hears a live region when its label changes between two
/// updates sent to the platform, so [labels] is what it would announce
/// (empty labels are silent). A label that changes and changes back within
/// one frame never reaches the platform and is not recorded. `null` means the
/// tree had no live region.
class StatusLabelJournal {
  StatusLabelJournal._(this._tester, this._owner);

  /// Starts recording on the current semantics owner with the current label
  /// as the first entry, and stops in teardown.
  ///
  /// Semantics must be on for the whole recording.
  static StatusLabelJournal attach(WidgetTester tester) {
    final StatusLabelJournal journal =
        StatusLabelJournal._(tester, semanticsOwnerOf(tester));
    journal._record();
    journal._owner.addListener(journal._onUpdate);
    addTearDown(journal.detach);
    return journal;
  }

  final WidgetTester _tester;
  final SemanticsOwner _owner;
  final List<String?> _labels = <String?>[];
  int _updates = 0;

  /// The status label at attach time followed by every changed label, in
  /// order.
  List<String?> get labels => List<String?>.unmodifiable(_labels);

  /// The non-empty labels in [labels]: what a screen reader announces.
  List<String> get spoken => <String>[
        for (final String? label in _labels)
          if (label != null && label.isNotEmpty) label,
      ];

  /// How many semantics updates were sent since [attach].
  int get updates => _updates;

  /// Stops recording. Safe to call more than once.
  void detach() => _owner.removeListener(_onUpdate);

  void _onUpdate() {
    _updates++;
    _record();
  }

  void _record() {
    final String? label = statusNode(_tester)?.label;
    if (_labels.isEmpty || _labels.last != label) {
      _labels.add(label);
    }
  }
}

/// A stable text skeleton of the semantics subtree rooted at the node of
/// [finder], for snapshot comparisons across Flutter versions.
///
/// Each node is one line, indented two spaces per depth:
/// `"label" [flags] {actions} custom(labels) @left,top widthxheight`. Only
/// the flags button, header, hidden, liveRegion and implicitScrolling and the
/// actions tap, longPress and the four scrolls are listed, so flags and
/// actions that newer Flutter versions add (focus, scrollToOffset) don't
/// change it. Rects are in the coordinate space of the subtree root, rounded
/// to whole logical pixels. Node ids, hints, values and text direction are
/// left out, unlike `toStringDeep`, whose format differs between versions.
String normalizedSemanticsSkeleton(WidgetTester tester, Finder finder) {
  final SemanticsNode root = tester.getSemantics(finder);
  final StringBuffer buffer = StringBuffer();
  void write(SemanticsNode node, Matrix4 toRoot, int depth) {
    buffer
      ..write('  ' * depth)
      ..writeln(
          _skeletonLine(node, MatrixUtils.transformRect(toRoot, node.rect)));
    node.visitChildren((SemanticsNode child) {
      if (!child.isMergedIntoParent) {
        final Matrix4? transform = child.transform;
        write(
          child,
          transform == null ? toRoot : toRoot.multiplied(transform),
          depth + 1,
        );
      }
      return true;
    });
  }

  write(root, Matrix4.identity(), 0);
  return buffer.toString();
}

// Matchers instead of SemanticsData.hasFlag, which is deprecated on newer
// Flutter versions while its replacement is missing on the 3.27 floor.
final Map<String, Matcher> _skeletonFlags = <String, Matcher>{
  'button': semanticsWith(isButton: true),
  'header': semanticsWith(isHeader: true),
  'hidden': semanticsWith(isHidden: true),
  'liveRegion': semanticsWith(isLiveRegion: true),
  'implicitScrolling': semanticsWith(hasImplicitScrolling: true),
};

const Map<String, SemanticsAction> _skeletonActions = <String, SemanticsAction>{
  'tap': SemanticsAction.tap,
  'longPress': SemanticsAction.longPress,
  'scrollUp': SemanticsAction.scrollUp,
  'scrollDown': SemanticsAction.scrollDown,
  'scrollLeft': SemanticsAction.scrollLeft,
  'scrollRight': SemanticsAction.scrollRight,
};

String _skeletonLine(SemanticsNode node, Rect rect) {
  final SemanticsData data = node.getSemanticsData();
  final List<String> flags = <String>[
    for (final MapEntry<String, Matcher> flag in _skeletonFlags.entries)
      if (flag.value.matches(node, <Object?, Object?>{})) flag.key,
  ];
  final List<String> actions = <String>[
    for (final MapEntry<String, SemanticsAction> action
        in _skeletonActions.entries)
      if (data.hasAction(action.value)) action.key,
  ];
  final List<String> custom = customActionLabels(node);
  final String label = data.label.replaceAll('\n', r'\n');
  return <String>[
    '"$label"',
    if (flags.isNotEmpty) '[${flags.join(', ')}]',
    if (actions.isNotEmpty) '{${actions.join(', ')}}',
    if (custom.isNotEmpty) 'custom(${custom.join(', ')})',
    '@${rect.left.round()},${rect.top.round()} '
        '${rect.width.round()}x${rect.height.round()}',
  ].join(' ');
}
