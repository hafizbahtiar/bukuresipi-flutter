import 'dart:async';

import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/features/recipes/domain/recipe.dart';
import 'package:bukuresipi_flutter/features/shopping/domain/shopping.dart';
import 'package:bukuresipi_flutter/features/shopping/presentation/shopping_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shopping_fixtures.dart';

void main() {
  late FakeShopping repo;
  late ShoppingController shopping;
  List<(String, bool)> shown() => [
    for (final i in shopping.items) (i.text, i.done),
  ];

  setUp(() async {
    repo = FakeShopping()
      ..items = const [
        ShoppingItem(id: 'a', text: 'Gula', done: false),
        ShoppingItem(id: 'b', text: 'Garam', done: false),
      ];
    shopping = ShoppingController(repo);
    await shopping.load();
  });

  tearDown(() => shopping.dispose());

  test(
    'a tick shows before the server answers; two quick ticks both stay',
    () async {
      repo.gate = Completer();
      final first = shopping.setDone('a', true);
      final second = shopping.setDone('b', true);
      expect(shown(), [('Gula', true), ('Garam', true)]); // at once, in place
      repo.gate!.complete();
      await Future.wait([first, second]);
      await pumpEventQueue(); // the quiet reload after the last save
      expect(shown(), [('Gula', true), ('Garam', true)]);
    },
  );

  test('a tick, and a failed one put back, keep the picked product', () async {
    const pick = LinePick(kind: 'product', id: 1, name: 'Santan Kara');
    repo.items = const [
      ShoppingItem(id: 'a', text: 'Santan', done: false, pick: pick),
    ];
    await shopping.load();
    repo
      ..gate = Completer()
      ..saveError = const ApiException('not_found', status: 404)
      ..listError = const ApiException(ApiException.network);
    final tick = shopping.setDone('a', true);
    expect(shopping.items.single.done, isTrue);
    expect(shopping.items.single.pick, pick);
    repo.gate!.complete();
    await expectLater(tick, throwsA(isA<ApiException>()));
    expect(shopping.items.single.done, isFalse);
    expect(shopping.items.single.pick, pick);
  });

  group('no connection:', () {
    const offline = ApiException(ApiException.network);
    void goOffline() => repo
      ..saveError = offline
      ..listError = offline;
    void goOnline() => repo
      ..saveError = null
      ..listError = null;

    test('a tick stays, is kept, and goes with the next load', () async {
      goOffline();
      await shopping.setDone('a', true); // no throw
      await pumpEventQueue();
      expect(shown(), [('Gula', true), ('Garam', false)]);
      expect(shopping.ticksWaiting, isTrue);
      expect(repo.keptTicks, {'a': true});
      expect(repo.items.first.done, isFalse);

      goOnline();
      await shopping.load();
      expect(repo.items.singleWhere((i) => i.id == 'a').done, isTrue);
      expect(shown(), [('Garam', false), ('Gula', true)]);
      expect(shopping.ticksWaiting, isFalse);
      expect(shopping.error, isNull);
      expect(repo.keptTicks, isEmpty);
    });

    test('ticked then unticked: the last one is sent', () async {
      goOffline();
      await shopping.setDone('a', true);
      await shopping.setDone('b', true);
      await shopping.setDone('a', false);
      await pumpEventQueue();
      goOnline();
      await shopping.load();
      expect(shown(), [('Gula', false), ('Garam', true)]);
      expect(
        {for (final i in repo.items) i.id: i.done},
        {'a': false, 'b': true},
      );
    });

    test('the app opened again shows the kept list with its ticks', () async {
      goOffline();
      await shopping.setDone('a', true);
      await pumpEventQueue();
      final again = ShoppingController(repo);
      addTearDown(again.dispose);
      await again.load();
      expect(
        [for (final i in again.items) (i.text, i.done)],
        [('Gula', true), ('Garam', false)],
      );
      expect((again.error, again.ticksWaiting), (ApiException.network, true));
      goOnline();
      await again.load();
      expect(repo.items.singleWhere((i) => i.id == 'a').done, isTrue);
    });

    test('a tick is kept before it is sent (the app may be closed)', () async {
      repo.gate = Completer();
      final tick = shopping.setDone('a', true);
      expect(repo.keptTicks, {'a': true});
      expect(shopping.ticksWaiting, isFalse); // still going out: no message
      repo.gate!.complete();
      await tick;
      expect(repo.keptTicks, isEmpty);
    });

    test('a line gone meanwhile drops its tick; the rest go', () async {
      goOffline();
      await shopping.setDone('a', true);
      await shopping.setDone('b', true);
      await pumpEventQueue();
      goOnline();
      repo
        ..items = repo.items.where((i) => i.id != 'a').toList()
        ..gone.add('a');
      await shopping.load();
      expect(shown(), [('Garam', true)]);
      expect(repo.keptTicks, isEmpty);
    });

    test('a busy server keeps the tick but the list still loads', () async {
      repo.saveError = const ApiException('rate_limited', status: 429);
      await shopping.setDone('a', true);
      await pumpEventQueue();
      repo.items = [
        ...repo.items,
        const ShoppingItem(id: 'c', text: 'Telur', done: false),
      ];
      await shopping.load();
      expect(shown(), [('Gula', true), ('Garam', false), ('Telur', false)]);
      expect((shopping.error, shopping.ticksWaiting), (null, true));
    });

    test('clear bought waits for the ticks: offline it fails whole', () async {
      goOffline();
      await shopping.setDone('a', true);
      await pumpEventQueue();
      await expectLater(shopping.clearDone(), throwsA(isA<ApiException>()));
      expect(shown(), [('Gula', true), ('Garam', false)]);
      goOnline();
      await shopping.clearDone();
      await pumpEventQueue();
      expect(repo.items.map((i) => i.text), ['Garam']);
      expect(shown(), [('Garam', false)]);
    });

    test("clear bought, signed out meanwhile: the next account's list is left "
        'alone', () async {
      goOffline();
      await shopping.setDone('a', true);
      await pumpEventQueue();
      repo.gate = Completer();
      final clearing = shopping.clearDone();
      shopping.clear();
      repo
        ..saveError = null
        ..listError = null
        ..items = const [ShoppingItem(id: 'z', text: 'Teh', done: true)];
      await shopping.load();
      repo.saveError = offline;
      repo.gate!.complete();
      await clearing;
      await pumpEventQueue();
      expect(repo.items.map((i) => i.text), ['Teh']);
      expect(shown(), [('Teh', true)]);
    });

    test('signing out drops the kept list and ticks, also one still going '
        'out', () async {
      goOffline();
      await shopping.setDone('a', true);
      await pumpEventQueue();
      shopping.clear();
      expect(repo.kept, isEmpty);
      expect(repo.keptTicks, isEmpty);

      goOnline();
      await shopping.load();
      repo
        ..gate = Completer()
        ..saveError = offline;
      final tick = shopping.setDone('a', true);
      shopping.clear();
      repo.gate!.complete();
      await tick;
      await pumpEventQueue();
      expect(repo.keptTicks, isEmpty);
      expect(shopping.ticksWaiting, isFalse);
    });
  });

  testWidgets('waiting ticks are tried again on their own', (t) async {
    repo.saveError = const ApiException(ApiException.network);
    await shopping.setDone('a', true);
    await t.pump();
    repo.saveError = null;
    await t.pump(const Duration(seconds: 31));
    expect(repo.items.singleWhere((i) => i.id == 'a').done, isTrue);
    expect(shopping.ticksWaiting, isFalse);
  });

  test("the other list's failed load is not shown on this one", () async {
    repo.listError = const ApiException(ApiException.network);
    await shopping.load();
    expect(shopping.error, isNotNull);
    repo
      ..listError = null
      ..listGate = Completer();
    final shown = shopping.show(family: true);
    expect((shopping.error, shopping.loaded), (null, false));
    repo.listGate!.complete();
    await shown;
    expect(shopping.loaded, isTrue);
  });

  test('a load asked for during a load brings the newer list', () async {
    repo.listGate = Completer();
    final first = shopping.load(); // answers with the list as it was
    repo.items = [
      ...repo.items,
      const ShoppingItem(id: 'c', text: 'Telur', done: false),
    ];
    // E.g. a family push: joins the running load, then reads again.
    final second = shopping.load();
    repo.listGate!.complete();
    await Future.wait([first, second]);
    expect(shown().map((i) => i.$1), contains('Telur'));
  });

  test('a failed save puts that change back and throws', () async {
    repo
      ..gate = Completer()
      ..saveError = const ApiException('network');
    final remove = shopping.remove('a');
    expect(shown(), [('Garam', false)]);
    repo.gate!.complete();
    await expectLater(remove, throwsA(isA<ApiException>()));
    expect(shown(), [('Gula', false), ('Garam', false)]);
  });

  test('a typed line shows at once (not saved yet), then takes the server id and keeps its row key', () async {
    repo.gate = Completer();
    final add = shopping.addText('Telur');
    final local = shopping.items.last;
    expect([local.text, shopping.isLocal(local)], ['Telur', true]);
    final key = shopping.keyOf(local);
    repo.gate!.complete();
    await add;
    final saved = shopping.items.firstWhere((i) => i.text == 'Telur');
    expect(shopping.isLocal(saved), isFalse);
    expect(shopping.keyOf(saved), key);
  });

  test(
    'a refused tick or add is put back; the other lines stay as they are',
    () async {
      repo
        ..gate = Completer()
        ..saveError = const ApiException('not_found', status: 404);
      final tick = shopping.setDone('a', true);
      final add = shopping.addText('Telur');
      expect(shown(), [('Gula', true), ('Garam', false), ('Telur', false)]);
      repo.gate!.complete();
      await expectLater(tick, throwsA(isA<ApiException>()));
      await expectLater(add, throwsA(isA<ApiException>()));
      expect(shown(), [('Gula', false), ('Garam', false)]);
    },
  );

  test(
    'a hidden line is still deleted after the other list was opened',
    () async {
      final repo = FakeShopping();
      final shopping = ShoppingController(repo);
      await shopping.addText('Sabun');
      final id = shopping.items.single.id;
      shopping.hide(id);
      expect(shopping.items, isEmpty);
      await shopping.show(family: true);
      await shopping.remove(id);
      expect(repo.items, isEmpty);
    },
  );
}
