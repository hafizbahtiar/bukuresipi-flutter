import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/log.dart';
import '../../recipes/domain/recipe.dart';
import '../domain/shopping.dart';
import '../domain/shopping_repository.dart';

class ShoppingRepositoryImpl implements ShoppingRepository {
  ShoppingRepositoryImpl(this._dio, this._prefs);

  final Dio _dio;
  final SharedPreferences _prefs;

  static Future<List<Map<String, dynamic>>> _rows(
    Future<Response<Map<String, dynamic>>> req,
  ) async => ((await req).data!['items'] as List).cast<Map<String, dynamic>>();

  static String _list(bool family) => family ? 'family' : 'mine';

  static const _ticksKey = 'shopping.ticks';
  static String _key(bool family) => 'shopping.${_list(family)}';

  /// Raised by [forget]: an answer asked for before it is another account's and must not be kept.
  int _epoch = 0;

  List<Map<String, dynamic>>? _savedRows(bool family) {
    final kept = _prefs.getString(_key(family));
    if (kept == null) return null;
    try {
      return (jsonDecode(kept) as List).cast<Map<String, dynamic>>();
    } catch (e) {
      log('shopping: kept list not readable: $e');
      return null;
    }
  }

  void _keep(bool family, List<Map<String, dynamic>> rows, int epoch) {
    if (epoch == _epoch) _prefs.setString(_key(family), jsonEncode(rows));
  }

  /// A change the server took, on the kept list too: the reload after it may not get through.
  void _change(
    bool family,
    int epoch,
    List<Map<String, dynamic>> Function(List<Map<String, dynamic>>) change,
  ) {
    if (_savedRows(family) case final rows?) _keep(family, change(rows), epoch);
  }

  Future<List<ShoppingItem>> _added(
    bool family,
    Future<Response<Map<String, dynamic>>> req,
  ) async {
    final epoch = _epoch;
    final added = await _rows(req);
    final ids = {for (final j in added) j['id']};
    _change(
      family,
      epoch,
      (rows) => [
        for (final j in rows)
          if (!ids.contains(j['id'])) j,
        ...added,
      ],
    );
    return added.map(shoppingItemFromJson).toList();
  }

  @override
  List<ShoppingItem>? saved({bool family = false}) {
    try {
      return _savedRows(family)?.map(shoppingItemFromJson).toList();
    } catch (e) {
      log('shopping: kept list not readable: $e');
      return null;
    }
  }

  @override
  bool get hasSavedFamily => _prefs.containsKey(_key(true));

  @override
  Map<String, bool> get savedTicks {
    try {
      return (jsonDecode(_prefs.getString(_ticksKey) ?? '{}') as Map)
          .cast<String, bool>();
    } catch (e) {
      log('shopping: kept ticks not readable: $e');
      return const {};
    }
  }

  @override
  void saveTicks(Map<String, bool> ticks) => ticks.isEmpty
      ? _prefs.remove(_ticksKey)
      : _prefs.setString(_ticksKey, jsonEncode(ticks));

  @override
  void forget({bool familyOnly = false}) {
    _prefs.remove(_key(true));
    if (familyOnly) return;
    _epoch++;
    _prefs
      ..remove(_key(false))
      ..remove(_ticksKey);
  }

  @override
  Future<List<ShoppingItem>> list({bool family = false}) => apiCall(() async {
    final epoch = _epoch;
    final rows = await _rows(
      _dio.get<Map<String, dynamic>>(
        '/shopping',
        queryParameters: {'list': _list(family)},
      ),
    );
    final items = rows.map(shoppingItemFromJson).toList();
    _keep(family, rows, epoch);
    return items;
  });

  @override
  Future<List<ShoppingItem>> addText(String text, {bool family = false}) =>
      apiCall(
        () => _added(
          family,
          _dio.post<Map<String, dynamic>>(
            '/shopping',
            data: {'text': text, 'list': _list(family)},
          ),
        ),
      );

  @override
  Future<List<ShoppingItem>> addRecipe(
    String recipeId, {
    bool family = false,
    bool skipOptional = false,
    List<String> have = const [],
    bool staples = false,
    int? servings,
  }) => apiCall(
    () => _added(
      family,
      _dio.post<Map<String, dynamic>>(
        '/shopping',
        data: {
          'recipeId': recipeId,
          'list': _list(family),
          if (skipOptional) 'skipOptional': true,
          'servings': ?servings,
          // The API takes 50 names of 1-60 characters; a longer one would refuse the whole request.
          if (have.isNotEmpty)
            'have': [
              for (final h in have.map((h) => h.trim()))
                if (h.isNotEmpty && h.length <= 60) h,
            ].take(50).toList(),
          if (have.isNotEmpty && staples) 'staples': true,
        },
      ),
    ),
  );

  @override
  Future<List<String>> suggest(String query) => apiCall(() async {
    final data = (await _dio.get<Map<String, dynamic>>(
      '/recipes/ingredients',
      queryParameters: {'q': query},
    )).data!;
    return [
      for (final i
          in (data['ingredients'] as List).cast<Map<String, dynamic>>())
        i['name'] as String,
    ];
  });

  @override
  Future<ShoppingItem> setDone(String id, bool done) => apiCall(() async {
    final epoch = _epoch;
    final row = (await _dio.patch<Map<String, dynamic>>(
      '/shopping/$id',
      data: {'done': done},
    )).data!;
    final item = shoppingItemFromJson(row);
    for (final family in const [false, true]) {
      _change(
        family,
        epoch,
        (rows) => [for (final j in rows) j['id'] == id ? row : j],
      );
    }
    return item;
  });

  @override
  Future<void> delete(String id) => apiCall(() async {
    final epoch = _epoch;
    await _dio.delete<void>('/shopping/$id');
    for (final family in const [false, true]) {
      _change(
        family,
        epoch,
        (rows) => rows.where((j) => j['id'] != id).toList(),
      );
    }
  });

  @override
  Future<List<ShoppingProduct>> products(String ingredient) => apiCall(
    () async {
      final data = (await _dio.get<Map<String, dynamic>>(
        '/catalogue/products',
        queryParameters: {'ingredient': ingredient},
      )).data!;
      return [
        for (final p in (data['products'] as List).cast<Map<String, dynamic>>())
          _product(p),
      ];
    },
  );

  @override
  Future<BrandChoices> brandChoices() => apiCall(() async {
    final data = (await _dio.get<Map<String, dynamic>>('/catalogue/choices'))
        .data!;
    return (
      mine: [
        for (final m in (data['mine'] as List).cast<Map<String, dynamic>>())
          (ingredient: m['ingredient'] as String, brand: m['brand'] as String),
      ],
      avoid: [
        for (final a in (data['avoid'] as List).cast<Map<String, dynamic>>())
          (brand: a['brand'] as String?, maker: a['manufacturer'] as String?),
      ],
    );
  });

  @override
  Future<void> setMyBrand(String ingredient, String brand) => apiCall(
    () => _dio.put<void>(
      '/catalogue/choices/mine',
      data: {'ingredient': ingredient, 'brand': brand},
    ),
  );

  @override
  Future<void> clearMyBrand(String ingredient) => apiCall(
    () => _dio.delete<void>(
      '/catalogue/choices/mine',
      queryParameters: {'ingredient': ingredient},
    ),
  );

  @override
  Future<void> avoid(AvoidTarget target) => apiCall(
    () => _dio.post<void>('/catalogue/choices/avoid', data: _target(target)),
  );

  @override
  Future<void> unavoid(AvoidTarget target) => apiCall(
    () => _dio.delete<void>(
      '/catalogue/choices/avoid',
      queryParameters: _target(target),
    ),
  );

  @override
  Future<void> clearDone({bool family = false}) => apiCall(() async {
    final epoch = _epoch;
    await _dio.delete<void>(
      '/shopping/done',
      queryParameters: {'list': _list(family)},
    );
    _change(
      family,
      epoch,
      (rows) => rows.where((j) => j['done'] != true).toList(),
    );
  });
}

ShoppingItem shoppingItemFromJson(Map<String, dynamic> j) {
  return ShoppingItem(
    id: j['id'] as String,
    text: j['text'] as String,
    done: j['done'] as bool,
    ingredient: j['ingredient'] as String?,
    category: j['category'] as String?,
    pick: switch (j['pick']) {
      final Map<String, dynamic> p => LinePick.fromJson(p),
      _ => null,
    },
    recipes: [
      for (final r
          in (j['recipes'] as List? ?? const []).cast<Map<String, dynamic>>())
        (id: r['id'] as String, name: r['name'] as String),
    ],
    products: [
      for (final p
          in (j['products'] as List? ?? const []).cast<Map<String, dynamic>>())
        _product(p),
    ],
  );
}

ShoppingProduct _product(Map<String, dynamic> p) => ShoppingProduct(
  name: p['name'] as String,
  brand: p['brand'] as String?,
  manufacturer: p['manufacturer'] as String?,
  country: p['country'] as String?,
  mine: p['mine'] as bool? ?? false,
  photo: p['photo'] as String?,
);

Map<String, String> _target(AvoidTarget t) =>
    t.brand != null ? {'brand': t.brand!} : {'manufacturer': t.maker!};
