import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

void main() {
  group('RefreshNotifier', () {
    late RefreshNotifier<RefreshStatus> notifier;
    late List<RefreshStatus> notified;

    setUp(() {
      notifier = RefreshNotifier<RefreshStatus>(RefreshStatus.idle);
      notified = <RefreshStatus>[];
      notifier.addListener(() => notified.add(notifier.value));
    });

    tearDown(() => notifier.dispose());

    test('starts with the value passed to the constructor', () {
      expect(notifier.value, RefreshStatus.idle);
      expect(RefreshNotifier<LoadStatus>(LoadStatus.noMore).value,
          LoadStatus.noMore);
    });

    group('value', () {
      test('RefreshNotifier notifies only when the value actually changes', () {
        notifier.value = RefreshStatus.idle;
        expect(notified, isEmpty);

        notifier.value = RefreshStatus.canRefresh;
        notifier.value = RefreshStatus.canRefresh;
        notifier.value = RefreshStatus.refreshing;
        notifier.value = RefreshStatus.refreshing;
        notifier.value = RefreshStatus.idle;

        expect(notified, <RefreshStatus>[
          RefreshStatus.canRefresh,
          RefreshStatus.refreshing,
          RefreshStatus.idle,
        ]);
        expect(notifier.value, RefreshStatus.idle);
      });

      test('notifies every listener once per change', () {
        int secondListenerCalls = 0;
        notifier.addListener(() => secondListenerCalls++);

        notifier.value = RefreshStatus.completed;

        expect(notified, <RefreshStatus>[RefreshStatus.completed]);
        expect(secondListenerCalls, 1);
      });
    });

    group('setValueWithNoNotify', () {
      test(
          'RefreshNotifier.setValueWithNoNotify changes the value without '
          'notifying', () {
        notifier.setValueWithNoNotify(RefreshStatus.refreshing);

        expect(notifier.value, RefreshStatus.refreshing);
        expect(notified, isEmpty);
      });

      test('a later assignment of the same value does not notify', () {
        notifier.setValueWithNoNotify(RefreshStatus.refreshing);

        notifier.value = RefreshStatus.refreshing;

        expect(notified, isEmpty);
      });

      test('a later assignment of a different value notifies', () {
        notifier.setValueWithNoNotify(RefreshStatus.refreshing);

        notifier.value = RefreshStatus.completed;

        expect(notified, <RefreshStatus>[RefreshStatus.completed]);
      });
    });

    group('ValueListenable', () {
      test('can be used where a ValueListenable is expected', () {
        expect(notifier, isA<ValueListenable<RefreshStatus>>());
      });

      test('toString includes the current value', () {
        notifier.value = RefreshStatus.failed;

        expect(notifier.toString(), contains('RefreshStatus.failed'));
      });
    });
  });
}
