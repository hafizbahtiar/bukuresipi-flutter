import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/home/presentation/receipts_tab.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/receipts_repository.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../fakes.dart';
import '../receipts/receipts_fixtures.dart';

void main() {
  testWidgets(
    'a short parent that consumed the keyboard inset leaves room for receipts',
    (t) async {
      addTearDown(t.view.reset);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(600, 320);
      t.view.padding = const FakeViewPadding(top: 24);
      t.view.viewInsets = const FakeViewPadding(bottom: 160);
      await t.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ReceiptsRepository>.value(value: FakeReceipts()),
            ChangeNotifierProvider(
              create: (_) => AuthController(FakeAuthRepository()),
            ),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: ReceiptsTab()),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(t.getSize(find.byType(PageView)).height, greaterThan(0));
    },
  );

  testWidgets('the Receipts tab: spending first, Calories one switch away', (
    t,
  ) async {
    final repo = FakeReceipts()
      ..today = (
        eatenKcal: 900,
        target: 2000,
        hasEstimate: false,
        unknownEaten: 0,
        macros: null,
        receipts: const [],
        meals: const [],
      );
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ReceiptsRepository>.value(value: repo),
          ChangeNotifierProvider.value(
            value: AuthController(FakeAuthRepository()),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: [Locale('en'), Locale('ms')],
          home: ReceiptsTab(),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Receipts and calories'), findsOneWidget);
    expect(find.text('Calories'), findsWidgets);

    // One page: the switch changes what is under it (the hidden side is kept, offstage) while the title stays in place.
    expect(find.text('900 / 2000 kcal'), findsNothing);
    expect(find.byKey(const ValueKey('receipts-empty')), findsOneWidget);

    await t.tap(find.text('Calories').first);
    await t.pumpAndSettle();
    expect(find.text('900 / 2000 kcal'), findsOneWidget);
    expect(find.byKey(const ValueKey('receipts-empty')), findsNothing);
    expect(find.byType(Scaffold), findsOneWidget);

    await t.tap(find.text('Receipts').first);
    await t.pumpAndSettle();
    expect(find.text('Receipts and calories'), findsOneWidget);
    expect(find.byKey(const ValueKey('receipts-empty')), findsOneWidget);
  });

  testWidgets(
    'a switch reloads in place (no spinner); pulling from the header refreshes',
    (t) async {
      final repo = FakeReceipts();
      await t.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ReceiptsRepository>.value(value: repo),
            ChangeNotifierProvider.value(
              value: AuthController(FakeAuthRepository()),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            supportedLocales: [Locale('en'), Locale('ms')],
            home: ReceiptsTab(),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Calories').first);
      await t.pump(); // the reload has started, its answer not yet in
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await t.pumpAndSettle();

      // Back on Receipts: pull down from the very top of the page.
      await t.tap(find.text('Receipts').first);
      await t.pumpAndSettle();
      final calls = repo.statCalls;
      await t.fling(
        find.byKey(const ValueKey('receipts-empty')),
        const Offset(0, 400),
        1000,
      );
      await t.pumpAndSettle();
      expect(repo.statCalls, greaterThan(calls));
    },
  );

  testWidgets('swiping the page sideways turns Receipts to Calories and back', (
    t,
  ) async {
    final repo = FakeReceipts()
      ..today = (
        eatenKcal: 900,
        target: 2000,
        hasEstimate: false,
        unknownEaten: 0,
        macros: null,
        receipts: const [],
        meals: const [],
      );
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ReceiptsRepository>.value(value: repo),
          ChangeNotifierProvider.value(
            value: AuthController(FakeAuthRepository()),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: [Locale('en'), Locale('ms')],
          home: ReceiptsTab(),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.fling(
      find.byKey(const ValueKey('receipts-empty')),
      const Offset(-300, 0),
      1000,
    );
    await t.pumpAndSettle();
    expect(find.text('900 / 2000 kcal'), findsOneWidget);
    expect(find.byKey(const ValueKey('receipts-empty')), findsNothing);

    await t.fling(find.text('900 / 2000 kcal'), const Offset(300, 0), 1000);
    await t.pumpAndSettle();
    expect(find.text('Receipts and calories'), findsOneWidget);
    expect(find.byKey(const ValueKey('receipts-empty')), findsOneWidget);
  });
}
