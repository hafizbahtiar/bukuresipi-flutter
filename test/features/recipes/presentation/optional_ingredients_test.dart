import 'package:bukuresipi_flutter/features/recipes/domain/recipe.dart';
import 'package:bukuresipi_flutter/features/recipes/presentation/pages/recipe_detail_page.dart';
import 'package:bukuresipi_flutter/features/recipes/presentation/recipes_controller.dart';
import 'package:bukuresipi_flutter/features/shopping/presentation/shopping_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shopping/shopping_fixtures.dart';
import '../recipes_fixtures.dart';
import 'recipe_pages_test.dart' show app;

const _lines = [
  RecipeIngredient(name: 'Beras putih', rawText: '2 cawan beras putih'),
  RecipeIngredient(
    name: 'Kacang tanah',
    rawText: 'kacang tanah (jika suka)',
    optional: true,
  ),
];

void main() {
  late FakeRecipes repo;
  late FakeShopping shop;
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pump(WidgetTester t, RecipeDetail detail) async {
    repo = FakeRecipes()..detailResult = detail;
    shop = FakeShopping();
    await t.pumpWidget(
      app(
        providers: [
          ChangeNotifierProvider.value(value: RecipesController(repo)),
          ChangeNotifierProvider.value(value: ShoppingController(shop)),
        ],
        home: const RecipeDetailPage(id: 'r-1'),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'an optional line is tagged; its allergen is still listed, as "only if you add it"',
    (t) async {
      await pump(
        t,
        recipeDetail(
          ingredients: _lines,
          allergens: const [
            RecipeAllergen(
              name: 'Kacang tanah',
              ingredients: ['Kacang tanah'],
              optionalOnly: true,
            ),
          ],
        ),
      );
      expect(find.text('Optional'), findsOneWidget);
      // The allergens are their own section (a tab here).
      await t.tap(find.byKey(const ValueKey('recipe-tab-others')));
      await t.pumpAndSettle();
      expect(find.textContaining('only if you add it'), findsOneWidget);
    },
  );

  testWidgets('the line sheet flips the optional mark', (t) async {
    await pump(t, recipeDetail(ingredients: _lines));
    await t.tap(find.textContaining('Beras putih'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('ingredient-optional')));
    await t.pumpAndSettle();
    expect(repo.optionalSet, [('r-1', 0, true)]);
    expect(repo.linked, isEmpty); // the link is left alone
  });

  Future<void> add(WidgetTester t) async {
    await t.tap(find.byKey(const ValueKey('recipe-add-to-list')));
    await t.pumpAndSettle();
  }

  testWidgets('Add to shopping list sits in Ingredients, not behind ⋮', (
    t,
  ) async {
    await pump(t, recipeDetail(ingredients: _lines));
    expect(find.byKey(const ValueKey('recipe-add-to-list')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('more-menu')));
    await t.pumpAndSettle();
    // The button's own label only: the menu adds no second one.
    expect(find.text('Add to shopping list'), findsOneWidget);
  });

  testWidgets(
    'optional lines: one sheet, only what is needed unless switched on; closing adds nothing',
    (t) async {
      await pump(t, recipeDetail(ingredients: _lines));
      await add(t);
      expect(find.text('Add the optional ingredient too'), findsOneWidget);
      // Only the question that applies: no family, no kitchen list.
      expect(find.byKey(const ValueKey('add-list')), findsNothing);
      expect(find.byKey(const ValueKey('add-skip-have')), findsNothing);
      await t.tap(find.byKey(const ValueKey('add-confirm')));
      await t.pumpAndSettle();
      expect(shop.skippedOptional, [true]);

      await add(t);
      await t.tap(find.byKey(const ValueKey('add-optional')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('add-confirm')));
      await t.pumpAndSettle();
      expect(shop.skippedOptional, [true, false]);

      await add(t);
      await t.tapAt(const Offset(5, 5)); // outside the sheet
      await t.pumpAndSettle();
      expect(shop.skippedOptional, [true, false]);
    },
  );

  testWidgets('Add to list sends Serves N only when it was changed', (t) async {
    await pump(t, recipeDetail(servings: 4));
    await add(t);
    await t.tap(find.byKey(const ValueKey('recipe-serves-more')));
    await t.pump();
    await add(t);
    expect(shop.servingsAsked, [null, 5]);
  });

  testWidgets('nothing to ask: one tap adds, and the note opens the list', (
    t,
  ) async {
    await pump(t, recipeDetail());
    await add(t);
    expect(shop.skippedOptional, [false]);
    expect(find.byKey(const ValueKey('add-confirm')), findsNothing);
    expect(find.text('Open list'), findsOneWidget);
  });

  testWidgets('a kitchen list on the phone: left out unless switched off', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({
      'pantry.ingredients': ['Beras putih', 'Garam'],
    });
    await pump(t, recipeDetail());
    await add(t);
    expect(find.text("Leave out what's in my kitchen"), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('add-confirm')));
    await t.pumpAndSettle();
    await add(t);
    await t.tap(find.byKey(const ValueKey('add-skip-have')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('add-confirm')));
    await t.pumpAndSettle();
    expect(shop.haves, [
      ['Beras putih', 'Garam'],
      <String>[],
    ]);
  });

  testWidgets(
    'a line with products opens them; my brand for it is tagged; choosing one reads the recipe again',
    (t) async {
      await pump(
        t,
        recipeDetail(
          ingredients: const [
            RecipeIngredient(
              name: 'Beras putih',
              rawText: '2 cawan beras putih',
              hasProducts: true,
              myBrand: 'Jati',
            ),
            RecipeIngredient(name: 'Garam', rawText: 'garam'),
          ],
        ),
      );
      expect(find.text('Your brand: Jati'), findsOneWidget);
      expect(find.byKey(const ValueKey('recipe-products-1')), findsNothing);
      final reads = repo.detailCalls;
      await t.tap(find.byKey(const ValueKey('recipe-products-0')));
      await t.pumpAndSettle();
      expect(find.text('Products: Beras putih'), findsOneWidget);
      await t.tap(
        find.byKey(
          const ValueKey('product-Beras Super Special Tempatan Jati 5kg'),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('brand-avoid')));
      await t.pumpAndSettle();
      expect(shop.brandCalls, ['avoid Jati']);
      expect(repo.detailCalls, reads + 1);
    },
  );

  testWidgets(
    'a picked line shows its product; Avoided when avoided; Your brand only when different',
    (t) async {
      await pump(
        t,
        recipeDetail(
          ingredients: const [
            RecipeIngredient(
              name: 'Santan',
              rawText: '200 ml santan',
              myBrand: 'Ayam Brand',
              pick: LinePick(
                kind: 'product',
                id: 7,
                name: 'Kara UHT 200ml',
                brand: 'Kara',
                maker: 'Kara Marketing',
                country: 'Malaysia',
                avoided: true,
              ),
            ),
            RecipeIngredient(
              name: 'Kicap',
              rawText: 'kicap',
              myBrand: 'Adabi',
              pick: LinePick(
                kind: 'brand',
                id: 3,
                name: 'Adabi',
                brand: 'Adabi',
              ),
            ),
          ],
        ),
      );
      expect(find.text('Kara UHT 200ml'), findsOneWidget);
      expect(find.text('Kara · Kara Marketing · Malaysia'), findsOneWidget);
      expect(find.text('Avoided'), findsOneWidget);
      expect(find.text('Your brand: Ayam Brand'), findsOneWidget);
      expect(find.text('Any Adabi'), findsOneWidget);
      expect(
        find.text('Your brand: Adabi'),
        findsNothing,
      ); // the pick is theirs already
    },
  );
}
