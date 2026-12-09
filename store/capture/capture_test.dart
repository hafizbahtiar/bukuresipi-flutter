// Renders real Bukuresipi widgets with local sample data for design review.
// Run: flutter test store/capture/capture_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bukuresipi_flutter/core/theme/app_theme.dart';
import 'package:bukuresipi_flutter/core/network/update_gate.dart';
import 'package:bukuresipi_flutter/core/widgets/wide_page.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/home/presentation/pages/feed_page.dart';
import 'package:bukuresipi_flutter/features/home/presentation/receipts_tab.dart';
import 'package:bukuresipi_flutter/features/home/presentation/widgets/floating_nav.dart';
import 'package:bukuresipi_flutter/features/places/presentation/pages/places_list_page.dart';
import 'package:bukuresipi_flutter/features/places/presentation/pages/place_detail_page.dart';
import 'package:bukuresipi_flutter/features/places/presentation/places_controller.dart';
import 'package:bukuresipi_flutter/features/places/domain/place.dart';
import 'package:bukuresipi_flutter/features/places/domain/nearby_branch.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/einvoice_details.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/receipts_repository.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/receipt.dart';
import 'package:bukuresipi_flutter/features/receipts/presentation/pages/receipt_page.dart';
import 'package:bukuresipi_flutter/features/recipes/domain/recipe.dart';
import 'package:bukuresipi_flutter/features/recipes/presentation/pages/pantry_page.dart';
import 'package:bukuresipi_flutter/features/recipes/presentation/pages/recipe_detail_page.dart';
import 'package:bukuresipi_flutter/features/recipes/presentation/recipes_controller.dart';
import 'package:bukuresipi_flutter/features/shares/domain/share_repository.dart';
import 'package:bukuresipi_flutter/features/shares/presentation/recent_shares.dart';
import 'package:bukuresipi_flutter/features/shopping/domain/shopping.dart';
import 'package:bukuresipi_flutter/features/shopping/presentation/pages/shopping_page.dart';
import 'package:bukuresipi_flutter/features/shopping/presentation/shopping_controller.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/fakes.dart';
import '../../test/features/places/places_fixtures.dart';
import '../../test/features/receipts/receipts_fixtures.dart';
import '../../test/features/recipes/recipes_fixtures.dart';
import '../../test/features/shares/presentation/share_intake_test.dart'
    show FakeShares;
import '../../test/features/shopping/shopping_fixtures.dart';

class SampleRecipes extends FakeRecipes {
  SampleRecipes(this.ayam, this.telur);
  final Uint8List ayam, telur;
  @override
  Future<Uint8List?> cover(String id, String cover) async =>
      id == 'telur' ? telur : ayam;
}

class SamplePlaces extends FakePlaces {
  SamplePlaces(this.photo);
  final Uint8List photo;
  @override
  Future<Uint8List?> placeCover(String id, String cover) async => photo;
}

Future<void> loadLocalFont(String family, String file) async {
  final bytes = await File(file).readAsBytes();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
}

ThemeData previewTheme() {
  const nb = Notebook.light;
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF2F6B3B))
      .copyWith(
        primary: nb.pandan,
        onPrimary: nb.paper,
        surface: nb.paper,
        onSurface: nb.ink,
        onSurfaceVariant: nb.inkSoft,
        outline: nb.rule,
        outlineVariant: nb.line,
        surfaceContainerLow: nb.mist,
        surfaceContainer: nb.mist,
        secondary: nb.kunyit,
      );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Familjen',
    scaffoldBackgroundColor: nb.paper,
  );
  return base.copyWith(
    extensions: [
      nb.copyWith(
        hand: const TextStyle(
          fontFamily: 'Caveat',
          color: Color(0xFF1F4A29),
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: nb.line),
      ),
    ),
  );
}

Widget navShell(Widget page, {int selected = 0, bool showNav = true}) =>
    LayoutBuilder(
      builder: (context, size) {
        if (!showNav) return page;
        final rail = size.maxWidth >= 600;
        final bar = FloatingNav(
          vertical: rail,
          selected: selected,
          onSelected: (_) {},
          addLabel: 'Add',
          onAdd: () {},
          items: const [
            NavItem(Icons.home_outlined, Icons.home_rounded, 'Home'),
            NavItem(Icons.map_outlined, Icons.map_rounded, 'Map'),
            NavItem(
              Icons.receipt_long_outlined,
              Icons.receipt_long,
              'Receipts',
            ),
            NavItem(
              Icons.account_circle_outlined,
              Icons.account_circle_rounded,
              'Account',
            ),
          ],
        );
        return rail
            ? Scaffold(
                body: Row(
                  children: [
                    ColoredBox(
                      color: const Color(0xFFEDF4EC),
                      child: Center(child: bar),
                    ),
                    Expanded(child: page),
                  ],
                ),
              )
            : Scaffold(extendBody: true, body: page, bottomNavigationBar: bar);
      },
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadLocalFont(
      'Familjen',
      'store/screens/assets/fonts/FamiljenGrotesk.ttf',
    );
    await loadLocalFont(
      'Ahem',
      'store/screens/assets/fonts/FamiljenGrotesk.ttf',
    );
    await loadLocalFont('Caveat', 'store/screens/assets/fonts/Caveat.ttf');
    final loader = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await loader.load();
  });

  for (final lang in ['ms', 'en']) {
    for (final device in ['phone', 'tablet']) {
      testWidgets('render $lang $device', (t) async {
        final phone = device == 'phone';
        final en = lang == 'en';
        t.view.devicePixelRatio = phone ? 3 : 1.5;
        t.view.physicalSize = phone
            ? const Size(1170, 2532)
            : const Size(1920, 1200);
        addTearDown(t.view.reset);
        // This file is a Flutter widget test, kept under store/ as a capture tool.
        // ignore: invalid_use_of_visible_for_testing_member
        SharedPreferences.setMockInitialValues({
          'pantry.ingredients': en
              ? ['Chicken', 'Onion', 'Tomato']
              : ['Ayam', 'Bawang', 'Tomato'],
        });
        final photo = File('store/screens/assets/sample-ayam.png')
            .readAsBytesSync();
        final telur = File('store/screens/assets/sample-telur.png')
            .readAsBytesSync();
        final kedai = File('store/screens/assets/sample-kedai.png')
            .readAsBytesSync();
        final recipesRepo = SampleRecipes(photo, telur)
          ..recipes = [
            Recipe(
              id: 'ayam',
              name: 'Ayam Masak Merah',
              createdAt: DateTime(2026, 11, 3),
              ingredientCount: 8,
              stepCount: 4,
              cover: 'sample',
            ),
            Recipe(
              id: 'telur',
              name: 'Telur Masak Kicap',
              createdAt: DateTime(2026, 11, 3),
              ingredientCount: 5,
              stepCount: 3,
              cover: 'sample-telur',
            ),
          ]
          ..communityList = [
            Recipe(
              id: 'ayam',
              name: 'Ayam Masak Merah',
              createdAt: DateTime(2026, 11, 3),
              ingredientCount: 8,
              stepCount: 4,
              cover: 'sample',
            ),
            Recipe(
              id: 'telur',
              name: 'Telur Masak Kicap',
              createdAt: DateTime(2026, 11, 3),
              ingredientCount: 5,
              stepCount: 3,
              cover: 'sample-telur',
            ),
          ]
          ..dishList = [
            const Dish(
              id: 'nasi',
              name: 'Nasi Goreng Kampung',
              ingredientCount: 7,
            ),
          ]
          ..detailResult = recipeDetail(
            id: 'ayam',
            name: 'Ayam Masak Merah',
            cover: 'sample',
            servings: 4,
            missing: const [],
            sourceType: RecipeSourceType.typed,
            ingredients: [
              RecipeIngredient(
                name: en ? 'Chicken' : 'Ayam',
                rawText: en ? '500 g chicken' : '500 g ayam',
                quantity: '500',
                unit: 'g',
              ),
              RecipeIngredient(
                name: en ? 'Shallots' : 'Bawang merah',
                rawText: en ? '2 shallots' : '2 biji bawang merah',
                quantity: '2',
                unit: en ? null : 'biji',
              ),
              RecipeIngredient(
                name: en ? 'Tomatoes' : 'Tomato',
                rawText: en ? '2 tomatoes' : '2 biji tomato',
                quantity: '2',
                unit: en ? null : 'biji',
              ),
              RecipeIngredient(
                name: en ? 'Chilli paste' : 'Cili kisar',
                rawText: en ? '3 tbsp chilli paste' : '3 sudu cili kisar',
                quantity: '3',
                unit: en ? 'tbsp' : 'sudu',
              ),
              RecipeIngredient(
                name: en ? 'Salt' : 'Garam',
                rawText: en ? 'Salt to taste' : 'Garam secukup rasa',
              ),
            ],
            steps: [
              RecipeStep(
                stepNo: 1,
                instruction: en
                    ? 'Fry the shallots until fragrant.'
                    : 'Tumis bawang hingga harum.',
              ),
              RecipeStep(
                stepNo: 2,
                instruction: en
                    ? 'Add chilli, tomatoes and chicken.'
                    : 'Masukkan cili, tomato dan ayam.',
              ),
            ],
          );
        recipesRepo.pantryAnswer = [
          (
            recipe: recipe(
              id: 'ayam',
              name: 'Ayam Masak Merah',
              ingredientCount: 5,
            ),
            have: 3,
            required: 3,
            missing: const [],
            unknown: const [],
          ),
          (
            recipe: recipe(
              id: 'telur',
              name: 'Telur Masak Kicap',
              ingredientCount: 4,
            ),
            have: 2,
            required: 3,
            missing: [en ? 'Soy sauce' : 'Kicap'],
            unknown: const [],
          ),
        ];
        final baseCafe = place(
          id: 'cafe',
          name: 'Kedai Kopi Kita',
          halal: null,
        );
        final placesRepo = SamplePlaces(kedai)
          ..places = [
            Place(
              id: baseCafe.id,
              note: baseCafe.note,
              createdAt: baseCafe.createdAt,
              branchId: baseCafe.branchId,
              branches: baseCafe.branches,
              restaurant: const PlaceRestaurant(
                id: 'r-cafe',
                name: 'Kedai Kopi Kita',
                cover: 'sample-kedai',
              ),
            ),
            place(id: 'warung', name: 'Warung Seri Pagi', halal: null),
          ]
          ..nearbyResults = [
            const NearbyBranch(
              branchId: 'nearby',
              placeId: 'r-cafe',
              name: 'Kedai Kopi Kita',
              lat: 3.16,
              lng: 101.71,
              distanceM: 800,
              saved: false,
              cuisine: 'Melayu',
              cover: 'sample-kedai',
            ),
          ];
        final shoppingRepo = FakeShopping()
          ..items = [
            ShoppingItem(
              id: 'a',
              text: en ? '500 g chicken' : '500 g ayam',
              done: false,
              recipes: [(id: 'ayam', name: 'Ayam Masak Merah')],
            ),
            ShoppingItem(
              id: 'b',
              text: en ? '2 shallots' : '2 biji bawang merah',
              done: false,
            ),
            ShoppingItem(
              id: 'c',
              text: en ? '2 tomatoes' : '2 biji tomato',
              done: false,
            ),
            ShoppingItem(
              id: 'd',
              text: en ? '3 tbsp chilli paste' : '3 sudu cili kisar',
              done: false,
            ),
            ShoppingItem(id: 'e', text: en ? 'Rice' : 'Beras', done: true),
          ];
        final recipes = RecipesController(recipesRepo);
        final places = PlacesController(placesRepo);
        final shopping = ShoppingController(shoppingRepo);
        final shares = FakeShares();
        final recent = RecentShares(shares, onFinished: () async {});
        final receipts = FakeReceipts()
          ..stats_ = const ReceiptStats(
            totalSen: 14750,
            visits: 4,
            months: [
              (month: '2026-09', visits: 1, totalSen: 2810),
              (month: '2026-10', visits: 1, totalSen: 3940),
              (month: '2026-11', visits: 2, totalSen: 8000),
            ],
            places: [],
          )
          ..items = [
            receipt(
              id: 'demo',
              status: 'saved',
              totalSen: 3280,
              place: (
                placeId: 'cafe',
                branchId: 'b-1',
                name: 'Kedai Kopi Kita',
              ),
            ),
          ]
          ..answers = [
            receipt(
              id: 'demo',
              status: 'saved',
              totalSen: 3280,
              place: (
                placeId: 'cafe',
                branchId: 'b-1',
                name: 'Kedai Kopi Kita',
              ),
              items: [
                (
                  name: en ? 'Chicken rice' : 'Nasi ayam',
                  quantity: 2,
                  amountSen: 2580,
                  kcal: null,
                  kcalSource: null,
                  eaten: 0,
                ),
                (
                  name: en ? 'Iced tea' : 'Teh ais',
                  quantity: 2,
                  amountSen: 700,
                  kcal: null,
                  kcalSource: null,
                  eaten: 0,
                ),
              ],
            ),
          ];
        await places.load();
        await recipes.load();
        await shopping.load();
        final boundaryKey = GlobalKey();
        Future<void> render(
          String name,
          Widget page, {
          bool pantry = false,
        }) async {
          await t.pumpWidget(
            RepaintBoundary(
              key: boundaryKey,
              child: MultiProvider(
                providers: [
                  ChangeNotifierProvider.value(value: places),
                  ChangeNotifierProvider.value(value: recipes),
                  ChangeNotifierProvider.value(value: shopping),
                  ChangeNotifierProvider.value(value: recent),
                  ChangeNotifierProvider(
                    create: (_) => AuthController(FakeAuthRepository()),
                  ),
                  ChangeNotifierProvider(
                    create: (_) => UpdateGate(playHasUpdate: () async => false),
                  ),
                  Provider<ShareRepository>.value(value: shares),
                  Provider<ReceiptsRepository>.value(value: receipts),
                  Provider<EinvoiceDetailsStore?>.value(value: null),
                ],
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  locale: Locale(lang),
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  theme: previewTheme(),
                  home: page,
                ),
              ),
            ),
          );
          await t.pump();
          await t.pump(const Duration(milliseconds: 600));
          await t.pump();
          // Image decoding runs outside Flutter's fake clock. Wait for the
          // example cover to finish, then render the resulting frame.
          await t.runAsync(
            () async => Future<void>.delayed(const Duration(milliseconds: 250)),
          );
          await t.pump();
          await t.runAsync(
            () async => Future<void>.delayed(const Duration(milliseconds: 250)),
          );
          await t.pump(const Duration(milliseconds: 500));
          if (pantry) {
            await t.tap(find.byKey(const ValueKey('pantry-find')));
            await t.pump();
            await t.pump(const Duration(milliseconds: 400));
          }
          await t.runAsync(() async {
            final boundary =
                boundaryKey.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage(pixelRatio: phone ? 3 : 1.5);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            final path = 'store/screens/raw-generated/$device/$lang/$name.png';
            await File(path).parent.create(recursive: true);
            await File(path).writeAsBytes(data!.buffer.asUint8List());
            image.dispose();
          });
        }

        await render(
          '01-home',
          navShell(FeedPage(locate: () async => (lat: 3.15, lng: 101.70))),
        );
        await render(
          '02-saved',
          navShell(
            const WidePage(child: PlacesListPage(savedOnly: true)),
            showNav: false,
          ),
        );
        await render(
          '03-recipe',
          const WidePage(child: RecipeDetailPage(id: 'ayam')),
        );
        await render(
          '04-pantry',
          const WidePage(child: PantryPage()),
          pantry: true,
        );
        await render('05-shopping', const WidePage(child: ShoppingPage()));
        await render(
          '06-place',
          const WidePage(child: PlaceDetailPage(id: 'cafe')),
        );
        await render(
          '07-receipts',
          navShell(const WidePage(child: ReceiptsTab()), selected: 2),
        );
        await render(
          '09-visit',
          const WidePage(child: ReceiptPage(id: 'demo')),
        );
        await t.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
