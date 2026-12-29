import 'dart:async';

import 'dart:typed_data';

import 'package:bukuresipi_flutter/features/recipes/domain/recipe_variant.dart';
import 'package:bukuresipi_flutter/features/recipes/domain/recipe.dart';
import 'package:bukuresipi_flutter/features/recipes/domain/recipes_repository.dart';

const recipeJson = {
  'id': 'r-1',
  'name': 'Nasi Lemak Ayam',
  'sourceUrl': 'https://www.tiktok.com/@makan/video/1',
  'missing': <String>[],
  'createdAt': '2026-11-02 12:00:00',
  'ingredientCount': 2,
  'stepCount': 2,
};

const recipeDetailJson = {
  'id': 'r-1',
  'name': 'Nasi Lemak Ayam',
  'sourceUrl': 'https://www.tiktok.com/@makan/video/1',
  'missing': ['steps'],
  'createdAt': '2026-11-02 12:00:00',
  'ingredients': [
    {'name': 'Ayam', 'rawText': '500g ayam', 'quantity': '500', 'unit': 'g'},
    {
      'name': null,
      'rawText': 'sedikit bahan rahsia',
      'quantity': null,
      'unit': null,
    },
  ],
  'steps': [
    {'stepNo': 1, 'instruction': 'Goreng ayam hingga masak.'},
  ],
};

Recipe recipe({
  String id = 'r-1',
  String name = 'Nasi Lemak Ayam',
  List<String> missing = const [],
  int ingredientCount = 2,
  int stepCount = 2,
}) => Recipe(
  id: id,
  name: name,
  createdAt: DateTime.utc(2026, 11, 3),
  sourceUrl: 'https://www.tiktok.com/@makan/video/1',
  missing: missing,
  ingredientCount: ingredientCount,
  stepCount: stepCount,
);

RecipeDetail recipeDetail({
  List<String> missing = const ['steps'],
  List<RecipeStep> steps = const [
    RecipeStep(stepNo: 1, instruction: 'Goreng ayam hingga masak.'),
  ],
  List<RecipeAllergen> allergens = const [],
  List<RecipeIngredient>? ingredients,
  bool canEdit = true,
  RecipeVisibility visibility = RecipeVisibility.private,
  RecipeOwner? owner,
  RecipeSourceType sourceType = RecipeSourceType.link,
  String sourceUrl = 'https://www.tiktok.com/@makan/video/1',
  String? cover,
  String id = 'r-1',
  String name = 'Nasi Lemak Ayam',
  int? servings,
}) => RecipeDetail(
  servings: servings,
  cover: cover,
  sourceType: sourceType,
  canEdit: canEdit,
  visibility: visibility,
  owner: owner,
  id: id,
  name: name,
  createdAt: DateTime.utc(2026, 11, 2),
  sourceUrl: sourceUrl,
  missing: missing,
  ingredients:
      ingredients ??
      const [
        RecipeIngredient(
          name: 'Ayam',
          rawText: '500g ayam',
          quantity: '500',
          unit: 'g',
        ),
        RecipeIngredient(rawText: 'sedikit bahan rahsia'),
      ],
  steps: steps,
  allergens: allergens,
  uncheckedIngredients: 1,
);

class FakeRecipes implements RecipesRepository {
  List<PantryMatch> pantryAnswer = const [];
  List<String> pantryUnrecognised = const [];
  final pantryAsked = <(List<String>, bool)>[];
  List<DishSuggestion> dishAnswer = const [];
  Object? dishError;
  final dishesAsked = <List<String>>[];

  @override
  Future<List<DishSuggestion>> suggestDishes(List<String> ingredients) async {
    dishesAsked.add(ingredients);
    if (dishError case final e?) throw e;
    return dishAnswer;
  }

  @override
  Future<PantryResult> fromPantry(
    List<String> ingredients, {
    bool staples = true,
  }) async {
    pantryAsked.add((ingredients, staples));
    return (items: pantryAnswer, unrecognised: pantryUnrecognised);
  }

  final covers = <(String, String)>[];
  final coversRemoved = <String>[];

  @override
  Future<RecipeDetail> setCover(String id, String path) async {
    covers.add((id, path));
    return detailResult!;
  }

  @override
  Future<void> removeCover(String id) async => coversRemoved.add(id);

  @override
  Future<Uint8List?> cover(
    String id,
    String cover, {
    bool small = false,
  }) async => null;

  List<Recipe> recipes = [];
  RecipeDetail? detailResult;
  List<RecipeVariant> variantList = const [];

  @override
  Future<List<RecipeVariant>> variants(String id) async => variantList;
  Object? error;
  Object? detailError;
  final deleted = <String>[];

  List<Recipe> family = [];
  List<Recipe> communityList = [];

  /// While set and not completed, community / dishes answers wait for it (a slow network).
  Completer<void>? communityGate;
  int communityAsks = 0;
  Completer<void>? dishesGate;
  List<Dish> dishList = [];
  final copied = <String>[];
  final visibilities = <(String, RecipeVisibility)>[];
  final reports = <(String, String)>[];

  @override
  Future<List<Recipe>> list({bool family = false}) async {
    if (!family) lists++;
    final snapshot = family ? this.family : recipes;
    final h = family ? null : hold;
    if (h != null) {
      hold = null;
      await h.future;
    }
    if (error != null) throw error!;
    return snapshot;
  }

  /// How many times the user's own list was asked; [hold] keeps its next answer waiting until completed.
  int lists = 0;
  Completer<void>? hold;

  @override
  Future<({List<Recipe> recipes, String? next})> community({
    String? query,
    String? cursor,
    int? limit,
  }) async {
    communityAsks++;
    await communityGate?.future;
    return (
      recipes: communityList
          .where(
            (r) =>
                query == null ||
                r.name.toLowerCase().contains(query.toLowerCase()),
          )
          .toList(),
      next: null,
    );
  }

  @override
  Future<({List<Dish> dishes, String? next})> dishes({
    String? query,
    String? cursor,
    int? limit,
  }) async {
    await dishesGate?.future;
    return (
      dishes: dishList
          .where(
            (d) =>
                query == null ||
                d.name.toLowerCase().contains(query.toLowerCase()),
          )
          .toList(),
      next: null,
    );
  }

  @override
  Future<RecipeDetail> copy(String id) async {
    copied.add(id);
    return detailResult!;
  }

  @override
  Future<RecipeDetail> setVisibility(
    String id,
    RecipeVisibility visibility,
  ) async {
    if (error != null) throw error!;
    visibilities.add((id, visibility));
    return detailResult!;
  }

  @override
  Future<void> report(String id, String reason, {String? note}) async =>
      reports.add((id, reason));

  /// While set and not completed, the recipe detail waits for it (the page still loading).
  Completer<void>? detailGate;

  int detailCalls = 0;
  @override
  Future<RecipeDetail> get(String id) async {
    detailCalls++;
    await detailGate?.future;
    if (detailError != null) throw detailError!;
    return detailResult!;
  }

  @override
  Future<void> delete(String id) async {
    if (error != null) throw error!;
    deleted.add(id);
  }

  List<String> ingredientNames = const ['Susu segar', 'Susu pekat'];
  final linked = <(String, int, String?)>[];

  @override
  Future<List<String>> searchIngredients(String query) async => ingredientNames;

  @override
  Future<RecipeDetail> linkIngredient(
    String id,
    int index,
    String? name,
  ) async {
    linked.add((id, index, name));
    return detailResult!;
  }

  final optionalSet = <(String, int, bool)>[];
  @override
  Future<RecipeDetail> setIngredientOptional(
    String id,
    int index,
    bool optional,
  ) async {
    optionalSet.add((id, index, optional));
    return detailResult!;
  }

  final edited = <(String, String, List<String>, List<String>)>[];

  /// The optional switches sent with each create/edit, in order.
  final optionals = <Map<int, bool>>[];

  /// The picks sent with each create/edit, in order.
  final picksSent = <Map<int, PickRef?>>[];

  /// The picker's answer, and each (ingredient, query) asked.
  PickChoices pickAnswer = (products: const [], brands: const []);
  final picksAsked = <(String?, String?)>[];
  Object? picksError;

  @override
  Future<PickChoices> picks({String? ingredient, String? query}) async {
    picksAsked.add((ingredient, query));
    if (picksError case final e?) throw e;
    return pickAnswer;
  }

  /// (recipe id, line, name) per suggestion sent.
  final suggestions = <(String, String, String)>[];
  Object? suggestError;

  @override
  Future<void> suggestPick(String id, String line, String name) async {
    if (suggestError case final e?) throw e;
    suggestions.add((id, line, name));
  }

  final created = <(String, List<String>, List<String>)>[];

  final servingsSent = <int?>[];

  @override
  Future<RecipeDetail> create({
    required String name,
    required List<String> ingredients,
    required List<String> steps,
    Map<int, bool> optional = const {},
    Map<int, PickRef?> picks = const {},
    int? servings,
  }) async {
    picksSent.add(picks);
    created.add((name, ingredients, steps));
    servingsSent.add(servings);
    optionals.add(optional);
    return detailResult!;
  }

  @override
  Future<RecipeDetail> edit(
    String id, {
    required String name,
    required List<String> ingredients,
    required List<String> steps,
    Map<int, bool> optional = const {},
    Map<int, PickRef?> picks = const {},
    int? servings,
  }) async {
    picksSent.add(picks);
    edited.add((id, name, ingredients, steps));
    servingsSent.add(servings);
    optionals.add(optional);
    return detailResult!;
  }
}
