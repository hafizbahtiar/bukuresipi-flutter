import 'package:flutter/services.dart';

import 'dart:async';

import 'package:bukuresipi_flutter/features/home/presentation/pages/feed_page.dart';
import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/core/network/update_gate.dart';
import 'package:bukuresipi_flutter/features/home/presentation/widgets/feed_card.dart';
import 'package:bukuresipi_flutter/features/places/domain/market.dart';
import 'package:bukuresipi_flutter/features/places/domain/place.dart'
    show HalalCert;
import 'package:bukuresipi_flutter/features/places/domain/rating.dart';
import 'package:bukuresipi_flutter/features/places/presentation/pages/place_detail_page.dart'
    show PlacePhotoFlight;
import 'package:bukuresipi_flutter/features/places/presentation/place_photo_tag.dart';
import 'package:bukuresipi_flutter/features/places/presentation/places_controller.dart';
import 'package:bukuresipi_flutter/features/recipes/domain/recipe.dart';
import 'package:bukuresipi_flutter/features/recipes/presentation/recipes_controller.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:bukuresipi_flutter/features/shares/presentation/widgets/share_image.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../places/places_fixtures.dart';
import '../recipes/recipes_fixtures.dart';

void main() {
  final asks = <bool>[]; // each locate: may it show the permission dialog?
  setUp(asks.clear);
  final l = lookupAppLocalizations(const Locale('en'));
  late FakePlaces places;
  late FakeRecipes recipes;

  Future<void> pump(
    WidgetTester t, {
    bool located = true,
    int community = 1,
    bool withCover = false,
    RatingSummary? rating,
    UpdateGate? update,
    bool empty = false, // no restaurants nearby, no recipes
    bool locating = false, // the location answer never comes: still loading
    bool settle = true,
    Completer<void>? dishesGate,
    ValueListenable<int>? toTop,
    HalalCert? cert, // on b-1
    List<Market> markets = const [],
  }) async {
    // Every section on screen (a ListView builds only what shows). Keep the width, so TEST_SIZE still sets it.
    t.view.physicalSize = Size(
      t.view.physicalSize.width,
      2000 * t.view.devicePixelRatio,
    );
    addTearDown(t.view.reset);
    places = FakePlaces()
      ..nearbyResults = [
        nearbyBranch(
          branchId: 'b-1',
          name: 'Kedai Sederhana',
          distanceM: 900,
          cert: cert,
          cuisine: 'Mamak',
        ),
        nearbyBranch(
          branchId: 'b-2',
          name: 'Warung Pak Ali',
          distanceM: 300,
          rating: rating,
        ),
      ];
    places.marketResults = markets;
    recipes = FakeRecipes()
      ..communityList = [
        if (withCover)
          Recipe(
            id: 'c-1',
            name: 'Kek Batik Viral',
            createdAt: DateTime.utc(2026),
            cover: 'cover-1',
            ingredientCount: 4,
          )
        else
          recipe(id: 'c-1', name: 'Kek Batik Viral'),
        for (var i = 2; i <= community; i++)
          recipe(id: 'c-$i', name: 'Resipi $i'),
      ]
      ..dishList = const [
        Dish(
          id: 'd-1',
          name: 'Rendang Daging',
          category: 'Lauk',
          ingredientCount: 9,
        ),
        Dish(id: 'd-2', name: 'Kari Ayam', cover: 'cv-1'),
      ];
    recipes.dishesGate = dishesGate;
    if (empty) {
      places.nearbyResults = [];
      recipes
        ..communityList = []
        ..dishList = const [];
    }
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => FeedPage(
            toTop: toTop,
            locate: ({required ask}) {
              asks.add(ask);
              return locating
                  ? Completer<({double lat, double lng})?>().future
                  : Future.value(located ? (lat: 3.15, lng: 101.7) : null);
            },
          ),
        ),
        GoRoute(
          path: '/map',
          builder: (_, st) =>
              Text('the map ${st.uri.queryParameters['market'] ?? ''}'.trim()),
        ),
        GoRoute(
          path: '/shopping',
          builder: (_, _) => const Text('the shopping list'),
        ),
        GoRoute(
          path: '/places/:id',
          builder: (_, st) => Text(
            'place ${st.pathParameters['id']} ${st.extra is PlacePhotoFlight ? 'flying' : 'flat'}',
          ),
        ),
        GoRoute(
          path: '/recipes/:id',
          builder: (_, st) => Text('recipe ${st.pathParameters['id']}'),
        ),
      ],
    );
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => PlacesController(places)),
          ChangeNotifierProvider(create: (_) => RecipesController(recipes)),
          ChangeNotifierProvider.value(
            value: update ?? UpdateGate(playHasUpdate: () async => false),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ms')],
        ),
      ),
    );
    if (settle) await t.pumpAndSettle();
  }

  List<String> cardKeys(WidgetTester t) => [
    for (final e in find.byType(FeedCard).evaluate())
      (e.widget.key! as ValueKey<String>).value,
  ];

  testWidgets(
    'the lead photo appears once and returns to the grid when filtered',
    (t) async {
      await pump(t, withCover: true);
      t.view.devicePixelRatio = 1;
      for (final width in [390.0, 320.0, 1280.0]) {
        t.view.physicalSize = Size(width, 844);
        await t.pumpAndSettle();
        final hero = find.byKey(const ValueKey('feed-featured'));
        expect(hero, findsOneWidget);
        expect(find.byKey(const ValueKey('feed-recipe-c-1')), findsOneWidget);
        if (width < 600) {
          expect(t.getSize(hero).width, width - 32);
        } else {
          expect(t.getSize(hero).width, lessThan(width - 32));
          expect(
            t.getTopLeft(find.byKey(const ValueKey('feed-dish-d-1'))).dy,
            t.getTopLeft(hero).dy,
          );
        }
        expect(t.takeException(), isNull);
      }
      await t.tap(find.byKey(const ValueKey('feed-kind-recipes')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('feed-featured')), findsNothing);
      expect(find.text('Kek Batik Viral'), findsOneWidget);
      expect(find.byKey(const ValueKey('feed-cuisine')), findsNothing);
    },
  );

  testWidgets(
    'one grid: community recipes, then dishes; every 4th card a nearby restaurant (nearest first) tagged Near me',
    (t) async {
      await pump(t, community: 3);
      expect(places.nearbyCalls.single, (3.15, 101.7, 5.0));
      expect(cardKeys(t), [
        'feed-recipe-c-1',
        'feed-recipe-c-2',
        'feed-recipe-c-3',
        'feed-place-b-2', // 300 m
        'feed-dish-d-1',
        'feed-dish-d-2',
        'feed-place-b-1', // 900 m: after the last recipe
      ]);
      expect(find.text('${l.feedNearMe} · 300 m'), findsOneWidget);

      await t.tap(find.byKey(const ValueKey('feed-kind-recipes')));
      await t.pumpAndSettle();
      expect(find.text('Warung Pak Ali'), findsNothing);
      expect(
        find.byKey(const ValueKey('feed-halal')),
        findsNothing,
      ); // restaurant filters only with restaurants

      await t.tap(find.byKey(const ValueKey('feed-kind-restaurants')));
      await t.pumpAndSettle();
      expect(cardKeys(t), ['feed-place-b-2', 'feed-place-b-1']);
    },
  );

  testWidgets(
    'the filter sheet stays open: cuisine and halal in one go, the feed behind follows, Clear undoes both',
    (t) async {
      await pump(t);
      await t.tap(find.byKey(const ValueKey('feed-cuisine')));
      await t.pumpAndSettle();
      expect(find.byType(PopupMenuItem<String?>), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('feed-cuisine-any')),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      await t.tap(find.byKey(const ValueKey('feed-cuisine-Mamak')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('feed-place-b-2')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('feed-cuisine-Mamak')),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      final halal = find.byKey(const ValueKey('feed-halal'));
      await t.tap(halal);
      await t.pumpAndSettle();
      expect(t.widget<CheckboxListTile>(halal).value, isTrue);
      expect(find.text('2'), findsOneWidget); // the badge: both are on
      await t.tap(find.text(l.bookFilterClear));
      await t.pumpAndSettle();
      expect(t.widget<CheckboxListTile>(halal).value, isFalse);
      await t.tapAt(const Offset(10, 10)); // outside: closed
      await t.pumpAndSettle();
      expect(halal, findsNothing);
      expect(find.byKey(const ValueKey('feed-place-b-2')), findsOneWidget);
      expect(find.byTooltip(l.bookFilter), findsOneWidget);
    },
  );

  testWidgets(
    'a branch with a valid JAKIM certificate is tagged JAKIM halal instead of Says halal',
    (t) async {
      HalalCert cert(DateTime expires) => HalalCert(
        premise: 'KEDAI SEDERHANA',
        expiresOn: expires,
        url: 'https://www.halal.gov.my/x',
        checkedAt: DateTime(2026, 11, 17),
      );
      Finder inCard(String key, Finder f) =>
          find.descendant(of: find.byKey(ValueKey(key)), matching: f);
      await pump(t, cert: cert(DateTime(2099)));
      expect(
        inCard('feed-place-b-1', find.text(l.feedJakimHalal)),
        findsOneWidget,
      );
      expect(
        inCard('feed-place-b-1', find.text(l.feedSaysHalal)),
        findsNothing,
      );
      expect(
        inCard('feed-place-b-2', find.text(l.feedSaysHalal)),
        findsOneWidget,
      );
      expect(
        inCard('feed-place-b-2', find.text(l.feedJakimHalal)),
        findsNothing,
      );
      // Not saved: the standard sheet, with the certificate apart from what posts say.
      await t.tap(find.byKey(const ValueKey('feed-place-b-1')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('nearby-jakim')), findsOneWidget);
      expect(find.text('KEDAI SEDERHANA'), findsOneWidget);
    },
  );

  group('pasar card', () {
    // Opens and closes at the same minute: on all day, whatever day the test runs.
    final allDay = [
      for (var d = 1; d <= 7; d++)
        MarketDay(day: d, opens: '00:00', closes: '00:00'),
    ];
    Market market(String id, int distanceM, List<MarketDay> days) => Market(
      placeId: 'p-$id',
      branchId: id,
      name: 'Pasar $id',
      subcategory: 'pasar_malam',
      lat: 3.1,
      lng: 101.7,
      distanceM: distanceM,
      schedule: days,
    );

    testWidgets('three on today, nearest first; a tap opens it on the map', (
      t,
    ) async {
      await pump(
        t,
        markets: [
          market('d', 4000, allDay),
          market('a', 100, allDay),
          market('c', 900, allDay),
          market('b', 500, allDay),
          market('unknown', 50, const []),
        ],
      );
      expect(find.text(l.marketsNearTitle), findsOneWidget);
      expect(find.text('Pasar a'), findsOneWidget);
      expect(find.text('Pasar c'), findsOneWidget);
      expect(find.text('Pasar d'), findsNothing); // three at most
      expect(find.text('Pasar unknown'), findsNothing); // never a guessed day

      await t.tap(find.byKey(const ValueKey('feed-market-b')));
      await t.pumpAndSettle();
      expect(find.text('the map b'), findsOneWidget);
    });

    testWidgets('nothing on today: no card', (t) async {
      await pump(t, markets: [market('a', 100, const [])]);
      expect(find.byKey(const ValueKey('feed-markets')), findsNothing);
    });

    testWidgets('a filter on: no card', (t) async {
      await pump(t, markets: [market('a', 100, allDay)]);
      expect(find.byKey(const ValueKey('feed-markets')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('feed-cuisine')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('feed-halal')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('feed-markets')), findsNothing);
    });

    testWidgets('a failed market call costs Home nothing', (t) async {
      await pump(t, settle: false);
      places.marketError = Exception('offline');
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('feed-markets')), findsNothing);
      expect(find.text('Warung Pak Ali'), findsOneWidget);
    });

    testWidgets(
      'the first row of photos comes before Pasar and What can I cook?; the rest after',
      (t) async {
        await pump(t, community: 6, markets: [market('a', 100, allDay)]);
        double top(Finder f) => t.getTopLeft(f).dy;
        final cards = find.byType(FeedCard);
        final pasar = top(find.byKey(const ValueKey('feed-markets')));
        final pantry = top(find.byKey(const ValueKey('feed-pantry')));
        final rows = {
          for (final e in cards.evaluate())
            t.getTopLeft(find.byWidget(e.widget)).dy,
        }.toList()..sort();
        expect(rows.first, lessThan(pasar));
        expect(pasar, lessThan(pantry));
        expect(rows[1], greaterThan(pantry));
      },
    );
  });

  testWidgets('an expired JAKIM certificate is no JAKIM tag', (t) async {
    Finder inCard(String key, Finder f) =>
        find.descendant(of: find.byKey(ValueKey(key)), matching: f);
    final cert = HalalCert(
      premise: 'KEDAI SEDERHANA',
      expiresOn: DateTime(2020),
      url: 'https://www.halal.gov.my/x',
      checkedAt: DateTime(2026, 11, 17),
    );
    await pump(t, cert: cert);
    expect(inCard('feed-place-b-1', find.text(l.feedJakimHalal)), findsNothing);
    expect(
      inCard('feed-place-b-1', find.text(l.feedSaysHalal)),
      findsOneWidget,
    );
  });

  testWidgets(
    'a restaurant card says what it is and its key facts: stars only when rated, the halal claim as a claim',
    (t) async {
      await pump(t);
      Finder inCard(String key, Finder f) =>
          find.descendant(of: find.byKey(ValueKey(key)), matching: f);
      expect(
        inCard('feed-place-b-2', find.text(l.feedKindRestaurant.toUpperCase())),
        findsOneWidget,
      );
      expect(inCard('feed-place-b-2', find.text('Melayu')), findsOneWidget);
      expect(
        inCard('feed-place-b-2', find.text(l.feedSaysHalal)),
        findsOneWidget,
      );
      expect(
        inCard('feed-place-b-2', find.byIcon(Icons.star_rounded)),
        findsNothing,
      ); // no ratings yet
      expect(
        inCard('feed-dish-d-1', find.text(l.feedKindDish.toUpperCase())),
        findsOneWidget,
      );
      expect(
        inCard('feed-dish-d-1', find.text(l.recipeIngredientCount(9))),
        findsOneWidget,
      );
      // The owner set a cover: the dish card shows it.
      final dishPhoto = t.widget<ShareFill>(
        inCard('feed-dish-d-2', find.byType(ShareFill)),
      );
      expect([dishPhoto.id, dishPhoto.recipeId], ['cv-1', 'd-2']);
      // No photo: the cooking drawing, not a bare icon.
      expect(
        inCard(
          'feed-dish-d-1',
          find.byKey(const ValueKey('feed-card-drawing')),
        ),
        findsOneWidget,
      );
      expect(
        inCard(
          'feed-place-b-2',
          find.byKey(const ValueKey('feed-card-drawing')),
        ),
        findsNothing,
      ); // places keep their shop icon
    },
  );

  testWidgets(
    'a dish edited on its page: its Home card takes the new name and photo',
    (t) async {
      await pump(t);
      t.element(find.byType(FeedPage)).read<RecipesController>().edited.value =
          recipeDetail(id: 'd-1', name: 'Rendang Tok', cover: 'cv-9');
      await t.pump();
      final card = find.byKey(const ValueKey('feed-dish-d-1'));
      expect(
        find.descendant(of: card, matching: find.text('Rendang Tok')),
        findsOneWidget,
      );
      expect(
        t
            .widget<ShareFill>(
              find.descendant(of: card, matching: find.byType(ShareFill)),
            )
            .id,
        'cv-9',
      );
    },
  );

  testWidgets('Home tapped again scrolls the feed back to the top', (t) async {
    final top = ValueNotifier(0);
    await pump(t, community: 30, toTop: top);
    t.view.physicalSize = const Size(1080, 2400); // a phone: the feed scrolls
    await t.pumpAndSettle();
    final scroll = t
        .widget<CustomScrollView>(find.byType(CustomScrollView))
        .controller!;
    scroll.jumpTo(600);
    await t.pump();
    expect(scroll.offset, 600);
    top.value++;
    await t.pumpAndSettle();
    expect(scroll.offset, 0);
  });

  testWidgets('a dish deleted on its page leaves Home', (t) async {
    await pump(t);
    t.element(find.byType(FeedPage)).read<RecipesController>().removed.value =
        'd-1';
    await t.pump();
    expect(find.byKey(const ValueKey('feed-dish-d-1')), findsNothing);
    expect(find.byKey(const ValueKey('feed-dish-d-2')), findsOneWidget);
  });

  testWidgets(
    'a place edited anywhere: the Home restaurant cards fetch again, with the new name',
    (t) async {
      await pump(t);
      places.nearbyResults = [
        nearbyBranch(
          branchId: 'b-2',
          name: 'Warung Pak Ali Baru',
          distanceM: 300,
        ),
      ];
      await t
          .element(find.byType(FeedPage))
          .read<PlacesController>()
          .setRestaurantCover('r-1', null);
      await t.pumpAndSettle();
      expect(find.text('Warung Pak Ali Baru'), findsOneWidget);
      expect(find.text('Kedai Sederhana'), findsNothing);
    },
  );

  testWidgets(
    'a saved place with a photo: its card photo is the hero that flies into the place page',
    (t) async {
      await pump(t);
      places.nearbyResults = [
        nearbyBranch(
          branchId: 'b-3',
          name: 'Nasi Kandar Ali',
          distanceM: 200,
          saved: true,
          savedPlaceId: 'up-1',
          cover: 'cv-3',
        ),
        nearbyBranch(branchId: 'b-4', name: 'Not Saved', cover: 'cv-4'),
        // Another branch of the same saved place, farther: no second hero with the same tag.
        nearbyBranch(
          branchId: 'b-5',
          name: 'Nasi Kandar Ali Dua',
          distanceM: 900,
          saved: true,
          savedPlaceId: 'up-1',
          cover: 'cv-3',
        ),
      ];
      await t
          .element(find.byType(FeedPage))
          .read<PlacesController>()
          .setRestaurantCover('r-1', null); // refetches nearby
      await t.pumpAndSettle();
      Iterable<Object> tags(String key) => find
          .descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(Hero),
          )
          .evaluate()
          .map((e) => (e.widget as Hero).tag);
      expect(tags('feed-place-b-3'), [placePhotoTag('up-1')]);
      expect(tags('feed-place-b-5'), isEmpty);
      expect(
        tags('feed-place-b-4'),
        isEmpty,
      ); // opens a sheet: nothing to fly to
      await t.tap(find.text('Nasi Kandar Ali'));
      await t.pumpAndSettle();
      expect(
        find.text('place up-1 flying'),
        findsOneWidget,
      ); // fades in, no page flip
    },
  );

  testWidgets('a rated restaurant shows its stars and count', (t) async {
    await pump(t, rating: const RatingSummary(average: 4.56, count: 12));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('feed-place-b-2')),
        matching: find.text('4.6 (12)'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'search suggests as you type (restaurants, recipes, "Search ..."); submitting filters the grid',
    (t) async {
      await pump(t);
      await t.tap(find.byKey(const ValueKey('feed-search')));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, 'warung');
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Warung Pak Ali'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('feed-search-for')));
      await t.pumpAndSettle();
      expect(cardKeys(t), ['feed-place-b-2']);

      await t.tap(find.byKey(const ValueKey('feed-search')));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, 'rendang');
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(ListTile, 'Rendang Daging'));
      await t.pumpAndSettle();
      expect(find.text('recipe d-1'), findsOneWidget);
    },
  );

  testWidgets(
    'location refused: Home says how to see nearby restaurants; recipes still show',
    (t) async {
      await pump(t, located: false);
      expect(places.nearbyCalls, isEmpty);
      expect(find.text(l.feedLocationOff), findsOneWidget);
      expect(find.text('Kek Batik Viral'), findsOneWidget);
      expect(asks, [false]); // no permission dialog by itself
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/geolocator'),
        (call) async => switch (call.method) {
          'isLocationServiceEnabled' => true,
          'checkPermission' => 1, // denied forever
          _ => null,
        },
      );
      await t.tap(find.text(l.feedLocationOff));
      await t.pumpAndSettle();
      expect(asks, [false, true]);
      expect(find.text(l.locationBlocked), findsOneWidget);
      expect(
        find.widgetWithText(SnackBarAction, l.settingsTitle),
        findsOneWidget,
      );
    },
  );

  // The map is a tab of the Home shell now; on its own the feed offers it only when empty.
  testWidgets('an empty feed\'s map button opens the map', (t) async {
    await pump(t, empty: true);
    await t.tap(find.text(l.feedEmptyMap));
    await t.pumpAndSettle();
    expect(find.text('the map'), findsOneWidget);
  });

  testWidgets('the shopping button opens the shopping list', (t) async {
    await pump(t);
    await t.tap(find.byKey(const ValueKey('feed-shopping')));
    await t.pumpAndSettle();
    expect(find.text('the shopping list'), findsOneWidget);
  });

  testWidgets('a newer version on Google Play shows the Update chip', (
    t,
  ) async {
    final update = UpdateGate(playHasUpdate: () async => true);
    await pump(t, update: update);
    expect(find.byKey(const ValueKey('update-chip')), findsNothing);
    await update.check();
    await t.pump();
    expect(find.widgetWithText(ActionChip, 'Update'), findsOneWidget);
    // No Play listing (debug build, sideloaded APK): the check fails quietly, no chip.
    final none = UpdateGate(
      playHasUpdate: () async => throw Exception('no Play'),
    );
    await none.check();
    expect(none.available, isFalse);
  });

  testWidgets(
    'first load: skeleton cards fill the grid, no spinner and no empty state',
    (t) async {
      // Recipes do not wait for location: with none yet and location still being asked, the grid is all skeleton.
      await pump(t, empty: true, locating: true, settle: false);
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(FeedCardSkeleton), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byKey(const ValueKey('feed-empty')), findsNothing);
    },
  );

  testWidgets(
    'nothing at all: the welcome empty state, Share a post and Open the map',
    (t) async {
      await pump(t, empty: true);
      expect(find.byType(FeedCardSkeleton), findsNothing);
      expect(find.byKey(const ValueKey('feed-empty')), findsOneWidget);
      expect(find.text(l.feedEmptyTitle), findsOneWidget);
      expect(find.text(l.feedEmptyShare), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('feed-empty-secondary')));
      await t.pumpAndSettle();
      expect(find.text('the map'), findsOneWidget);
    },
  );

  testWidgets(
    'filters that hide everything say so, and Clear filters brings back the plain feed',
    (t) async {
      await pump(t, empty: true);
      await t.tap(find.byKey(const ValueKey('feed-kind-restaurants')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('feed-empty-filters')), findsOneWidget);
      expect(find.text(l.feedEmptyFilterTitle), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('feed-empty-primary')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('feed-empty-filters')), findsNothing);
      expect(find.byKey(const ValueKey('feed-empty')), findsOneWidget);
    },
  );

  testWidgets(
    'a search that finds nothing names the word, and Clear search empties it',
    (t) async {
      await pump(t, empty: true);
      await t.tap(find.byKey(const ValueKey('feed-search')));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, 'sushi');
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('feed-search-for')));
      await t.pumpAndSettle();
      expect(find.text(l.feedEmptySearchTitle('sushi')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('feed-empty-primary')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('feed-empty-search')), findsNothing);
      expect(find.byKey(const ValueKey('feed-empty')), findsOneWidget);
    },
  );

  /// Starts a refresh. Not a fling: which gesture triggers one changes with the package.
  Future<void> refresh(WidgetTester t) async {
    unawaited(
      t.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  /// Same cards for a second, frame by frame: never blank, never a skeleton.
  Future<void> holds(WidgetTester t, List<String> cards) async {
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
      expect(cardKeys(t), cards);
      expect(find.byType(FeedCardSkeleton), findsNothing);
      expect(find.byKey(const ValueKey('feed-empty')), findsNothing);
    }
  }

  const all = [
    'feed-recipe-c-1',
    'feed-dish-d-1',
    'feed-dish-d-2',
    'feed-place-b-2',
    'feed-place-b-1', // after the last recipe
  ];

  for (final (kind, cards) in [
    ('all', all),
    ('recipes', all.sublist(0, 3)),
    ('restaurants', all.sublist(3)),
  ]) {
    testWidgets(
      'pull to refresh keeps the cards on screen until the new ones arrive: $kind',
      (t) async {
        await pump(t);
        await t.tap(find.byKey(ValueKey('feed-kind-$kind')));
        await t.pumpAndSettle();
        expect(cardKeys(t), cards);
        final asked = recipes.communityAsks;
        recipes
          ..communityGate = Completer()
          ..dishesGate = Completer();
        await refresh(t);
        expect(recipes.communityAsks, asked + 1); // it did start
        await holds(t, cards);
        recipes.communityGate!.complete(); // the dishes are still on their way
        await holds(t, cards);
        recipes
          ..communityList = [recipe(id: 'c-9', name: 'Baru')]
          ..dishesGate!.complete();
        await t.pumpAndSettle();
        expect(cardKeys(t), cards);
        await refresh(t);
        await t.pumpAndSettle();
        expect(cardKeys(t), [
          for (final c in cards) c == 'feed-recipe-c-1' ? 'feed-recipe-c-9' : c,
        ]);
      },
    );
  }

  testWidgets(
    'refresh before every recipe is in: the other restaurants do not jump in at the end',
    (t) async {
      final gate = Completer<void>();
      await pump(t, dishesGate: gate, settle: false);
      await t.pump(const Duration(seconds: 1));
      expect(cardKeys(t), all.take(1));
      recipes.communityGate = Completer();
      await refresh(t);
      expect(recipes.communityAsks, 2);
      await holds(t, all.sublist(0, 1));
      recipes.communityGate!.complete();
      await holds(t, all.sublist(0, 1));
      gate.complete();
      await t.pumpAndSettle();
      expect(cardKeys(t), all);
    },
  );

  testWidgets('a refresh that fails keeps the cards; the next one works', (
    t,
  ) async {
    await pump(t);
    recipes.communityGate = Completer();
    await refresh(t);
    recipes.communityGate!.completeError(const ApiException('network'));
    await t.pumpAndSettle();
    expect(cardKeys(t), all);
    recipes.communityGate = null;
    await refresh(t);
    await t.pumpAndSettle();
    expect(cardKeys(t), all);

    // Only the dishes fail: the new recipes and the restaurants show, and a tap fetches the dishes.
    recipes.dishesGate = Completer();
    await refresh(t);
    recipes.dishesGate!.completeError(const ApiException('network'));
    await t.pumpAndSettle();
    expect(cardKeys(t), [all.first, ...all.skip(3)]);
    recipes.dishesGate = null;
    await t.tap(find.text(l.recipesLoadFailed2));
    await t.pumpAndSettle();
    expect(cardKeys(t), all);
    expect(find.text(l.recipesLoadFailed2), findsNothing);
  });

  testWidgets('a new search: a restaurant that matches never drops out', (
    t,
  ) async {
    await pump(t);
    await t.tap(find.byKey(const ValueKey('feed-search')));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'ked');
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    recipes
      ..communityGate = Completer()
      ..dishesGate = Completer();
    await t.tap(find.byKey(const ValueKey('feed-search-for')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    final kedai = find.byKey(const ValueKey('feed-place-b-1'));
    expect(kedai, findsOneWidget);
    recipes.communityGate!.complete();
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    expect(kedai, findsOneWidget);
    recipes.dishesGate!.complete();
    await t.pumpAndSettle();
    expect(cardKeys(t), all.sublist(3)); // both names or labels match
  });

  testWidgets(
    'no empty state between pages: no community recipes, dishes still coming',
    (t) async {
      final gate = Completer<void>();
      await pump(t, empty: true, dishesGate: gate, settle: false);
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 50));
        expect(find.byKey(const ValueKey('feed-empty')), findsNothing);
      }
      expect(find.byType(FeedCardSkeleton), findsWidgets);
      gate.complete();
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('feed-empty')), findsOneWidget);
    },
  );

  Future<void> pumpFeed(
    WidgetTester t,
    FakeRecipes recipes,
    FakePlaces places, {
    Locate? locate,
    DateTime Function() now = DateTime.now,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => PlacesController(places)),
          ChangeNotifierProvider(create: (_) => RecipesController(recipes)),
          ChangeNotifierProvider(
            create: (_) => UpdateGate(playHasUpdate: () async => false),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: FeedPage(
            now: now,
            locate: locate ?? ({required ask}) async => (lat: 3.15, lng: 101.7),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  final feed = find.byType(CustomScrollView);

  testWidgets('Restaurants fetches no recipe pages; All goes on with them', (
    t,
  ) async {
    final paged = _PagedRecipes();
    await pumpFeed(
      t,
      paged,
      FakePlaces()
        ..nearbyResults = [
          nearbyBranch(branchId: 'b-1', name: 'Kedai', distanceM: 300),
        ],
    );
    final before = paged.asked.length;
    await t.tap(find.text(l.feedRestaurants).first);
    await t.pumpAndSettle();
    await t.drag(feed, const Offset(0, -120));
    await t.pumpAndSettle();
    expect(paged.asked.length, before);

    await t.tap(find.text(l.feedAll).first);
    await t.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      await t.drag(feed, const Offset(0, -600));
      await t.pumpAndSettle();
    }
    expect(paged.asked.length, greaterThan(before));
    expect(paged.asked.toSet().length, paged.asked.length); // none twice
  });

  testWidgets(
    'a refresh of a feed shown to its end starts at the first page and pages on, not behind the restaurants',
    (t) async {
      final paged = _PagedRecipes();
      await pumpFeed(
        t,
        paged,
        FakePlaces()
          ..nearbyResults = [
            for (var i = 0; i < 90; i++)
              nearbyBranch(branchId: 'b-$i', name: 'K $i', distanceM: i),
          ],
      );
      final scroll = t.widget<CustomScrollView>(feed).controller!;
      while (paged.asked.length < 10) {
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await t.pumpAndSettle();
      }
      final last = find.byKey(const ValueKey('feed-place-b-89'));
      for (var i = 0; i < 20 && last.evaluate().isEmpty; i++) {
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await t.pumpAndSettle();
      }
      expect(last, findsOneWidget);
      scroll.jumpTo(0);
      await t.pumpAndSettle();
      paged.asked.clear();
      await refresh(t);
      await t.pumpAndSettle();
      expect(paged.asked, ['0']);
      // 20 recipes and the restaurants among them, then the next page: a few screens, not past all 90.
      for (var i = 0; i < 8 && paged.asked.length < 2; i++) {
        expect(last, findsNothing);
        await t.drag(feed, const Offset(0, -500));
        await t.pumpAndSettle();
      }
      expect(paged.asked.take(2), ['0', '1']);
    },
  );

  testWidgets(
    'a later page that fails says so at the end, once; a tap goes on',
    (t) async {
      final paged = _PagedRecipes()..broken = '1';
      await pumpFeed(t, paged, FakePlaces());
      for (var i = 0; i < 12; i++) {
        await t.drag(feed, const Offset(0, -500));
        await t.pumpAndSettle();
      }
      expect(paged.asked, ['0', '1']);
      final note = find.text(l.recipesLoadFailed2).hitTestable();
      expect(note, findsOneWidget);
      paged.broken = null;
      await t.tap(note);
      await t.pumpAndSettle();
      expect(paged.asked.take(3), ['0', '1', '1']);
      expect(find.text(l.recipesLoadFailed2), findsNothing);
      expect(find.byKey(const ValueKey('feed-recipe-c-1-0')), findsOneWidget);
    },
  );

  testWidgets('back in the app: Near me follows only a real move', (t) async {
    final places = FakePlaces();
    var here = (lat: 3.15, lng: 101.7);
    var located = 0;
    var now = DateTime(2026, 12, 29, 12);
    await pumpFeed(
      t,
      FakeRecipes(),
      places,
      now: () => now,
      locate: ({required ask}) async {
        located++;
        expect(ask, isFalse);
        return here;
      },
    );
    Future<void> comeBack(Duration later) async {
      now = now.add(later);
      t.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
    }

    here = (lat: 3.25, lng: 101.7);
    await comeBack(const Duration(minutes: 1));
    expect(located, 1); // too soon to ask the phone
    await comeBack(const Duration(minutes: 5));
    expect(places.nearbyCalls.map((c) => c.$1), [3.15, 3.25]);
    here = (lat: 3.251, lng: 101.7); // ~100 m
    await comeBack(const Duration(minutes: 10));
    expect(located, 3);
    expect(places.nearbyCalls, hasLength(2));
  });
}

/// 10 community pages of 20, the cursor = the page number; [broken] = the page that fails.
class _PagedRecipes extends FakeRecipes {
  final asked = <String>[];
  String? broken;

  @override
  Future<({List<Recipe> recipes, String? next})> community({
    String? query,
    String? cursor,
    int? limit,
  }) async {
    final page = cursor ?? '0';
    asked.add(page);
    if (page == broken) throw const ApiException('network');
    final n = int.parse(page);
    return (
      recipes: [
        for (var i = 0; i < 20; i++) recipe(id: 'c-$n-$i', name: 'R $n $i'),
      ],
      next: n < 9 ? '${n + 1}' : null,
    );
  }
}
