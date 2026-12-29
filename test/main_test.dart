import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/core/network/update_gate.dart';
import 'package:bukuresipi_flutter/core/router/app_router.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/family/presentation/family_controller.dart';
import 'package:bukuresipi_flutter/features/places/presentation/places_controller.dart';
import 'package:bukuresipi_flutter/features/recipes/presentation/pages/pantry_page.dart';
import 'package:bukuresipi_flutter/features/recipes/presentation/recipes_controller.dart';
import 'package:bukuresipi_flutter/features/shopping/presentation/shopping_controller.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:bukuresipi_flutter/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';
import 'features/family/family_fixtures.dart';
import 'features/places/places_fixtures.dart';
import 'features/recipes/recipes_fixtures.dart';
import 'features/shopping/shopping_fixtures.dart';

void main() {
  late SharedPreferences prefs;
  late FakeAuthRepository repo;
  late AuthController auth;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'pantry.ingredients': ['Telur', 'Kicap'],
      'pantry.staples': false,
    });
    prefs = await SharedPreferences.getInstance();
    repo = FakeAuthRepository()
      ..session = true
      ..cached = testUser;
    auth = AuthController(repo);
  });

  void bind() => bindSignOut(
    auth,
    prefs,
    PlacesController(FakePlaces()),
    RecipesController(FakeRecipes()),
    ShoppingController(FakeShopping()),
    FamilyController(FakeFamily()),
  );

  final ends = <String, Future<void> Function()>{
    'signing out': () => auth.logout(),
    'an expired session or a password reset': () => auth.sessionEnded(),
    'a session ended from another phone, found at launch': () {
      repo
        ..refreshRefused = true
        ..meResult = const ApiException('unauthorized', status: 401);
      return auth.restore();
    },
    'deleting the account': () => auth.deleteAccount('a@b.c', 'secret'),
  };
  for (final MapEntry(key: how, value: end) in ends.entries) {
    test('$how clears the kitchen list and its switch', () async {
      await auth.restore();
      bind();
      await end();
      expect(auth.status, AuthStatus.signedOut);
      final kitchen = await pantryIngredients();
      expect(kitchen.have, isEmpty);
      expect(kitchen.staples, isTrue);
    });
  }

  test('a launch with the session already gone clears it too', () async {
    repo.session = false;
    await auth.restore(); // main restores before the clean-up is bound
    bind();
    final kitchen = await pantryIngredients();
    expect(kitchen.have, isEmpty);
    expect(kitchen.staples, isTrue);
  });

  test(
    'staying signed in keeps it: a restart, online or with no connection',
    () async {
      await auth.restore();
      bind();
      repo.meResult = const ApiException('network');
      await auth.restore();
      expect(auth.status, AuthStatus.signedIn);
      expect((await pantryIngredients()).have, ['Telur', 'Kicap']);
      expect((await pantryIngredients()).staples, isFalse);
    },
  );

  testWidgets(
    'signed out with the kitchen open: the next account finds it empty',
    (t) async {
      await auth.restore();
      bind();
      final router = GoRouter(
        refreshListenable: auth,
        redirect: (_, s) => redirectFor(s.uri.path, auth, UpdateGate()),
        routes: [
          // As Home opens it (feed_page.dart).
          GoRoute(
            path: '/',
            builder: (context, _) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PantryPage()),
              ),
              child: const Text('kitchen'),
            ),
          ),
          GoRoute(path: '/login', builder: (_, _) => const Text('login')),
        ],
      );
      await t.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => RecipesController(FakeRecipes()),
            ),
            ChangeNotifierProvider(
              create: (_) => ShoppingController(FakeShopping()),
            ),
          ],
          child: MaterialApp.router(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('kitchen'));
      await t.pumpAndSettle();
      expect(find.text('Telur'), findsOneWidget);

      await auth.logout();
      await t.pumpAndSettle();
      expect(find.text('login'), findsOneWidget);
      expect(find.byType(PantryPage), findsNothing);

      await auth.login('other@b.c', 'secret');
      await t.pumpAndSettle();
      await t.tap(find.text('kitchen'));
      await t.pumpAndSettle();
      expect(find.byType(PantryPage), findsOneWidget);
      expect(find.byType(InputChip), findsNothing);
      expect(t.widget<SwitchListTile>(find.byType(SwitchListTile)).value, true);
    },
  );
}
