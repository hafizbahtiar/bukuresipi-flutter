import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../domain/recipe_variant.dart';
import '../domain/recipe.dart';
import '../domain/recipes_repository.dart';

/// The user's imported recipes for the book. Kept after a failed reload (shown with [error]).
class RecipesController extends ChangeNotifier {
  RecipesController(this._repo);

  final RecipesRepository _repo;
  List<Recipe> _recipes = const [];
  bool _loading = false;
  int _generation = 0;
  bool _loaded = false;
  String? _error;

  List<Recipe> _family = const [];

  List<Recipe> get recipes => _recipes;

  /// The other family members' family recipes (empty outside a family).
  List<Recipe> get familyRecipes => _family;
  bool get loading => _loading;

  /// False until the first load finished (empty list vs. not loaded yet).
  bool get loaded => _loaded;

  /// ApiException code of the last failed load.
  String? get error => _error;

  /// The last recipe saved by the edit page: lists kept outside this controller (Home's cards) patch their copy.
  final edited = ValueNotifier<RecipeDetail?>(null);

  /// The last recipe or dish deleted: Home's cards drop it.
  final removed = ValueNotifier<String?>(null);

  Recipe? byId(String id) => _recipes.where((r) => r.id == id).firstOrNull;

  void clear() {
    _generation++; // a load still in flight belongs to the previous user: drop its answer
    _loading = false;
    _again = false;
    _running = null;
    _recipes = const [];
    _family = const [];
    _loaded = false;
    _error = null;
    notifyListeners();
  }

  /// A load asked for while one runs (an edit saved meanwhile): that one may have read the list before the write, so
  /// one more runs after it, and every caller waits for both (a list awaited is then fresh).
  bool _again = false;
  Future<void>? _running;

  Future<void> load() {
    if (_running case final running?) {
      _again = true;
      return running;
    }
    final generation = _generation;
    // Set before the work starts: a listener notified inside it that asks again joins this run.
    final done = Completer<void>();
    final run = _running = done.future;
    () async {
      try {
        do {
          _again = false;
          await _loadOnce();
        } while (_again && generation == _generation);
        done.complete();
      } catch (e, s) {
        done.completeError(e, s);
      } finally {
        if (identical(_running, run)) _running = null;
      }
    }();
    return run;
  }

  Future<void> _loadOnce() async {
    final generation = _generation;
    _loading = true;
    notifyListeners();
    try {
      final (list, family) = await (
        _repo.list(),
        _repo.list(family: true),
      ).wait;
      if (generation != _generation) return;
      _recipes = list;
      _family = family;
      _error = null;
    } on ParallelWaitError<
      (List<Recipe>?, List<Recipe>?),
      (AsyncError?, AsyncError?)
    > catch (e) {
      if (generation != _generation) return;
      if (e.values.$1 case final list?) {
        _recipes = list; // the family list failing never hides the user's own
      }
      // Only the user's own list sets error; a failed family list shows on the next load.
      final err = e.errors.$1?.error;
      _error = err == null
          ? null
          : (err is ApiException ? err.code : 'unknown');
    } on ApiException catch (e) {
      if (generation != _generation) return;
      _error = e.code;
    } finally {
      if (generation == _generation) {
        _loading = false;
        _loaded = true;
        notifyListeners();
      }
    }
  }

  /// Throws ApiException; the detail page shows it.
  Future<RecipeDetail> detail(String id) => _repo.get(id);

  /// The owner's photo: [path] = a local image file; returns the recipe with its new cover.
  Future<RecipeDetail> setCover(String id, String path) async {
    final saved = await _repo.setCover(id, path);
    unawaited(load());
    return saved;
  }

  Future<void> removeCover(String id) async {
    await _repo.removeCover(id);
    unawaited(load());
  }

  Future<Uint8List?> cover(String id, String cover, {bool small = false}) =>
      _repo.cover(id, cover, small: small);

  Future<List<RecipeVariant>> variants(String id) => _repo.variants(id);

  Future<List<String>> searchIngredients(String query) =>
      _repo.searchIngredients(query);

  /// Throws ApiException.
  Future<PantryResult> fromPantry(
    List<String> ingredients, {
    bool staples = true,
  }) => _repo.fromPantry(ingredients, staples: staples);

  /// Throws ApiException.
  Future<List<DishSuggestion>> suggestDishes(List<String> ingredients) =>
      _repo.suggestDishes(ingredients);

  /// Throws ApiException.
  Future<RecipeDetail> linkIngredient(String id, int index, String? name) =>
      _repo.linkIngredient(id, index, name);

  Future<RecipeDetail> setIngredientOptional(
    String id,
    int index,
    bool optional,
  ) => _repo.setIngredientOptional(id, index, optional);

  /// Throws ApiException. The book list is reloaded: the name or counts may have changed.
  Future<RecipeDetail> create({
    required String name,
    required List<String> ingredients,
    required List<String> steps,
    Map<int, bool> optional = const {},
    Map<int, PickRef?> picks = const {},
    int? servings,
  }) async {
    final saved = await _repo.create(
      name: name,
      ingredients: ingredients,
      steps: steps,
      optional: optional,
      picks: picks,
      servings: servings,
    );
    unawaited(load());
    return saved;
  }

  Future<RecipeDetail> edit(
    String id, {
    required String name,
    required List<String> ingredients,
    required List<String> steps,
    Map<int, bool> optional = const {},
    Map<int, PickRef?> picks = const {},
    int? servings,
  }) async {
    final saved = await _repo.edit(
      id,
      name: name,
      ingredients: ingredients,
      steps: steps,
      optional: optional,
      picks: picks,
      servings: servings,
    );
    unawaited(load());
    return saved;
  }

  /// The recipe editor's picker. Throws ApiException.
  Future<PickChoices> picks({String? ingredient, String? query}) =>
      _repo.picks(ingredient: ingredient, query: query);

  /// Throws ApiException.
  Future<void> suggestPick(String id, String line, String name) =>
      _repo.suggestPick(id, line, name);

  /// Throws ApiException.
  Future<({List<Recipe> recipes, String? next})> community({
    String? query,
    String? cursor,
    int? limit,
  }) => _repo.community(query: query, cursor: cursor, limit: limit);

  /// Throws ApiException.
  Future<({List<Dish> dishes, String? next})> dishes({
    String? query,
    String? cursor,
    int? limit,
  }) => _repo.dishes(query: query, cursor: cursor, limit: limit);

  /// Throws ApiException. The copy is the user's: their list is reloaded.
  Future<RecipeDetail> copy(String id) async {
    final copy = await _repo.copy(id);
    unawaited(load());
    return copy;
  }

  /// Throws ApiException (name_required, not_in_family).
  Future<RecipeDetail> setVisibility(
    String id,
    RecipeVisibility visibility,
  ) async {
    final saved = await _repo.setVisibility(id, visibility);
    unawaited(load());
    return saved;
  }

  /// Throws ApiException.
  Future<void> report(String id, String reason, {String? note}) =>
      _repo.report(id, reason, note: note);

  /// Throws ApiException; the detail page shows it.
  Future<void> remove(String id) async {
    await _repo.delete(id);
    removed.value = id;
    _recipes = _recipes.where((r) => r.id != id).toList();
    notifyListeners();
  }
}
