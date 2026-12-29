import 'dart:typed_data';

import 'recipe.dart';
import 'recipe_variant.dart';

/// The user's imported recipes. Every method throws ApiException (core/network) on failure.
abstract interface class RecipesRepository {
  /// Newest first. [family] = the other family members' family recipes.
  Future<List<Recipe>> list({bool family = false});

  /// Public recipes, newest first, 20 a page; pass the last page's next as [cursor].
  Future<({List<Recipe> recipes, String? next})> community({
    String? query,
    String? cursor,
    int? limit,
  });

  /// The seeded catalogue dishes, by name, a page at a time (cursor = the last page's next).
  Future<({List<Dish> dishes, String? next})> dishes({
    String? query,
    String? cursor,
    int? limit,
  });

  /// "Make my copy": the caller's own, editable copy.
  Future<RecipeDetail> copy(String id);

  /// The owner's choice. public needs a name (409 name_required); family needs a family.
  Future<RecipeDetail> setVisibility(String id, RecipeVisibility visibility);

  /// Reasons: copyright, spam, offensive, wrong_info, other.
  Future<void> report(String id, String reason, {String? note});

  Future<RecipeDetail> get(String id);

  /// Other web recipes for a catalogue dish, best match first (empty until the owner finds them).
  Future<List<RecipeVariant>> variants(String id);

  /// Takes the recipe off this user's book.
  Future<void> delete(String id);

  /// Readable recipes ranked by what the user still lacks, from what they have (cook now first, then 1-3 missing).
  /// [staples] = salt, sugar, cooking oil and water count as owned.
  Future<PantryResult> fromPantry(
    List<String> ingredients, {
    bool staples = true,
  });

  /// Nothing fits: up to 3 dish names AI makes from [ingredients] (no steps). Throws `suggest_limit` (10 a day).
  Future<List<DishSuggestion>> suggestDishes(List<String> ingredients);

  /// Catalogue ingredient names matching [query] (2+ characters).
  Future<List<String>> searchIngredients(String query);

  /// Links ingredient line [index] to the catalogue ingredient [name] (null = unlink); returns the updated recipe.
  Future<RecipeDetail> linkIngredient(String id, int index, String? name);

  /// Marks line [index] optional (or needed again). Own recipes; the owner also catalogue dishes.
  Future<RecipeDetail> setIngredientOptional(
    String id,
    int index,
    bool optional,
  );

  /// A recipe typed from scratch (one line per ingredient and per step); returns it.
  /// [optional]: line index -> the editor's "optional" switch, sent only for those lines (it then wins over the
  /// line's own words); others are read as before.
  Future<RecipeDetail> create({
    required String name,
    required List<String> ingredients,
    required List<String> steps,
    Map<int, bool> optional = const {},
    Map<int, PickRef?> picks = const {},
    int? servings,
  });

  /// The owner's photo from a local jpeg/png/webp file (5 MB max); returns the recipe with its new cover.
  Future<RecipeDetail> setCover(String id, String path);

  Future<void> removeCover(String id);

  /// The photo's bytes; null = none. [cover] is the recipe's cover id (a new one per upload, so a cache never goes stale).
  Future<Uint8List?> cover(String id, String cover, {bool small = false});

  /// Replaces the name, ingredient lines and steps; returns the saved recipe.
  /// [picks]: line index -> its product or brand (null = clear); a line left out keeps its own if unchanged.
  Future<RecipeDetail> edit(
    String id, {
    required String name,
    required List<String> ingredients,
    required List<String> steps,
    Map<int, bool> optional = const {},
    Map<int, PickRef?> picks = const {},
    int? servings,
  });

  /// The picker: [ingredient]'s products and brands whose name has [query] (2+ letters).
  Future<PickChoices> picks({String? ingredient, String? query});

  /// Asks the owner to add brand [name] for recipe [id]'s [line] (its text). Author only.
  Future<void> suggestPick(String id, String line, String name);
}
