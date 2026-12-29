import 'dart:async';

import 'package:bukuresipi_flutter/core/network/api_client.dart';
import 'package:bukuresipi_flutter/core/storage/token_store.dart';
import 'package:bukuresipi_flutter/features/shopping/data/shopping_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../fakes.dart';

void main() {
  test("a line's pick is read", () async {
    final api = ApiClient(
      baseUrl: 'https://api.test',
      tokens: MemoryTokenStore(const Tokens(access: 'a', refresh: 'r')),
      appVersion: '1.0.0',
      adapter: FakeAdapter(
        (_) => (
          200,
          {
            'items': [
              {
                'id': 's-1',
                'text': '200 ml santan',
                'done': false,
                'pick': {
                  'kind': 'brand',
                  'id': 3,
                  'name': 'Kara',
                  'brand': 'Kara',
                  'avoided': false,
                },
              },
              {'id': 's-2', 'text': 'garam', 'done': false, 'pick': null},
            ],
          },
        ),
      ),
    );
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final items = await ShoppingRepositoryImpl(api.dio, prefs).list();
    expect(items.first.pick?.name, 'Kara');
    expect(items.last.pick, isNull);
  });

  test(
    'the list is kept on the phone, follows changes, and goes on sign-out',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      Map<String, Object?> row(String id, {bool done = false}) => {
        'id': id,
        'text': 'line $id',
        'done': done,
      };
      Completer<void>? gate;
      final api = ApiClient(
        baseUrl: 'https://api.test',
        tokens: MemoryTokenStore(const Tokens(access: 'a', refresh: 'r')),
        appVersion: '1.0.0',
        adapter: FakeAdapter((o) async {
          await gate?.future;
          return switch (o.method) {
            'PATCH' => (200, row('a', done: true)),
            'POST' => (
              201,
              {
                'items': [row('c')],
              },
            ),
            'DELETE' => (204, null),
            _ => (
              200,
              {
                'items': [row('a'), row('b')],
              },
            ),
          };
        }),
      );
      final repo = ShoppingRepositoryImpl(api.dio, prefs);
      // Read by a new repository: what the next app start sees.
      List<(String, bool)>? kept({bool family = false}) =>
          ShoppingRepositoryImpl(
            api.dio,
            prefs,
          ).saved(family: family)?.map((i) => (i.id, i.done)).toList();

      expect(kept(), isNull);
      await repo.list();
      expect(kept(), [('a', false), ('b', false)]);
      await repo.setDone('a', true);
      await repo.addText('line c');
      await repo.delete('b');
      expect(kept(), [('a', true), ('c', false)]);
      await repo.clearDone();
      expect(kept(), [('c', false)]);

      await repo.list(family: true);
      expect(repo.hasSavedFamily, isTrue);
      repo.forget(familyOnly: true);
      expect(repo.hasSavedFamily, isFalse);
      expect(kept(), [('c', false)]);

      repo.saveTicks({'c': true});
      expect(repo.savedTicks, {'c': true});

      // Signed out while a list is on its way: its answer is not kept.
      gate = Completer();
      final late = repo.list();
      await pumpEventQueue();
      repo.forget();
      gate.complete();
      await late;
      expect(kept(), isNull);
      expect(repo.savedTicks, isEmpty);

      await prefs.setString('shopping.mine', 'not json');
      expect(kept(), isNull);
    },
  );
}
