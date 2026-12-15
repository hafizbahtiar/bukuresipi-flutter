import 'dart:async';
import 'dart:typed_data';

import 'package:bukuresipi_flutter/core/network/photo_cache.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'byte LRU, missing photos and backing buffers respect both caps',
    () async {
      final cache = PhotoCache(maxBytes: 5, maxEntries: 2);
      Future<Uint8List?> put(String key, int n) =>
          cache.load(key, () async => Uint8List(n));
      final a = await put('a', 2);
      await put('b', 2);
      expect(await put('a', 1), same(a));
      await put('c', 3);
      expect(cache.containsKey('b'), isFalse);
      expect(cache['a'], same(a));
      await cache.load('missing', () async => null);
      expect(cache.containsKey('c'), isFalse);
      expect(cache.containsKey('missing'), isTrue);
      final view = Uint8List.view(Uint8List(12).buffer, 0, 1);
      expect(await cache.load('large', () async => view), same(view));
      expect(cache.containsKey('large'), isFalse);
      expect(cache['a'], same(a));
      await put('d', 4);
      expect(cache.containsKey('a'), isFalse);
    },
  );

  test(
    'old completion cannot replace a new account request or break coalescing',
    () async {
      final cache = PhotoCache();
      final first = Completer<Uint8List?>();
      final next = Completer<Uint8List?>();
      final old = cache.load('a', () => first.future);
      cache.clear();
      final fresh = cache.load('a', () => next.future);
      first.complete(Uint8List(2));
      await old;
      expect(cache.containsKey('a'), isFalse);
      expect(cache.load('a', () => throw StateError('duplicate')), same(fresh));
      next.complete(Uint8List(3));
      expect(await fresh, hasLength(3));
      expect(cache['a'], hasLength(3));
    },
  );

  testWidgets(
    'trim on hidden, pause, pressure, account switch and logout only',
    (t) async {
      final observer = PhotoMemoryObserver()..accountChanged('a');
      final cache = PhotoCache();
      Future<void> seed() async {
        await cache.load('a', () async => Uint8List(3));
        expect(cache.containsKey('a'), isTrue);
      }

      await seed();
      observer.accountChanged('a');
      observer.didChangeAppLifecycleState(AppLifecycleState.inactive);
      expect(cache.containsKey('a'), isTrue);
      for (final trim in <VoidCallback>[
        () => observer.didChangeAppLifecycleState(AppLifecycleState.hidden),
        () => observer.didChangeAppLifecycleState(AppLifecycleState.paused),
        observer.didHaveMemoryPressure,
        () => observer.accountChanged('b'),
        () => observer.accountChanged(null),
      ]) {
        await seed();
        trim();
        expect(cache.containsKey('a'), isFalse);
      }
    },
  );
}
