import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// RefreshController(initialRefreshStatus: ...) must survive the first mount of
// the header. Only a header re-created for a controller that already had one
// (TabBarView, remount) starts idle.

RefreshController _ownedController({RefreshStatus? initialRefreshStatus}) {
  final RefreshController controller =
      RefreshController(initialRefreshStatus: initialRefreshStatus);
  addTearDown(controller.dispose);
  return controller;
}

Future<void> _pullToRefreshing(RefreshHarness harness) async {
  final TestGesture gesture = await slowPull(harness.tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh,
      reason: harness.describe());
  await release(harness.tester, gesture);
  await pumpUntil(
    harness.tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    harness: harness,
  );
}

// Takes the exception of a failed rebuild and replaces the broken tree, so a
// red run does not leak into the next test.
Future<Object?> _takeExceptionAndRecover(WidgetTester tester) async {
  final Object? error = tester.takeException();
  if (error != null) {
    await tester.pumpWidget(const SizedBox());
    tester.takeException();
  }
  return error;
}

// Reports a refresh result from a post-frame callback registered in its
// initState. It is an ancestor of the header, so its callback runs before the
// header's first post-frame callback.
class _ResultAfterFirstFrame extends StatefulWidget {
  const _ResultAfterFirstFrame({
    required this.controller,
    required this.failed,
    required this.child,
  });

  final RefreshController controller;
  final bool failed;
  final Widget child;

  @override
  State<_ResultAfterFirstFrame> createState() => _ResultAfterFirstFrameState();
}

class _ResultAfterFirstFrameState extends State<_ResultAfterFirstFrame> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.failed) {
        widget.controller.refreshFailed();
      } else {
        widget.controller.refreshCompleted();
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

void main() {
  group('initialRefreshStatus on the first mount', () {
    testWidgets(
      'initialRefreshStatus is kept when the header mounts for the first time',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller:
              _ownedController(initialRefreshStatus: RefreshStatus.completed),
          header: const BaseHeader(),
        );

        expect(harness.headerStatus, RefreshStatus.completed,
            reason: harness.describe());
        harness.expectHeaderLog(<RefreshStatus>[]);
      },
    );

    testWidgets(
      'a header re-created for the same controller resets to idle',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        await _pullToRefreshing(harness);
        harness.controller.refreshCompleted();
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.completed);

        await harness.unmount();
        await pumpFor(tester, const Duration(seconds: 1));
        expect(harness.headerStatus, RefreshStatus.completed);
        await harness.rebuild();

        expect(harness.headerStatus, RefreshStatus.idle);
        expect(headerText(tester), 'Pull down to refresh');
        expect(harness.refreshCalls, 1);
      },
    );

    testWidgets(
      'first-mount tracking is per controller',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        await harness.unmount();
        await harness.rebuild();
        expect(harness.headerStatus, RefreshStatus.idle);
        final RefreshController fresh =
            _ownedController(initialRefreshStatus: RefreshStatus.completed);

        await harness.rebuild(controller: fresh, refresherKey: UniqueKey());

        expect(fresh.headerStatus, RefreshStatus.completed,
            reason: harness.describe());
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('initialRefreshStatus with a controller swap or a re-key', () {
    testWidgets(
      'swapping to a controller with its own initialRefreshStatus takes over '
      'the statuses of the previous controller',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        final RefreshController swapped =
            _ownedController(initialRefreshStatus: RefreshStatus.completed);

        await harness.rebuild(controller: swapped);

        expect(swapped.headerStatus, RefreshStatus.idle);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      're-keying with the same controller starts the header idle',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          refresherKey: const ValueKey<int>(1),
        );
        await _pullToRefreshing(harness);
        harness.controller.refreshCompleted();
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.completed);

        await harness.rebuild(refresherKey: const ValueKey<int>(2));
        final Object? error = await _takeExceptionAndRecover(tester);

        expect(error, isNull);
        expect(harness.headerStatus, RefreshStatus.idle);
        expect(headerText(tester), 'Pull down to refresh');
        await pumpFor(tester, kBaseHeaderCompleteDuration);
      },
    );
  });

  group('initialRefreshStatus refreshing', () {
    testWidgets(
      'initialRefreshStatus refreshing shows a floating refreshing header '
      'without calling onRefresh',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller:
              _ownedController(initialRefreshStatus: RefreshStatus.refreshing),
          header: const BaseHeader(),
        );
        await tester.pump();

        expect(harness.headerStatus, RefreshStatus.refreshing,
            reason: harness.describe());
        expect(harness.refreshCalls, 0);
        expect(headerText(tester), 'Refreshing…');
        expect(visibleHeaderExtent(tester), moreOrLessEquals(60, epsilon: 1));

        await completeRefresh(harness);
        expect(harness.refreshCalls, 0);
        expect(harness.position.pixels, 0);
      },
      variant: bothPlatforms,
    );
  });

  group('initialRefreshStatus refreshing ended before the first frame ends',
      () {
    for (final bool failed in <bool>[false, true]) {
      final RefreshStatus result =
          failed ? RefreshStatus.failed : RefreshStatus.completed;
      final Map<String, Widget Function(List<RefreshStatus?> modes)> headers =
          <String, Widget Function(List<RefreshStatus?> modes)>{
        'MaterialHeader': (_) => const MaterialHeader(),
        'CustomHeader': (List<RefreshStatus?> modes) => CustomHeader(
              onModeChange: modes.add,
              builder: (BuildContext context, RefreshStatus? mode) =>
                  SizedBox(height: 60, child: Text('header $mode')),
            ),
      };

      headers.forEach(
          (String name, Widget Function(List<RefreshStatus?> modes) build) {
        testWidgets(
          '$name returns to idle when $result arrives in an earlier '
          'post-frame callback',
          (WidgetTester tester) async {
            final List<RefreshStatus?> modes = <RefreshStatus?>[];
            final RefreshController controller = _ownedController(
                initialRefreshStatus: RefreshStatus.refreshing);
            final RefreshHarness harness = await pumpRefresher(
              tester,
              controller: controller,
              header: build(modes),
              configuration: (Widget child) => _ResultAfterFirstFrame(
                controller: controller,
                failed: failed,
                child: child,
              ),
            );

            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.idle,
              reason: 'the header stayed in $result',
              harness: harness,
            );
            harness
                .expectHeaderLog(<RefreshStatus>[result, RefreshStatus.idle]);
            if (name == 'CustomHeader') {
              expect(modes, <RefreshStatus?>[result, RefreshStatus.idle]);
            }
            await pumpFor(tester, const Duration(milliseconds: 500));
            expect(visibleHeaderExtent(tester), 0);

            await _pullToRefreshing(harness);
            expect(harness.refreshCalls, 1);
            await completeRefresh(harness);
          },
          variant: bothPlatforms,
        );
      });
    }
  });
}
