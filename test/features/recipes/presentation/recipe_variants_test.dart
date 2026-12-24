import 'package:bukuresipi_flutter/core/theme/app_theme.dart';
import 'package:bukuresipi_flutter/features/owner/domain/owner_repository.dart';
import 'package:bukuresipi_flutter/features/recipes/domain/recipe.dart';
import 'package:bukuresipi_flutter/features/recipes/domain/recipe_variant.dart';
import 'package:bukuresipi_flutter/features/recipes/presentation/recipes_controller.dart';
import 'package:bukuresipi_flutter/features/recipes/presentation/widgets/recipe_variants.dart';
import 'package:bukuresipi_flutter/features/shares/domain/share_repository.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../owner/owner_fixtures.dart';
import '../../shares/presentation/share_intake_test.dart' show FakeShares;
import '../recipes_fixtures.dart';

const kampung = RecipeVariant(
  id: 'v1',
  url: 'https://masak.example.my/kari-ayam',
  title: 'Kari Ayam Kampung',
  site: 'masak.example.my',
  lang: 'ms',
  match: 0.9,
  stepCount: 7,
  ingredients: [
    VariantIngredient(text: '1 ekor ayam', name: 'Ayam', confidence: 1),
    VariantIngredient(
      text: '400 ml coconut milk',
      name: 'Santan',
      confidence: 0.82,
    ),
    VariantIngredient(text: 'For the paste:'),
  ],
  adds: ['Kunyit'],
  lacks: ['Serai'],
);

final dish = RecipeDetail(
  id: 'd-1',
  name: 'Kari Ayam',
  createdAt: DateTime(2026),
  ingredients: const [
    RecipeIngredient(name: 'Ayam'),
    RecipeIngredient(name: 'Serai'),
  ],
  steps: const [],
);

Future<({FakeOwner owner, FakeShares shares, FakeRecipes recipes})> pump(
  WidgetTester t, {
  required bool owner,
  List<RecipeVariant> stored = const [],
}) async {
  final recipes = FakeRecipes()
    ..variantList = stored
    ..detailResult = dish;
  final ownerRepo = FakeOwner()..foundVariants = const [kampung];
  final shares = FakeShares();
  await t.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: RecipesController(recipes)),
        Provider<OwnerRepository>.value(value: ownerRepo),
        Provider<ShareRepository>.value(value: shares),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ms')],
        home: Scaffold(
          body: SingleChildScrollView(
            child: RecipeVariants(
              recipe: dish,
              owner: owner,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return (owner: ownerRepo, shares: shares, recipes: recipes);
}

void main() {
  testWidgets('a user sees nothing until variants exist', (t) async {
    await pump(t, owner: false);
    expect(find.text('Recipe variants'), findsNothing);
  });

  testWidgets(
    'a variant shows its match, site, language, steps and ingredient difference',
    (t) async {
      await pump(t, owner: false, stored: const [kampung]);
      expect(find.text('Recipe variants'), findsOneWidget);
      expect(find.text('Find variants'), findsNothing);
      expect(find.text('90%'), findsOneWidget);
      expect(find.text('masak.example.my · MS · 7 steps'), findsOneWidget);
      expect(find.textContaining('+ kunyit'), findsOneWidget);
      expect(find.textContaining('− serai'), findsOneWidget);
    },
  );

  testWidgets(
    'the sheet lists each line with its link and certainty; Save sends the link to the book',
    (t) async {
      final fakes = await pump(t, owner: false, stored: const [kampung]);
      await t.tap(find.text('Kari Ayam Kampung'));
      await t.pumpAndSettle();
      expect(find.text('ayam'), findsOneWidget); // certain: no %
      expect(find.text('santan · 82% sure'), findsOneWidget);
      expect(find.text('not in the catalogue'), findsOneWidget);
      expect(find.text('7 steps, on the recipe\'s page'), findsOneWidget);
      await t.tap(find.text('Save to my collection'));
      await t.pumpAndSettle();
      expect(fakes.shares.sent, ['link:https://masak.example.my/kari-ayam']);
    },
  );

  testWidgets('the owner finds variants', (t) async {
    final fakes = await pump(t, owner: true);
    expect(find.textContaining('No variants yet'), findsOneWidget);
    await t.tap(find.text('Find variants'));
    await t.pumpAndSettle();
    expect(fakes.owner.variantSearches, ['d-1']);
    expect(find.text('Kari Ayam Kampung'), findsOneWidget);
    expect(find.text('1 variant found'), findsOneWidget);
  });

  testWidgets(
    'the owner sees a line most variants leave out and marks it optional',
    (t) async {
      const other = RecipeVariant(
        id: 'v2',
        url: 'https://b.example.my/kari',
        site: 'b.example.my',
        match: 0.8,
        stepCount: 0,
        ingredients: [],
      );
      final fakes = await pump(t, owner: true, stored: const [kampung, other]);
      expect(find.text('Often left out'), findsOneWidget);
      expect(find.text('serai'), findsOneWidget);
      expect(find.text('Left out by 1 of 2 variants'), findsOneWidget);
      await t.tap(find.text('Mark optional'));
      await t.pumpAndSettle();
      expect(fakes.recipes.optionalSet, [('d-1', 1, true)]);
    },
  );

  testWidgets('a user is not offered optional candidates', (t) async {
    await pump(t, owner: false, stored: const [kampung, kampung]);
    expect(find.text('Often left out'), findsNothing);
  });
}
