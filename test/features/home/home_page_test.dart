import 'package:bukuresipi_flutter/core/widgets/content_tabs.dart';
import 'package:bukuresipi_flutter/core/settings/locale_controller.dart';
import 'package:bukuresipi_flutter/core/network/update_gate.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/home/presentation/pages/home_page.dart';
import 'package:bukuresipi_flutter/features/home/presentation/receipts_tab.dart';
import 'package:bukuresipi_flutter/features/home/presentation/widgets/floating_nav.dart';
import 'package:bukuresipi_flutter/features/places/presentation/places_controller.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/receipt.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/receipts_repository.dart';
import 'package:bukuresipi_flutter/features/recipes/presentation/recipes_controller.dart';
import 'package:bukuresipi_flutter/features/shopping/presentation/shopping_controller.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bukuresipi_flutter/features/shares/presentation/recent_shares.dart';

import '../../fakes.dart';
import '../receipts/receipts_fixtures.dart';
import '../shares/presentation/share_intake_test.dart' show FakeShares;

import '../places/places_fixtures.dart';
import '../recipes/recipes_fixtures.dart';
import '../shopping/shopping_fixtures.dart';

Future<void> pumpHome(
  WidgetTester t, {
  Object? open,
  FakeReceipts? receipts,
  HomeMapBuilder? mapBuilder,
}) async {
  final places = PlacesController(
    FakePlaces()..places = [place(id: 'a', name: 'Kedai Kopi Ah Seng')],
  );
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await t.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: places),
        ChangeNotifierProvider(create: (_) => RecipesController(FakeRecipes())),
        ChangeNotifierProvider(
          create: (_) => AuthController(FakeAuthRepository()),
        ),
        ChangeNotifierProvider(
          create: (_) => ShoppingController(FakeShopping()),
        ),
        Provider<ReceiptsRepository>.value(value: receipts ?? FakeReceipts()),
        ChangeNotifierProvider(create: (_) => LocaleController(prefs)),
        ChangeNotifierProvider(
          create: (_) => UpdateGate(playHasUpdate: () async => false),
        ),
        ChangeNotifierProvider(
          create: (_) => RecentShares(FakeShares(), onFinished: () async {}),
        ),
      ],
      child: MaterialApp(
        navigatorObservers: [homePageRouteObserver],
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ms')],
        home: HomePage(
          open: open,
          mapBuilder:
              mapBuilder ??
              (active) => Text(active ? 'Map active' : 'Map paused'),
        ),
      ),
    ),
  );
}

int selectedTab(WidgetTester t) =>
    t.widget<FloatingNav>(find.byType(FloatingNav)).selected;

/// Counts its loads; [fail] = offline.
class _Counting extends FakeReceipts {
  bool fail = false;

  @override
  Future<ReceiptStats> stats({int months = 12}) =>
      fail ? Future.error('offline') : super.stats(months: months);
}

void main() {
  testWidgets(
    'the Receipts tab reloads when it is shown again; offline keeps the list',
    (t) async {
      final repo = _Counting()..items = [receipt(id: 'r-1', status: 'saved')];
      await pumpHome(t, receipts: repo);
      await t.pump();
      Future<void> settle() async {
        for (var i = 0; i < 8; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
      }

      // Added from another tab, then the tab is opened.
      repo.items = [receipt(id: 'r-2', status: 'saved'), ...repo.items];
      await t.tap(find.byKey(const ValueKey('nav-tab-2')));
      await settle();
      expect(find.byKey(const ValueKey('receipt-r-2')), findsOneWidget);

      // Added on a page over the tab ("+"), then back.
      final home = Navigator.of(t.element(find.byType(HomePage)));
      Future<void> pushAndPop() async {
        home.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
        await settle();
        home.pop();
        await settle();
      }

      repo.items = [receipt(id: 'r-3', status: 'saved'), ...repo.items];
      final calls = repo.statCalls;
      await pushAndPop();
      expect(find.byKey(const ValueKey('receipt-r-3')), findsOneWidget);
      expect(repo.statCalls, calls + 1);

      repo.fail = true;
      await pushAndPop();
      expect(find.byKey(const ValueKey('receipt-r-3')), findsOneWidget);
    },
  );

  testWidgets('folding preserves the feed filter and Calories subtab', (
    t,
  ) async {
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(599, 840);
    // Home can keep painting a loading indicator. Advance only the page switch.
    Future<void> advance() async {
      await t.pump();
      await t.pump(const Duration(milliseconds: 450));
      await t.pump(const Duration(milliseconds: 500));
    }

    await pumpHome(t);
    await advance();
    await t.tap(find.byKey(const ValueKey('feed-kind-recipes')));
    await advance();
    await t.tap(find.byKey(const ValueKey('nav-tab-2')));
    await advance();
    await t.tap(find.text('Calories'));
    await advance();
    for (final width in [600.0, 720.0, 390.0]) {
      t.view.physicalSize = Size(width, 840);
      await advance();
      expect(selectedTab(t), 2);
      final pages = find.descendant(
        of: find.byType(ReceiptsTab),
        matching: find.byType(PageView),
      );
      expect(t.widget<PageView>(pages).controller!.page, 1);
    }
    await t.tap(find.byKey(const ValueKey('nav-tab-0')));
    await advance();
    final filter = find.byWidgetPredicate(
      (w) => w is ContentTabs && w.keyPrefix == 'feed-kind',
    );
    expect(t.widget<ContentTabs>(filter).selected.name, 'recipes');
  });

  testWidgets('opening home loads the places without notifying during build', (
    t,
  ) async {
    await pumpHome(t);
    await t.pump();
    expect(t.takeException(), isNull);
    // Home (the feed) first; saved places now have their own Map tab.
    for (final name in ['Home', 'Map', 'Receipts', 'Account', 'Add']) {
      expect(
        find.byTooltip(name),
        findsOneWidget,
      ); // icons only: the name is the tooltip
    }
    // "+" opens the add sheet and is not a tab: Home stays selected.
    await t.tap(find.byKey(const ValueKey('nav-add')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('add-receipt')), findsOneWidget);
    expect(find.byKey(const ValueKey('add-meal')), findsOneWidget);
    expect(find.byKey(const ValueKey('add-link')), findsOneWidget);
    expect(selectedTab(t), 0);
    await t.tapAt(const Offset(10, 10)); // close the sheet
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const ValueKey('nav-tab-1')));
    await t.pump();
    expect(selectedTab(t), 1);
    expect(find.text('Map active'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('nav-tab-3')));
    await t.pump();
    expect(selectedTab(t), 3);
  });

  testWidgets(
    'a meal saved from "+" lands on Receipts > Calories, reloaded each time',
    (t) async {
      final receipts = FakeReceipts();
      await pumpHome(t, receipts: receipts);
      await t.pump();
      await pumpHome(t, receipts: receipts, open: HomePage.caloriesTab);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(selectedTab(t), 2);
      expect(find.text('Receipts and calories'), findsOneWidget);
      final pages = find.descendant(
        of: find.byType(ReceiptsTab),
        matching: find.byType(PageView),
      );
      expect(t.widget<PageView>(pages).controller!.page, 1);
      // Already on Calories: another save reloads it.
      final loads = receipts.calorieDayRanges.length;
      expect(loads, greaterThan(0));
      await pumpHome(t, receipts: receipts, open: HomePage.caloriesTab);
      await t.pump();
      expect(receipts.calorieDayRanges.length, greaterThan(loads));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'the nav shrinks while a list scrolls either way, and grows back once it has rested',
    (t) async {
      await pumpHome(t, open: HomePage.homeTab);
      await t.pump();
      bool compact() => t.widget<FloatingNav>(find.byType(FloatingNav)).compact;
      final tab = t.element(find.byType(Scrollable).first);
      ScrollMetrics metrics(AxisDirection axis) => FixedScrollMetrics(
        minScrollExtent: 0,
        maxScrollExtent: 1000,
        pixels: 200,
        viewportDimension: 600,
        axisDirection: axis,
        devicePixelRatio: 1,
      );
      Future<void> send(ScrollNotification n) async {
        n.dispatch(tab);
        await t.pump();
      }

      Future<void> start([AxisDirection axis = AxisDirection.down]) =>
          send(ScrollStartNotification(metrics: metrics(axis), context: tab));
      Future<void> scroll(
        double delta, [
        AxisDirection axis = AxisDirection.down,
      ]) => send(
        ScrollUpdateNotification(
          metrics: metrics(axis),
          context: tab,
          scrollDelta: delta,
        ),
      );
      Future<void> stop() => send(
        ScrollEndNotification(
          metrics: metrics(AxisDirection.down),
          context: tab,
        ),
      );

      await start();
      await scroll(10); // a jitter: nothing yet
      expect(compact(), isFalse);
      await scroll(-20); // 30 moved in all, up counts too
      expect(compact(), isTrue);
      await stop();
      await t.pump(const Duration(milliseconds: 300));
      expect(compact(), isTrue); // stopped only a moment: still small
      await start(); // scrolling again cancels the return
      await scroll(40);
      await stop();
      await t.pump(const Duration(milliseconds: 300));
      expect(compact(), isTrue);
      await t.pump(const Duration(milliseconds: 300)); // rested past 0.5 s
      expect(compact(), isFalse);

      await start();
      await scroll(40);
      expect(compact(), isTrue);
      await t.tap(find.byKey(const ValueKey('nav-tab-3'))); // another tab
      await t.pump();
      expect(compact(), isFalse);

      // A card strip scrolled sideways leaves the nav as it is.
      await start(AxisDirection.right);
      await scroll(200, AxisDirection.right);
      expect(compact(), isFalse);
      // Not settle: Home's location spinner never stops in tests. A second lets the spring rest.
      await t.pump(const Duration(seconds: 1));
    },
  );

  testWidgets('Done after a share can open Home on the Map tab', (t) async {
    await pumpHome(t, open: HomePage.mapTab);
    await t.pump();
    expect(selectedTab(t), 1);
    expect(find.text('Map active'), findsOneWidget);
  });

  testWidgets(
    'the map pauses while a full page covers Home and resumes on return',
    (t) async {
      await pumpHome(t, open: HomePage.mapTab);
      await t.pump();
      expect(find.text('Map active'), findsOneWidget);

      final homeContext = t.element(find.byType(HomePage));
      final detailRoute = Navigator.of(homeContext).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Detail')),
        ),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Detail'), findsOneWidget);
      expect(find.text('Map paused'), findsOneWidget);

      Navigator.of(homeContext).pop();
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await detailRoute;
      expect(find.text('Map active'), findsOneWidget);
    },
  );

  for (final size in const [Size(1280, 800), Size(800, 360)]) {
    testWidgets('wide ($size): the nav is a rail on the left, tabs beside it', (
      t,
    ) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await pumpHome(t, open: HomePage.homeTab);
      await t.pump();
      expect(t.takeException(), isNull);
      final home = t.getCenter(find.byKey(const ValueKey('nav-tab-0')));
      final map = t.getCenter(find.byKey(const ValueKey('nav-tab-1')));
      expect(map.dx, home.dx); // stacked, top to bottom
      expect(map.dy, greaterThan(home.dy));
      expect(home.dx, lessThan(60));
      // The feed starts right of the rail, never under it.
      final feed = t.getTopLeft(find.byKey(const ValueKey('feed-saved')));
      final rail = t.getTopRight(find.byKey(const ValueKey('nav-bar-scale')));
      expect(feed.dx, greaterThan(rail.dx));
      await t.tap(find.byKey(const ValueKey('nav-tab-2')));
      await t.pump();
      expect(selectedTab(t), 2);
    });
  }
}
