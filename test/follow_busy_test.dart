import 'dart:async';

import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/settable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late int builds;
  late SettableProvider<int> work;
  late Provider<bool> busy;
  late ProviderContainer container;

  setUp(() {
    builds = 0;
    // Pending items of some panel's work, counting its creations
    work = settableProvider<int>((_) {
      builds++;
      return 0;
    });
    busy = followBusy(work, (pending) => pending > 0);
    container = ProviderContainer();
  });

  tearDown(() => container.dispose());

  /// Lets the container tell the flag that [work] now exists.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('is false without creating the work it follows', () async {
    final seen = <bool>[];
    container.listen(busy, (_, next) => seen.add(next));

    await settle();

    expect(container.read(busy), isFalse);
    expect(builds, 0);
    expect(seen, isEmpty);
  });

  test('follows the work once something else creates it', () async {
    container.listen(busy, (_, _) {});

    container.read(work.notifier).set(1);
    await settle();
    expect(container.read(busy), isTrue);

    container.read(work.notifier).set(0);
    expect(container.read(busy), isFalse);
    expect(builds, 1);
  });

  test('reads work that existed before it', () {
    container.read(work.notifier).set(1);

    expect(container.read(busy), isTrue);
  });

  test('follows any value of the work, none until it exists', () async {
    final pending = follow(work, (count) => count, none: -1);
    container.listen(pending, (_, _) {});

    await settle();
    expect(container.read(pending), -1);
    expect(builds, 0);

    container.read(work.notifier).set(3);
    await settle();
    expect(container.read(pending), 3);
  });

  test(
    'followAnyLoading is busy while any source loads, creating none',
    () async {
      var created = 0;
      final first = FutureProvider<int>((_) {
        created++;
        return Completer<int>().future;
      });
      final second = FutureProvider<int>((_) {
        created++;
        return 0;
      });
      final anyLoading = followAnyLoading([first, second]);
      container.listen(anyLoading, (_, _) {});
      await settle();
      expect(container.read(anyLoading), isFalse);
      expect(created, 0);

      container.listen(first, (_, _) {});
      await settle();
      expect(container.read(anyLoading), isTrue);
      expect(created, 1);
    },
  );
}
