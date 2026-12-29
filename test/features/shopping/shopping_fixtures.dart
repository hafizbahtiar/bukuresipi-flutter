import 'dart:async';

import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/features/shopping/domain/shopping.dart';
import 'package:bukuresipi_flutter/features/shopping/domain/shopping_repository.dart';

/// In-memory list in the server's order: still to buy first, then bought.
class FakeShopping implements ShoppingRepository {
  List<ShoppingItem> items = [];
  final recipesAdded = <String>[];
  int _next = 0;

  List<ShoppingItem> get _sorted => [
    ...items.where((i) => !i.done),
    ...items.where((i) => i.done),
  ];

  final lists = <bool>[];

  /// When set, saves wait for it (the server is slow) and then throw [saveError] if that is set.
  Completer<void>? gate;

  /// When set, list answers wait for it.
  Completer<void>? listGate;
  Object? saveError;

  /// When set, the list cannot be read (offline).
  Object? listError;

  Future<void> _slow() async {
    await gate?.future;
    if (saveError != null) throw saveError!;
  }

  List<String> suggestions = const ['Gula pasir', 'Gula melaka'];

  @override
  Future<List<ShoppingItem>> list({bool family = false}) async {
    lists.add(family);
    final answer = _sorted; // what the server had when asked
    await listGate?.future;
    if (listError != null) throw listError!;
    kept[family] = answer;
    return answer;
  }

  @override
  Future<List<String>> suggest(String query) async => suggestions
      .where((s) => s.toLowerCase().contains(query.toLowerCase()))
      .toList();

  @override
  Future<List<ShoppingItem>> addText(String text, {bool family = false}) async {
    await _slow();
    final item = ShoppingItem(id: 'i${_next++}', text: text, done: false);
    items = [...items, item];
    return [item];
  }

  /// Lines another member deleted: a tick answers 404.
  final gone = <String>{};

  /// What the phone keeps.
  final kept = <bool, List<ShoppingItem>>{};
  Map<String, bool> keptTicks = {};

  @override
  List<ShoppingItem>? saved({bool family = false}) => kept[family];

  @override
  bool get hasSavedFamily => kept.containsKey(true);

  @override
  Map<String, bool> get savedTicks => keptTicks;

  @override
  void saveTicks(Map<String, bool> ticks) => keptTicks = {...ticks};

  @override
  void forget({bool familyOnly = false}) {
    kept.remove(true);
    if (familyOnly) return;
    kept.clear();
    keptTicks = {};
  }

  final skippedOptional = <bool>[];
  final haves = <List<String>>[];
  final staplesAsked = <bool>[];
  final servingsAsked = <int?>[];
  @override
  Future<List<ShoppingItem>> addRecipe(
    String recipeId, {
    bool family = false,
    bool skipOptional = false,
    List<String> have = const [],
    bool staples = false,
    int? servings,
  }) async {
    recipesAdded.add(recipeId);
    skippedOptional.add(skipOptional);
    haves.add(have);
    staplesAsked.add(staples);
    servingsAsked.add(servings);
    if (items.any((i) => i.recipes.any((r) => r.id == recipeId))) return [];
    final item = ShoppingItem(
      id: 'i${_next++}',
      text: '2 cawan beras putih',
      done: false,
      ingredient: 'Beras putih',
      recipes: [(id: recipeId, name: 'Nasi Lemak Ayam')],
      products: const [
        ShoppingProduct(
          name: 'Beras Super Special Tempatan Jati 5kg',
          brand: 'Jati',
          country: 'Malaysia',
        ),
      ],
    );
    items = [...items, item];
    return [item];
  }

  @override
  Future<ShoppingItem> setDone(String id, bool done) async {
    await _slow();
    if (gone.contains(id)) throw const ApiException('not_found', status: 404);
    final old = items.firstWhere((i) => i.id == id);
    final item = ShoppingItem(
      id: id,
      text: old.text,
      done: done,
      ingredient: old.ingredient,
      recipes: old.recipes,
      products: old.products,
    );
    items = [for (final i in items) i.id == id ? item : i];
    return item;
  }

  @override
  Future<void> delete(String id) async {
    await _slow();
    items = items.where((i) => i.id != id).toList();
  }

  @override
  Future<void> clearDone({bool family = false}) async =>
      items = items.where((i) => !i.done).toList();

  @override
  Future<List<ShoppingProduct>> products(String ingredient) async {
    final mine = choices.mine.any(
      (m) => m.ingredient == ingredient && m.brand == 'Jati',
    );
    return [
      ShoppingProduct(
        name: 'Beras Super Special Tempatan Jati 5kg',
        brand: 'Jati',
        manufacturer: 'Serba Wangi Sdn Bhd',
        country: 'Malaysia',
        mine: mine,
      ),
      ShoppingProduct(
        name: 'Jati Signature Super Special Rice 10kg',
        brand: 'Jati',
        mine: mine,
        photo: 'p-jati10',
      ),
    ];
  }

  BrandChoices choices = (mine: const [], avoid: const []);
  final brandCalls = <String>[];

  @override
  Future<BrandChoices> brandChoices() async => choices;

  @override
  Future<void> setMyBrand(String ingredient, String brand) async {
    brandCalls.add('mine $ingredient $brand');
    choices = (
      mine: [
        ...choices.mine.where((m) => m.ingredient != ingredient),
        (ingredient: ingredient, brand: brand),
      ],
      avoid: choices.avoid.where((a) => a.brand != brand).toList(),
    );
  }

  @override
  Future<void> clearMyBrand(String ingredient) async {
    brandCalls.add('clear $ingredient');
    choices = (
      mine: choices.mine.where((m) => m.ingredient != ingredient).toList(),
      avoid: choices.avoid,
    );
  }

  @override
  Future<void> avoid(AvoidTarget target) async {
    brandCalls.add('avoid ${target.brand ?? target.maker}');
    choices = (mine: choices.mine, avoid: [...choices.avoid, target]);
  }

  @override
  Future<void> unavoid(AvoidTarget target) async {
    brandCalls.add('unavoid ${target.brand ?? target.maker}');
    choices = (
      mine: choices.mine,
      avoid: choices.avoid
          .where((a) => a.brand != target.brand || a.maker != target.maker)
          .toList(),
    );
  }
}
