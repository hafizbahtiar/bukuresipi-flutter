import 'package:bukuresipi_flutter/features/recipes/domain/recipe.dart';

import 'dart:async';

import 'package:bukuresipi_flutter/features/recipes/presentation/pages/recipe_edit_page.dart';
import 'package:bukuresipi_flutter/features/places/domain/report.dart';
import 'package:bukuresipi_flutter/features/places/presentation/widgets/report_review_sheet.dart';
import 'package:bukuresipi_flutter/features/places/presentation/widgets/place_report_sheet.dart';
import 'package:bukuresipi_flutter/features/owner/presentation/widgets/ingredient_gap_sheet.dart';
import 'package:bukuresipi_flutter/features/owner/presentation/widgets/catalogue_edit_sheet.dart';
import 'package:bukuresipi_flutter/features/owner/domain/owner.dart';
import 'package:bukuresipi_flutter/core/theme/app_theme.dart';
import 'package:bukuresipi_flutter/core/widgets/base.dart';
import 'package:bukuresipi_flutter/features/owner/domain/owner_repository.dart';
import 'package:bukuresipi_flutter/features/owner/presentation/widgets/message_sheet.dart';
import 'package:bukuresipi_flutter/features/places/domain/place.dart';
import 'package:bukuresipi_flutter/features/places/presentation/pages/branch_edit_page.dart';
import 'package:bukuresipi_flutter/features/places/presentation/pages/place_detail_page.dart';
import 'package:bukuresipi_flutter/features/places/presentation/pages/place_edit_page.dart';
import 'package:bukuresipi_flutter/features/places/presentation/places_controller.dart';
import 'package:bukuresipi_flutter/features/places/presentation/widgets/review_sheet.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/einvoice_details.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/receipts_repository.dart';
import 'package:bukuresipi_flutter/features/receipts/presentation/pages/einvoice_details_page.dart';
import 'package:bukuresipi_flutter/features/receipts/presentation/pages/meal_page.dart';
import 'package:bukuresipi_flutter/features/receipts/presentation/pages/receipt_page.dart';
import 'package:bukuresipi_flutter/features/recipes/presentation/recipes_controller.dart';
import 'package:bukuresipi_flutter/features/shares/domain/share_repository.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes.dart';
import '../../features/owner/owner_fixtures.dart';
import '../../features/places/places_fixtures.dart';
import '../../features/receipts/receipts_fixtures.dart';
import '../../features/recipes/recipes_fixtures.dart';
import '../../features/shares/presentation/share_intake_test.dart'
    show FakeShares;

/// Leaving a form with typed text asks first; an untouched one just closes.
void main() {
  late FakeReceipts receipts;

  Future<void> settle(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> open(WidgetTester t, Widget page, {bool sheet = false}) async {
    SharedPreferences.setMockInitialValues({});
    receipts = FakeReceipts()..answers = [receipt()];
    final places = PlacesController(FakePlaces()..places = [place()]);
    await places.load();
    final auth = AuthController(FakeAuthRepository()..session = true);
    await auth.restore();
    t.view.physicalSize = const Size(400, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () => sheet
                    ? showBaseSheet<void>(
                        c,
                        floating: false,
                        draggable: false,
                        builder: (_) => page,
                      )
                    : c.push('/x'),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        GoRoute(path: '/x', builder: (_, _) => page),
      ],
    );
    addTearDown(router.dispose);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ReceiptsRepository>.value(value: receipts),
          Provider<OwnerRepository>.value(value: FakeOwner()),
          Provider<EinvoiceDetailsStore>.value(value: FakeEinvoiceDetails()),
          Provider<ShareRepository>.value(value: FakeShares()),
          ChangeNotifierProvider.value(value: places),
          ChangeNotifierProvider(
            create: (_) => RecipesController(FakeRecipes()),
          ),
          ChangeNotifierProvider.value(value: auth),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await t.tap(find.text('open'));
    await settle(t);
  }

  final ask = find.text('Discard your unsaved changes?');
  Finder key(String k) => find.byKey(ValueKey(k));
  Finder first() => find.byType(TextField);

  final forms =
      <
        String,
        (Widget, bool, Finder Function(), Future<void> Function(WidgetTester)?)
      >{
        'place note': (
          const PlaceDetailPage(id: 'p-1'),
          false,
          first,
          (t) async {
            await t.tap(find.text('Your note').first);
            await settle(t);
          },
        ),
        'saved meal': (
          MealPage(
            meal: (
              id: 'm',
              eatenAt: DateTime(2026, 12, 23, 13),
              eatenKcal: 640,
              macros: null,
              items: const [
                (
                  name: 'Nasi',
                  eaten: 1,
                  kcal: 640,
                  kcalSource: 'ai',
                  carbsG: 1,
                  proteinG: 1,
                  fatG: 1,
                ),
              ],
            ),
          ),
          false,
          first,
          null,
        ),
        'receipt total': (
          const ReceiptPage(id: 'r-1'),
          false,
          () => key('receipt-total'),
          null,
        ),
        'e-invoice details': (
          const EinvoiceDetailsPage(),
          false,
          () => key('einvoice-name'),
          null,
        ),
        'edit place': (
          PlaceEditPage(restaurant: place().restaurant),
          false,
          () => key('place-name'),
          null,
        ),
        'edit branch': (
          BranchEditPage(
            placeId: 'p-1',
            branch: const Branch(id: 'b-1', lat: 3.123456789, lng: 101.7),
            canEditShared: false,
            onSave: (_, _) async {},
          ),
          false,
          () => key('branch-label'),
          null,
        ),
        'review': (
          ReviewSheet(
            initialStars: 4,
            initialText: null,
            onSave: (_, _, _) async {},
          ),
          true,
          first,
          null,
        ),
        'place report': (
          PlaceReportSheet(
            subject: ReportSubject.fromPlace(place()),
            onSubmit: (_) async {},
          ),
          true,
          () => key('report-maps-link'),
          null,
        ),
        'review report': (
          ReportReviewSheet(onSubmit: (_, _) async {}),
          true,
          first,
          null,
        ),
        'catalogue row': (
          const CatalogueEditSheet(
            kind: CatalogueKind.makers,
            row: CatalogueMaker(id: 1, name: 'Adabi'),
          ),
          true,
          () => key('catalogue-name'),
          null,
        ),
        'ingredient gap': (
          const IngredientGapSheet(
            gap: IngredientGap(
              key: 'minyak',
              recipeLines: 2,
              shoppingLines: 0,
              sample: '2 sudu minyak',
            ),
            categories: ['Minyak'],
          ),
          true,
          () => key('gap-name'),
          (t) async {
            await t.tap(key('gap-new'));
            await settle(t);
          },
        ),
        'owner message': (
          const MessageSheet(),
          true,
          () => key('message-title'),
          (t) async {
            await t.tap(key('tpl-7'));
            await settle(t);
          },
        ),
      };

  for (final MapEntry(key: name, value: (page, sheet, field, prepare))
      in forms.entries) {
    testWidgets('$name: back asks only once something was typed', (t) async {
      await open(t, page, sheet: sheet);
      await prepare?.call(t);
      expect(field(), findsOneWidget);
      await t.binding.handlePopRoute();
      await settle(t);
      expect(ask, findsNothing);
      expect(field(), findsNothing); // untouched: closed

      await t.tap(find.text('open'));
      await settle(t);
      await prepare?.call(t);
      await t.enterText(field(), '77');
      await t.pump();
      if (sheet) {
        // Pulling the sheet down must not skip the question either.
        await t.drag(field(), const Offset(0, 900), warnIfMissed: false);
        await settle(t);
        expect(field(), findsOneWidget);
        await t.tapAt(const Offset(200, 5));
      } else {
        await t.binding.handlePopRoute();
      }
      await settle(t);
      expect(ask, findsOneWidget);
      await t.tap(key('dialog-cancel'));
      await settle(t);
      expect(find.text('77'), findsOneWidget); // still there

      await t.binding.handlePopRoute();
      await settle(t);
      await t.tap(key('dialog-confirm'));
      await settle(t);
      expect(field(), findsNothing);
    });
  }

  testWidgets('a receipt is deleted only after a yes', (t) async {
    await open(t, const ReceiptPage(id: 'r-1'));
    await t.tap(find.byTooltip('Delete'));
    await settle(t);
    await t.tap(key('dialog-cancel'));
    await settle(t);
    expect(receipts.removed, isEmpty);
    await t.tap(find.byTooltip('Delete'));
    await settle(t);
    await t.tap(key('dialog-confirm'));
    await settle(t);
    expect(receipts.removed, ['r-1']);
    expect(find.byType(ReceiptPage), findsNothing);
  });

  /// Two pages deep: a second pop would close UNDER and show the first page.
  Future<void> openTwoDeep(
    WidgetTester t,
    Widget page, {
    ReceiptsRepository? receipts,
    FakeRecipes? recipes,
    bool sheet = false,
  }) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ReceiptsRepository>.value(value: receipts ?? FakeReceipts()),
          ChangeNotifierProvider(
            create: (_) => RecipesController(recipes ?? FakeRecipes()),
          ),
        ],
        child: MaterialApp(
          navigatorKey: nav,
          theme: AppTheme.light(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Text('FIRST'),
        ),
      ),
    );
    unawaited(
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('UNDER')),
        ),
      ),
    );
    await settle(t);
    unawaited(
      sheet
          ? showBaseSheet<void>(
              t.element(find.text('UNDER')),
              floating: false,
              draggable: false,
              builder: (_) => page,
            )
          : nav.currentState!.push(
              MaterialPageRoute<void>(builder: (_) => page),
            ),
    );
    await settle(t);
  }

  testWidgets('back while a recipe saves closes only the editor', (t) async {
    final recipes = _SlowRecipes()..detailResult = recipeDetail();
    await openTwoDeep(
      t,
      RecipeEditPage(recipe: recipeDetail()),
      recipes: recipes,
    );
    await t.tap(key('recipe-save'));
    await t.pump();
    await t.binding.handlePopRoute();
    await settle(t);
    recipes.gate.complete();
    await t.pumpAndSettle();
    expect(recipes.edited, hasLength(1));
    expect(find.text('UNDER'), findsOneWidget);
  });

  testWidgets('back while a meal is deleted closes only the meal', (t) async {
    final slow = _SlowReceipts();
    await openTwoDeep(t, forms['saved meal']!.$1, receipts: slow);
    await t.tap(key('meal-delete'));
    await settle(t);
    await t.tap(key('dialog-confirm'));
    await settle(t);
    await t.binding.handlePopRoute();
    await settle(t);
    slow.gate.complete();
    await t.pumpAndSettle();
    expect(slow.removedMeals, ['m']);
    expect(find.text('UNDER'), findsOneWidget);
  });

  testWidgets(
    'a save that ends while its sheet slides away closes nothing more',
    (t) async {
      final gate = Completer<void>();
      var sent = 0;
      await openTwoDeep(
        t,
        ReviewSheet(
          initialStars: 4,
          initialText: 'Sedap',
          onSave: (_, _, _) {
            sent++;
            return gate.future;
          },
        ),
        sheet: true,
      );
      await t.tap(find.widgetWithText(FilledButton, 'Save'));
      await t.pump();
      await t.binding.handlePopRoute();
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(find.byType(ReviewSheet), findsOneWidget); // still sliding
      expect(sent, 1);
      gate.complete();
      await t.pumpAndSettle();
      expect(find.byType(ReviewSheet), findsNothing);
      expect(find.text('UNDER'), findsOneWidget);
    },
  );
}

class _SlowRecipes extends FakeRecipes {
  final gate = Completer<void>();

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
    await gate.future;
    return super.edit(
      id,
      name: name,
      ingredients: ingredients,
      steps: steps,
      optional: optional,
      picks: picks,
      servings: servings,
    );
  }
}

class _SlowReceipts extends FakeReceipts {
  final gate = Completer<void>();

  @override
  Future<void> removeMeal(String id) async {
    await gate.future;
    return super.removeMeal(id);
  }
}
