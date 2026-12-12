import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rentacarph_mobile/core/cache/query_cache.dart';

void main() {
  late QueryCache cache;
  setUp(() => cache = QueryCache());
  tearDown(() => cache.clear());

  test('evicts oldest snapshot and preserves recently refreshed data', () {
    for (var i = 0; i < QueryCache.maxEntries; i++) {
      cache.seed('car:$i', i);
    }
    cache.seed('car:0', 42);
    cache.seed('extra', 100);
    expect(cache.peek<int>('car:0'), 42);
    expect(cache.peek<int>('car:1'), isNull);
    expect(cache.peek<int>('extra'), 100);
  });

  test('seed, peek, fresh fetch and prefix invalidation', () async {
    cache.seed('vehicle:a', 7);
    cache.seed('fleet', 2);
    expect(cache.peek<int>('vehicle:a'), 7);
    expect(
      await cache.fetch<int>('vehicle:a', () async => fail('fresh cache miss')),
      7,
    );
    cache.invalidate('vehicle:');
    expect(cache.peek<int>('vehicle:a'), isNull);
    expect(cache.peek<int>('fleet'), 2);
    cache.invalidate();
    expect(cache.peek<int>('fleet'), isNull);
  });

  test('stale data stays readable during a single in-flight refresh', () async {
    cache.seed('v', 'old');
    final loader = Completer<String>();
    var calls = 0;
    Future<String> load() {
      calls++;
      return loader.future;
    }

    final a = cache.fetch('v', load, staleTime: Duration.zero);
    final b = cache.fetch('v', load, force: true);
    expect(identical(a, b), isTrue);
    expect(calls, 1);
    expect(cache.peek<String>('v'), 'old');
    loader.complete('new');
    expect(await a, 'new');
    expect(cache.peek<String>('v'), 'new');
  });

  test(
    'late responses cannot overwrite a new session or seed detail rows',
    () async {
      final old = Completer<int>();
      final request = cache.fetch(
        'fleet',
        () => old.future,
        onFresh: (value) => cache.seed('vehicle:old', value),
      );
      cache.clear();
      expect(await cache.fetch('fleet', () async => 2), 2);
      old.complete(1);
      await request;
      expect(cache.peek<int>('fleet'), 2);
      expect(cache.peek<int>('vehicle:old'), isNull);
    },
  );

  test(
    'shared stream replays across listeners and refreshes existing listeners',
    () async {
      var starts = 0;
      final sources = <StreamController<int>>[];
      Stream<int> factory() {
        starts++;
        sources.add(StreamController<int>());
        return sources.last.stream;
      }

      final a = cache.watch('bookings:u', factory);
      final firstEvents = <int>[];
      final sub = a.listen(firstEvents.add);
      sources.single.add(3);
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      final b = cache.watch('bookings:u', factory);
      expect(identical(a, b), isTrue);
      expect(await b.first, 3);
      expect(starts, 1);
      final more = <int>[];
      final next = b.listen(more.add);
      cache.invalidate('bookings:u');
      await Future<void>.delayed(Duration.zero);
      expect(starts, 2);
      expect(sources.first.hasListener, isFalse);
      sources.last.add(4);
      await Future<void>.delayed(Duration.zero);
      expect(more, [3, 4]);
      expect(cache.peekStream<int>('bookings:u'), 4);
      cache.clear();
      expect(sources.last.hasListener, isFalse);
      await next.cancel();
      for (final source in sources) {
        await source.close();
      }
    },
  );
}
