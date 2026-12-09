import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex/src/internal/indicator_wrap.dart';

import '../helpers/helpers.dart';

// IndicatorStateMixin.refresher was a field that custom header states read,
// assigned and overrode. It now reads the current PullexRefresh, and every
// 1.0 use of it keeps working.

class _ReadingHeader extends RefreshIndicator {
  const _ReadingHeader() : super(height: 60);

  @override
  State<StatefulWidget> createState() => _ReadingHeaderState();
}

class _ReadingHeaderState extends RefreshIndicatorState<_ReadingHeader> {
  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    return const SizedBox(height: 60);
  }
}

class _FieldHeader extends RefreshIndicator {
  const _FieldHeader() : super(height: 60);

  @override
  State<StatefulWidget> createState() => _FieldHeaderState();
}

class _FieldHeaderState extends RefreshIndicatorState<_FieldHeader> {
  // ignore: overridden_fields, the 1.0 pattern this test keeps working.
  @override
  PullexRefresh? refresher;

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    return const SizedBox(height: 60);
  }
}

class _SetterHeader extends RefreshIndicator {
  const _SetterHeader() : super(height: 60);

  @override
  State<StatefulWidget> createState() => _SetterHeaderState();
}

class _SetterHeaderState extends RefreshIndicatorState<_SetterHeader> {
  final List<PullexRefresh?> assigned = <PullexRefresh?>[];

  @override
  set refresher(PullexRefresh? value) {
    assigned.add(value);
    super.refresher = value;
  }

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    return const SizedBox(height: 60);
  }
}

PullexRefresh currentRefresher(WidgetTester tester) {
  return tester.widget<PullexRefresh>(findRefresher());
}

void main() {
  testWidgets(
    'refresher read from a custom state returns the PullexRefresh of the '
    'latest build',
    (WidgetTester tester) async {
      final RefreshHarness harness =
          await pumpRefresher(tester, header: const _ReadingHeader());
      final _ReadingHeaderState state = tester.state<_ReadingHeaderState>(
          find.byType(_ReadingHeader, skipOffstage: false));
      expect(state.refresher!.enableTwoLevel, isFalse);

      await harness.rebuild(enableTwoLevel: true);

      expect(state.refresher, same(currentRefresher(tester)));
      expect(state.refresher!.enableTwoLevel, isTrue);
    },
  );

  testWidgets(
    'a refresher assigned in a custom state is returned until the '
    'indicator updates',
    (WidgetTester tester) async {
      await pumpRefresher(tester, header: const _ReadingHeader());
      final _ReadingHeaderState state = tester.state<_ReadingHeaderState>(
          find.byType(_ReadingHeader, skipOffstage: false));
      final PullexRefresh assigned = PullexRefresh(
        controller: RefreshController(),
        child: const SizedBox(),
      );

      state.refresher = assigned;

      expect(state.refresher, same(assigned));
    },
  );

  testWidgets('a state that overrides refresher with a field receives it',
      (WidgetTester tester) async {
    await pumpRefresher(tester, header: const _FieldHeader());

    expect(tester.takeException(), isNull);
    final _FieldHeaderState state = tester.state<_FieldHeaderState>(
        find.byType(_FieldHeader, skipOffstage: false));
    expect(state.refresher, same(currentRefresher(tester)));
  });

  testWidgets('a state that overrides the refresher setter is called',
      (WidgetTester tester) async {
    await pumpRefresher(tester, header: const _SetterHeader());

    final _SetterHeaderState state = tester.state<_SetterHeaderState>(
        find.byType(_SetterHeader, skipOffstage: false));
    expect(state.assigned, isNotEmpty);
    expect(state.assigned.last, same(currentRefresher(tester)));
    expect(state.refresher, same(currentRefresher(tester)));
  });
}
