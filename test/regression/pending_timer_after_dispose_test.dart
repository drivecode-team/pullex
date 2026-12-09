import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex/src/internal/indicator_wrap.dart';

import '../helpers/helpers.dart';

// A header shows its result for completeDuration before it springs back, and
// a footer waits before it collapses. When the PullexRefresh leaves the tree
// inside that window, nothing may stay scheduled: the test binding checks for
// pending timers after the test body and fails an app's widget test with "A
// Timer is still pending even after the widget tree was disposed".
//
// The same holds for the delay with which requestRefresh, requestLoading and
// requestTwoLevel wait for the indicator's layout before they scroll.
//
// Each removal test ends right after the removal, so a leaked timer fails
// that test at teardown.

// Well inside every completeDuration of the built-in indicators (300 ms and
// up) and inside the 300 ms shrink of MaterialHeader.
const Duration resultShownFor = Duration(milliseconds: 100);

// A pump without a duration renders a frame but runs no timer, not even a
// zero-length one, and neither does the pump that disposes the tree after the
// test body.
Future<void> pumpWithoutTime(WidgetTester tester) => tester.pump();

// The end of the window in which the result must still be on screen.
const Duration justBeforeComplete = Duration(milliseconds: 50);

enum SemanticsSetup {
  defaults('with the default semantics flags'),
  defaultsWithScreenReader(
      'with the default semantics flags and a screen reader on'),
  off('with the refresh action and announcements off');

  const SemanticsSetup(this.description);

  final String description;
}

enum ResultCall {
  completed('refreshCompleted', 'loadComplete'),
  failed('refreshFailed', 'loadFailed');

  const ResultCall(this.headerCall, this.footerCall);

  final String headerCall;
  final String footerCall;
}

class HeaderCase {
  const HeaderCase(this.name, this.build);

  final String name;

  // Returns null to leave the header to PullexRefresh.
  final Widget? Function() build;
}

// BaseHeader on iOS and MaterialHeader on Android.
final HeaderCase defaultHeader = HeaderCase('the default header', () => null);

final List<HeaderCase> explicitHeaders = <HeaderCase>[
  HeaderCase('BaseHeader', () => const BaseHeader()),
  HeaderCase('WaterDropHeader', () => const WaterDropHeader()),
];

class FooterCase {
  const FooterCase(this.name, this.build);

  final String name;

  // Returns null to leave the footer to PullexRefresh.
  final Widget? Function() build;
}

// BaseFooter with LoadStyle.showAlways.
final FooterCase defaultFooter = FooterCase('the default footer', () => null);

final List<FooterCase> explicitFooters = <FooterCase>[
  FooterCase(
    'BaseFooter with LoadStyle.showWhenLoading',
    () => const BaseFooter(loadStyle: LoadStyle.showWhenLoading),
  ),
  FooterCase(
    'a CustomFooter without endLoading',
    () => CustomFooter(
      builder: (BuildContext context, LoadStatus? mode) =>
          const SizedBox(height: 60),
    ),
  ),
];

Widget semanticsOff(Widget child) {
  return RefreshConfiguration(
    enableSemanticsRefreshAction: false,
    enableSemanticsAnnouncements: false,
    child: child,
  );
}

// The binding checks for live semantics handles before any tearDown runs, so
// the caller disposes the returned handle in the test body.
SemanticsHandle? enableScreenReader(WidgetTester tester, SemanticsSetup setup) {
  return setup == SemanticsSetup.defaultsWithScreenReader
      ? tester.ensureSemantics()
      : null;
}

RefreshStatus headerResultOf(ResultCall call) => switch (call) {
      ResultCall.completed => RefreshStatus.completed,
      ResultCall.failed => RefreshStatus.failed,
    };

LoadStatus footerResultOf(ResultCall call) => switch (call) {
      ResultCall.completed => LoadStatus.idle,
      ResultCall.failed => LoadStatus.failed,
    };

void endRefresh(RefreshController controller, ResultCall call) {
  switch (call) {
    case ResultCall.completed:
      controller.refreshCompleted();
    case ResultCall.failed:
      controller.refreshFailed();
  }
}

void endLoad(RefreshController controller, ResultCall call) {
  switch (call) {
    case ResultCall.completed:
      controller.loadComplete();
    case ResultCall.failed:
      controller.loadFailed();
  }
}

Future<void> removeWhileHeaderShowsResult(
  WidgetTester tester, {
  Duration? shownFor = resultShownFor,
  required Widget? header,
  required ResultCall call,
  SemanticsSetup setup = SemanticsSetup.defaults,
}) async {
  final SemanticsHandle? screenReader = enableScreenReader(tester, setup);
  final RefreshHarness harness = await pumpRefresher(
    tester,
    header: header,
    configuration: setup == SemanticsSetup.off ? semanticsOff : null,
  );
  await startRefresh(tester, harness.controller);
  expect(harness.headerStatus, RefreshStatus.refreshing,
      reason: harness.describe());

  endRefresh(harness.controller, call);
  await pumpWithoutTime(tester);
  if (shownFor != null) {
    await tester.pump(shownFor);
  }
  expect(
    harness.headerStatus,
    headerResultOf(call),
    reason: 'the refresher must leave the tree while the header still shows '
        'its result, otherwise this test checks nothing.\n'
        '${harness.describe()}',
  );

  await harness.unmount();
  screenReader?.dispose();
  expect(tester.takeException(), isNull);
}

Future<void> removeWhileFooterShowsResult(
  WidgetTester tester, {
  Duration? shownFor = resultShownFor,
  required Widget? footer,
  required ResultCall call,
  SemanticsSetup setup = SemanticsSetup.defaults,
}) async {
  final SemanticsHandle? screenReader = enableScreenReader(tester, setup);
  final RefreshHarness harness = await pumpRefresher(
    tester,
    footer: footer,
    enablePullUp: true,
    configuration: setup == SemanticsSetup.off ? semanticsOff : null,
  );
  await startLoad(tester, harness.controller);
  expect(harness.footerStatus, LoadStatus.loading, reason: harness.describe());

  endLoad(harness.controller, call);
  // The controller applies footer results in a post-frame callback.
  await pumpWithoutTime(tester);
  await pumpWithoutTime(tester);
  expect(harness.footerStatus, footerResultOf(call),
      reason: harness.describe());
  if (shownFor != null) {
    await tester.pump(shownFor);
  }

  await harness.unmount();
  screenReader?.dispose();
  expect(tester.takeException(), isNull);
}

// The controller waits this long before it scrolls to the indicator.
const Duration requestDelay = Duration(milliseconds: 50);

enum RemovalTime {
  sameFrame('in the frame of the call', null),
  // Still inside requestDelay.
  beforeDelayEnds('40 ms after the call', Duration(milliseconds: 40));

  const RemovalTime(this.description, this.wait);

  final String description;

  // Null removes the refresher with the next frame and no time passing.
  final Duration? wait;
}

enum RequestCase {
  refresh('requestRefresh()'),
  refreshWithoutMove('requestRefresh(needMove: false)'),
  loading('requestLoading()'),
  loadingWithoutMove('requestLoading(needMove: false)'),
  twoLevel('requestTwoLevel()');

  const RequestCase(this.call);

  final String call;
}

Future<RefreshHarness> pumpForRequest(
  WidgetTester tester,
  RequestCase request,
) {
  return pumpRefresher(
    tester,
    header: request == RequestCase.twoLevel ? const TwoLevelHeader() : null,
    enablePullUp: true,
    enableTwoLevel: request == RequestCase.twoLevel,
  );
}

Future<void>? startRequest(RefreshController controller, RequestCase request) {
  return switch (request) {
    RequestCase.refresh => controller.requestRefresh(),
    RequestCase.refreshWithoutMove =>
      controller.requestRefresh(needMove: false),
    RequestCase.loading => controller.requestLoading(),
    RequestCase.loadingWithoutMove =>
      controller.requestLoading(needMove: false),
    RequestCase.twoLevel => controller.requestTwoLevel(),
  };
}

Future<void> removeAfter(
  WidgetTester tester,
  RefreshHarness harness,
  RemovalTime removal,
) async {
  final Duration? wait = removal.wait;
  if (wait != null) {
    await tester.pump(wait);
  }
  await harness.unmount();
}

Future<void> removeWithinRequestDelay(
  WidgetTester tester, {
  required RequestCase request,
  required RemovalTime removal,
}) async {
  final RefreshHarness harness = await pumpForRequest(tester, request);
  startRequest(harness.controller, request);

  await removeAfter(tester, harness, removal);
  expect(tester.takeException(), isNull);
}

Future<void> startMountedRequest(
  RefreshController controller,
  RequestCase request,
) {
  final Future<void>? future = startRequest(controller, request);
  if (future == null) {
    fail('${request.call} returned null on a mounted refresher.');
  }
  return future;
}

// What app code that awaits a request saw, recorded without advancing fake
// time, so a request that only a timer could finish stays unfinished.
class AwaitedRequest {
  bool isDone = false;
  Object? error;

  Future<void> run(Future<void> request) async {
    try {
      await request;
    } catch (caught) {
      error = caught;
    }
    isDone = true;
  }
}

class AwaitedEndHeader extends RefreshIndicator {
  const AwaitedEndHeader({required this.end}) : super(height: 60);

  final Future<void> Function() end;

  @override
  State<StatefulWidget> createState() => _AwaitedEndHeaderState();
}

class _AwaitedEndHeaderState extends RefreshIndicatorState<AwaitedEndHeader> {
  @override
  Future<void> endRefresh() => widget.end();

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    return const SizedBox(height: 60);
  }
}

// Waits for the built-in delay of LoadIndicatorState and then reports that it
// ended.
class SuperEndFooter extends LoadIndicator {
  const SuperEndFooter({required this.onEnded}) : super(height: 60);

  final VoidCallback onEnded;

  @override
  State<StatefulWidget> createState() => _SuperEndFooterState();
}

class _SuperEndFooterState extends LoadIndicatorState<SuperEndFooter> {
  @override
  Future<void> endLoading() async {
    await super.endLoading();
    widget.onEnded();
  }

  @override
  Widget buildContent(BuildContext context, LoadStatus? mode) {
    return const SizedBox(height: 60);
  }
}

// Waits for the built-in delay and then reports that it ended.
class SuperEndHeader extends RefreshIndicator {
  const SuperEndHeader({required this.onEnded})
      : super(height: 60, completeDuration: kBaseHeaderCompleteDuration);

  final VoidCallback onEnded;

  @override
  State<StatefulWidget> createState() => _SuperEndHeaderState();
}

class _SuperEndHeaderState extends RefreshIndicatorState<SuperEndHeader> {
  @override
  Future<void> endRefresh() async {
    await super.endRefresh();
    widget.onEnded();
  }

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    return const SizedBox(height: 60);
  }
}

void main() {
  group('removing the refresher while the header shows its result', () {
    for (final ResultCall call in ResultCall.values) {
      for (final SemanticsSetup setup in SemanticsSetup.values) {
        testWidgets(
          'within completeDuration of ${call.headerCall} with the default '
          'header ${setup.description} leaves no pending timer',
          (WidgetTester tester) async {
            await removeWhileHeaderShowsResult(
              tester,
              header: null,
              call: call,
              setup: setup,
            );
          },
          variant: bothPlatforms,
        );
      }

      for (final HeaderCase headerCase in explicitHeaders) {
        testWidgets(
          'within completeDuration of ${call.headerCall} with '
          '${headerCase.name} leaves no pending timer',
          (WidgetTester tester) async {
            await removeWhileHeaderShowsResult(
              tester,
              header: headerCase.build(),
              call: call,
            );
          },
          variant: bothPlatforms,
        );
      }
    }
  });

  group('removing the refresher while the footer shows its result', () {
    for (final ResultCall call in ResultCall.values) {
      for (final SemanticsSetup setup in SemanticsSetup.values) {
        testWidgets(
          'within completeDuration of ${call.footerCall} with the default '
          'footer ${setup.description} leaves no pending timer',
          (WidgetTester tester) async {
            await removeWhileFooterShowsResult(
              tester,
              footer: null,
              call: call,
              setup: setup,
            );
          },
          variant: bothPlatforms,
        );
      }

      for (final FooterCase footerCase in explicitFooters) {
        testWidgets(
          'within completeDuration of ${call.footerCall} with '
          '${footerCase.name} leaves no pending timer',
          (WidgetTester tester) async {
            await removeWhileFooterShowsResult(
              tester,
              footer: footerCase.build(),
              call: call,
            );
          },
          variant: bothPlatforms,
        );
      }
    }
  });

  group('removing the refresher in the frame its result arrives', () {
    for (final ResultCall call in ResultCall.values) {
      for (final HeaderCase headerCase in <HeaderCase>[
        defaultHeader,
        ...explicitHeaders,
      ]) {
        testWidgets(
          'after ${call.headerCall} with ${headerCase.name} leaves no pending '
          'timer',
          (WidgetTester tester) async {
            await removeWhileHeaderShowsResult(
              tester,
              header: headerCase.build(),
              call: call,
              shownFor: null,
            );
          },
          variant: bothPlatforms,
        );
      }

      for (final FooterCase footerCase in <FooterCase>[
        defaultFooter,
        ...explicitFooters,
      ]) {
        testWidgets(
          'after ${call.footerCall} with ${footerCase.name} leaves no pending '
          'timer',
          (WidgetTester tester) async {
            await removeWhileFooterShowsResult(
              tester,
              footer: footerCase.build(),
              call: call,
              shownFor: null,
            );
          },
          variant: bothPlatforms,
        );
      }
    }
  });

  // A mounted refresher still shows the indicator when the frame after the
  // call comes later than the request delay; that is guarded in
  // request_refresh_late_frame_test.dart.
  group('removing the refresher within the request delay', () {
    for (final RequestCase request in RequestCase.values) {
      for (final RemovalTime removal in RemovalTime.values) {
        testWidgets(
          '${removal.description} to ${request.call} leaves no pending timer',
          (WidgetTester tester) async {
            await removeWithinRequestDelay(
              tester,
              request: request,
              removal: removal,
            );
          },
          variant: bothPlatforms,
        );
      }
    }
  });

  group('app code awaiting a request while the refresher is removed', () {
    for (final RequestCase request in RequestCase.values) {
      for (final RemovalTime removal in RemovalTime.values) {
        testWidgets(
          'removed ${removal.description} to ${request.call}, the awaited '
          'future completes without an error and no timer is left',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                await pumpForRequest(tester, request);
            final AwaitedRequest app = AwaitedRequest();
            unawaited(
                app.run(startMountedRequest(harness.controller, request)));

            await removeAfter(tester, harness, removal);
            await pumpWithoutTime(tester);

            expect(app.isDone, isTrue,
                reason: 'the awaited ${request.call} is still waiting after '
                    'its refresher left the tree');
            expect(app.error, isNull);
            expect(tester.takeException(), isNull);
          },
          variant: bothPlatforms,
        );
      }

      testWidgets(
        'removed 40 ms after the call to ${request.call}, the awaited future '
        'has completed once the request delay has passed',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpForRequest(tester, request);
          final AwaitedRequest app = AwaitedRequest();
          unawaited(app.run(startMountedRequest(harness.controller, request)));

          await removeAfter(tester, harness, RemovalTime.beforeDelayEnds);
          await pumpFor(tester, const Duration(milliseconds: 100));

          expect(app.isDone, isTrue);
          expect(app.error, isNull);
          expect(tester.takeException(), isNull);
        },
        variant: bothPlatforms,
      );
    }
  });

  group('a mounted header after its result', () {
    for (final ResultCall call in ResultCall.values) {
      testWidgets(
        'BaseHeader shows the ${call.name} result for completeDuration, then '
        'springs back and goes idle after ${call.headerCall}',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());
          await startRefresh(tester, harness.controller);
          harness.clearLogs();

          endRefresh(harness.controller, call);
          await pumpFor(
              tester, kBaseHeaderCompleteDuration - justBeforeComplete);
          expect(harness.headerStatus, headerResultOf(call),
              reason: harness.describe());
          expect(visibleHeaderExtent(tester), greaterThan(0));
          expect(
            headerText(tester),
            call == ResultCall.completed
                ? 'Refresh completed'
                : 'Refresh failed',
          );

          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
          expect(visibleHeaderExtent(tester), 0);
          expect(harness.position.pixels, 0);
          harness.expectHeaderLog(<RefreshStatus>[
            headerResultOf(call),
            RefreshStatus.idle,
          ]);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'the default header goes from the ${call.name} result straight to '
        'idle and springs back after ${call.headerCall}',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(tester);
          await startRefresh(tester, harness.controller);
          harness.clearLogs();

          endRefresh(harness.controller, call);
          await tester.pump();
          expect(harness.headerStatus, headerResultOf(call),
              reason: harness.describe());

          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
          await pumpFor(tester, const Duration(milliseconds: 500));
          expect(harness.position.pixels, 0);
          harness.expectHeaderLog(<RefreshStatus>[
            headerResultOf(call),
            RefreshStatus.idle,
          ]);
        },
        variant: bothPlatforms,
      );
    }
  });

  group('a mounted footer after its result', () {
    for (final ResultCall call in ResultCall.values) {
      testWidgets(
        'BaseFooter with LoadStyle.showWhenLoading keeps its place for '
        'completeDuration after ${call.footerCall}, then collapses',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            footer: const BaseFooter(loadStyle: LoadStyle.showWhenLoading),
            enablePullUp: true,
          );
          final double extentWithoutFooter = harness.position.maxScrollExtent;
          await startLoad(tester, harness.controller);
          expect(harness.position.maxScrollExtent,
              greaterThan(extentWithoutFooter),
              reason: 'the loading footer must take up space, otherwise this '
                  'test checks nothing');

          endLoad(harness.controller, call);
          await tester.pump();
          await tester.pump();
          expect(harness.footerStatus, footerResultOf(call),
              reason: harness.describe());
          await pumpFor(
              tester, kBaseFooterCompleteDuration - justBeforeComplete);
          expect(harness.position.maxScrollExtent,
              greaterThan(extentWithoutFooter),
              reason: 'the footer collapsed before completeDuration');

          await pumpFor(tester, const Duration(milliseconds: 600));
          expect(harness.position.maxScrollExtent, extentWithoutFooter);
          expect(harness.position.pixels,
              lessThanOrEqualTo(harness.position.maxScrollExtent));
          expect(harness.footerStatus, footerResultOf(call));
        },
        variant: bothPlatforms,
      );
    }
  });

  group('a custom header state that awaits super.endRefresh', () {
    testWidgets(
      'resumes once completeDuration has passed on a mounted header',
      (WidgetTester tester) async {
        int ended = 0;
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: SuperEndHeader(onEnded: () => ended++),
        );
        await startRefresh(tester, harness.controller);

        harness.controller.refreshCompleted();
        await pumpFor(tester, kBaseHeaderCompleteDuration - justBeforeComplete);
        expect(ended, 0, reason: 'endRefresh ended before completeDuration');

        await pumpFor(tester, justBeforeComplete + kFrame);
        expect(ended, 1);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'resumes as soon as the header is disposed during the wait and leaves '
      'no pending timer',
      (WidgetTester tester) async {
        int ended = 0;
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: SuperEndHeader(onEnded: () => ended++),
        );
        await startRefresh(tester, harness.controller);

        harness.controller.refreshCompleted();
        await tester.pump(resultShownFor);
        expect(ended, 0);
        await harness.unmount();
        await pumpWithoutTime(tester);

        expect(ended, 1,
            reason: 'code after super.endRefresh() must still run once the '
                'header is gone');
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });

  group('a custom footer state that awaits super.endLoading', () {
    Future<RefreshHarness> loadThenComplete(
      WidgetTester tester,
      VoidCallback onEnded,
    ) async {
      final RefreshHarness harness = await pumpRefresher(
        tester,
        footer: SuperEndFooter(onEnded: onEnded),
        enablePullUp: true,
      );
      await startLoad(tester, harness.controller);
      harness.controller.loadComplete();
      // The controller applies footer results in a post-frame callback.
      await pumpWithoutTime(tester);
      await pumpWithoutTime(tester);
      expect(harness.footerStatus, LoadStatus.idle, reason: harness.describe());
      return harness;
    }

    testWidgets(
      'resumes after the zero-length delay on a mounted footer',
      (WidgetTester tester) async {
        int ended = 0;
        await loadThenComplete(tester, () => ended++);
        expect(ended, 0,
            reason: 'endLoading ended before its delay ran, so this test '
                'checks nothing');

        await tester.pump(kFrame);
        expect(ended, 1);
        await pumpFor(tester, const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'resumes as soon as the footer is disposed during the wait and leaves '
      'no pending timer',
      (WidgetTester tester) async {
        int ended = 0;
        final RefreshHarness harness =
            await loadThenComplete(tester, () => ended++);
        expect(ended, 0);

        await harness.unmount();
        await pumpWithoutTime(tester);

        expect(ended, 1,
            reason: 'code after super.endLoading() must still run once the '
                'footer is gone');
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });

  group('a custom header state that overrides endRefresh', () {
    testWidgets(
      'keeps the completed status until its own future completes, then '
      'goes idle',
      (WidgetTester tester) async {
        final Completer<void> end = Completer<void>();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: AwaitedEndHeader(end: () => end.future),
        );
        await startRefresh(tester, harness.controller);
        harness.clearLogs();

        harness.controller.refreshCompleted();
        await pumpFor(tester, const Duration(seconds: 2));
        expect(harness.headerStatus, RefreshStatus.completed,
            reason: 'the header left completed before its endRefresh '
                'completed');
        expect(visibleHeaderExtent(tester), 60);

        end.complete();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
        expect(visibleHeaderExtent(tester), 0);
        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.completed,
          RefreshStatus.idle,
        ]);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'can be removed while its own future is pending',
      (WidgetTester tester) async {
        final Completer<void> end = Completer<void>();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: AwaitedEndHeader(end: () => end.future),
        );
        await startRefresh(tester, harness.controller);

        harness.controller.refreshCompleted();
        await tester.pump();
        await tester.pump(resultShownFor);
        await harness.unmount();
        end.complete();
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(harness.headerStatus, RefreshStatus.completed);
      },
      variant: bothPlatforms,
    );
  });
}
