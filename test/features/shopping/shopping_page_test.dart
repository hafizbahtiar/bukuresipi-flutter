import 'dart:async';

import 'package:bukuresipi_flutter/core/widgets/catalogue_photo.dart';
import 'package:bukuresipi_flutter/core/widgets/skeleton.dart';
import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/features/family/presentation/family_controller.dart';
import 'package:bukuresipi_flutter/features/shopping/domain/shopping.dart';
import 'package:bukuresipi_flutter/features/shopping/presentation/pages/shopping_page.dart';
import 'package:bukuresipi_flutter/features/shopping/presentation/shopping_controller.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:bukuresipi_flutter/features/recipes/domain/recipe.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../family/family_fixtures.dart';
import 'shopping_fixtures.dart';

void main() {
  late FakeShopping repo;
  late ShoppingController shopping;

  Future<void> pump(WidgetTester t, {FamilyController? family}) async {
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: shopping),
          ChangeNotifierProvider<FamilyController?>.value(value: family),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: [Locale('en'), Locale('ms')],
          home: ShoppingPage(),
        ),
      ),
    );
    await shopping.load();
    await t.pumpAndSettle();
  }

  setUp(() {
    repo = FakeShopping();
    shopping = ShoppingController(repo);
  });

  testWidgets('empty list says how to fill it', (t) async {
    await pump(t);
    expect(find.textContaining('Nothing to buy'), findsOneWidget);
  });

  testWidgets('grey rows until the first list arrives', (t) async {
    await pump(t);
    shopping.clear(); // as a fresh sign-in: nothing loaded yet
    repo.listGate = Completer();
    final loading = shopping.load();
    await t.pump();
    expect(find.byType(SkeletonBox), findsWidgets);
    expect(find.textContaining('Nothing to buy'), findsNothing);
    repo.listGate!.complete();
    await loading;
    await t.pump();
    expect(find.byType(SkeletonBox), findsNothing);
    expect(find.textContaining('Nothing to buy'), findsOneWidget);
  });

  testWidgets('offline, a tick stays and the page says it is sent later', (
    t,
  ) async {
    await shopping.addText('Sabun');
    await pump(t);
    repo
      ..saveError = const ApiException(ApiException.network)
      ..listError = const ApiException(ApiException.network);
    await t.tap(find.text('Sabun'));
    await t.pumpAndSettle();
    expect(find.text('1 of 1 bought'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    repo
      ..saveError = null
      ..listError = null;
    await t.tap(find.textContaining('not sent yet'));
    await t.pumpAndSettle();
    expect(find.textContaining('not sent yet'), findsNothing);
    expect(repo.items.single.done, isTrue);
  });

  testWidgets('opened offline in a family: its kept list is still offered', (
    t,
  ) async {
    repo.kept[true] = const [ShoppingItem(id: 'f', text: 'Beras', done: false)];
    repo.listError = const ApiException(ApiException.network);
    final family = FamilyController(FakeFamily()..down = true);
    await family.load();
    await pump(t, family: family);
    await t.tap(find.text('Family'));
    await t.pumpAndSettle();
    expect(find.text('Beras'), findsOneWidget);
  });

  testWidgets(
    'a failed refresh keeps the list and says so; a tap tries again',
    (t) async {
      await shopping.addText('Sabun');
      await pump(t);
      repo.listError = const ApiException(ApiException.network);
      await shopping.load();
      await t.pumpAndSettle();
      expect(find.text('Sabun'), findsOneWidget);
      repo.listError = null;
      await t.tap(find.textContaining('Could not refresh'));
      await t.pumpAndSettle();
      expect(find.textContaining('Could not refresh'), findsNothing);
      expect(find.text('Sabun'), findsOneWidget);
    },
  );

  testWidgets(
    'a recipe line shows its recipe and product hints; ticking moves it down and clear removes it',
    (t) async {
      await shopping.addRecipe('r-1');
      await shopping.addText('Sabun');
      await pump(t);
      expect(find.text('0 of 2 bought'), findsOneWidget);
      expect(find.text('For Nasi Lemak Ayam'), findsOneWidget);
      expect(
        find.textContaining(
          'e.g. Beras Super Special Tempatan Jati 5kg (Jati, Malaysia)',
          findRichText: true,
        ),
        findsOneWidget,
      );

      await t.tap(find.text('2 cawan beras putih'));
      await t.pumpAndSettle();
      expect(find.text('1 of 2 bought'), findsOneWidget);
      expect(shopping.items.map((i) => i.text), [
        'Sabun',
        '2 cawan beras putih',
      ]);
      expect(
        find.text('For Nasi Lemak Ayam'),
        findsNothing,
      ); // bought: hints hidden

      await t.tap(find.byTooltip('Clear bought items'));
      await t.pumpAndSettle();
      await t.tap(find.text('Clear bought items').last);
      await t.pumpAndSettle();
      expect(shopping.items.map((i) => i.text), ['Sabun']);
    },
  );

  testWidgets('a removed line can be undone; the server hears it only after', (
    t,
  ) async {
    await shopping.addText('Sabun');
    await shopping.addText('Beras');
    await pump(t);
    await t.tap(find.byTooltip('Remove').first);
    await t.pumpAndSettle();
    expect(find.text('Sabun'), findsNothing);
    await shopping.load(); // a reload must not bring it back meanwhile
    await t.pumpAndSettle();
    expect(find.text('Sabun'), findsNothing);
    await t.tap(find.text('Undo'));
    await t.pumpAndSettle();
    expect(find.text('Sabun'), findsOneWidget);
    expect(repo.items, hasLength(2));

    // Two in a row: the second message settles the first line.
    await t.tap(find.byTooltip('Remove').first);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Remove').first);
    await t.pumpAndSettle();
    expect(repo.items.map((i) => i.text), ['Beras']);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(repo.items, isEmpty);
    expect(shopping.items, isEmpty);
  });

  testWidgets('typing an item adds it', (t) async {
    await pump(t);
    await t.enterText(find.byType(TextField), 'Gula');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(find.text('Gula'), findsOneWidget);
    expect(repo.items.single.text, 'Gula');
  });

  testWidgets('a summed line names every recipe it came from', (t) async {
    repo.items = [
      const ShoppingItem(
        id: 'i1',
        text: '3.5 cawan Beras putih',
        done: false,
        recipes: [
          (id: 'r-1', name: 'Nasi Lemak Ayam'),
          (id: 'r-2', name: 'Nasi Goreng'),
        ],
      ),
    ];
    await pump(t);
    expect(find.text('3.5 cawan Beras putih'), findsOneWidget);
    expect(find.text('For Nasi Lemak Ayam, Nasi Goreng'), findsOneWidget);
  });

  testWidgets(
    '"See all" lists every catalogue product of the line\'s ingredient',
    (t) async {
      await shopping.addRecipe('r-1');
      await pump(t);
      final link = find
          .ancestor(
            of: find.textContaining('See all'),
            matching: find.byType(InkWell),
          )
          .first;
      expect(
        t.getSize(link).height,
        greaterThanOrEqualTo(kMinInteractiveDimension),
      );
      await t.tap(find.textContaining('See all'));
      await t.pumpAndSettle();
      expect(find.text('Products: Beras putih'), findsOneWidget);
      expect(
        find.text('Jati Signature Super Special Rice 10kg'),
        findsOneWidget,
      );
      expect(
        find.text('Jati · Serba Wangi Sdn Bhd · Malaysia'),
        findsOneWidget,
      );
      // The one with a photo shows it; the other has none.
      expect(find.byType(CataloguePhoto), findsOneWidget);
    },
  );

  testWidgets(
    'a product\'s brand, as the next step: use it for the ingredient, avoid it or its maker',
    (t) async {
      await shopping.addRecipe('r-1');
      await pump(t);
      await t.tap(find.textContaining('See all'));
      await t.pumpAndSettle();
      await t.tap(
        find.byKey(
          const ValueKey('product-Beras Super Special Tempatan Jati 5kg'),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Use Jati for Beras putih'), findsOneWidget);
      expect(find.text('Avoid Jati'), findsOneWidget);
      expect(
        find.text('Avoid everything from Serba Wangi Sdn Bhd'),
        findsOneWidget,
      );
      await t.tap(find.byKey(const ValueKey('brand-mine')));
      await t.pumpAndSettle();
      expect(repo.brandCalls, ['mine Beras putih Jati']);
      // Back on the list, still open, reloaded with the new tag.
      expect(find.text('Use Jati for Beras putih'), findsNothing);
      expect(find.text('Your brand'), findsNWidgets(2));
    },
  );

  testWidgets('a line whose products include my brand says so', (t) async {
    repo.items = const [
      ShoppingItem(
        id: 'i1',
        text: '2 cawan beras putih',
        done: false,
        ingredient: 'Beras putih',
        products: [
          ShoppingProduct(
            name: 'Beras Super Special Tempatan Jati 5kg',
            brand: 'Jati',
            mine: true,
          ),
        ],
      ),
    ];
    await pump(t);
    expect(find.text('Your brand: Jati'), findsOneWidget);
  });

  testWidgets(
    "a picked line says what the recipe uses and the reader's brand under it",
    (t) async {
      repo.items = const [
        ShoppingItem(
          id: 'i1',
          text: '200 ml santan',
          done: false,
          ingredient: 'Santan',
          recipes: [(id: 'r-1', name: 'Lemak')],
          pick: LinePick(
            kind: 'product',
            id: 7,
            name: 'Kara UHT 200ml',
            brand: 'Kara',
            avoided: true,
            photo: 'p-kara',
          ),
          products: [
            ShoppingProduct(
              name: 'Ayam Brand Santan',
              brand: 'Ayam Brand',
              mine: true,
            ),
          ],
        ),
      ];
      await pump(t);
      expect(find.textContaining('Recipe uses Kara UHT 200ml'), findsOneWidget);
      expect(
        find.textContaining('Ayam Brand Santan'),
        findsNothing,
      ); // the pick replaces the e.g. hint
      expect(find.text('Avoided'), findsOneWidget);
      expect(find.text('Your brand: Ayam Brand'), findsOneWidget);
      // The picked product's photo beside it.
      expect(
        find.byWidgetPredicate((w) => w is CataloguePhoto && w.id == 'p-kara'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'typing 2+ letters suggests catalogue names; tapping one adds it',
    (t) async {
      await pump(t);
      await t.enterText(find.byType(TextField), 'g');
      await t.pump(const Duration(milliseconds: 350));
      expect(find.text('Gula pasir'), findsNothing); // one letter: no lookup
      await t.enterText(find.byType(TextField), 'gula');
      await t.pump(const Duration(milliseconds: 350));
      await t.pumpAndSettle();
      expect(find.text('Gula melaka'), findsOneWidget);
      await t.tap(find.text('Gula melaka'));
      await t.pumpAndSettle();
      expect(shopping.items.map((i) => i.text), contains('Gula melaka'));
      expect(
        find.text('Gula pasir'),
        findsNothing,
      ); // suggestions cleared after adding
    },
  );

  testWidgets(
    'offline: a typed line says why it was not saved and goes back into the field',
    (t) async {
      await pump(t);
      repo.saveError = const ApiException('network');
      await t.enterText(find.byType(TextField), 'Telur');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(find.textContaining('Could not reach Bukuresipi'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Telur'), findsOneWidget);
      expect(shopping.items, isEmpty);
    },
  );

  test(
    'sections: to-buy lines by section A-Z, Other last, bought lines after',
    () {
      ShoppingItem i(String id, String? c, {bool done = false}) =>
          ShoppingItem(id: id, text: id, done: done, category: c);
      final rows = shoppingSections([
        i('bayam', 'Sayur'),
        i('typed', null),
        i('ayam', 'Protein'),
        i('gula', 'Lain'),
        i('sawi', 'Sayur'),
        i('old', 'Sayur', done: true),
      ]);
      expect(
        [for (final (h, it) in rows) it?.id ?? '# $h'],
        [
          '# Protein',
          'ayam',
          '# Sayur',
          'bayam',
          'sawi',
          '# ',
          'typed',
          'gula',
          'old',
        ],
      );
      // One section: no headers.
      expect(
        shoppingSections([i('a', 'Sayur'), i('b', 'Sayur')]).map((r) => r.$1),
        [null, null],
      );
    },
  );

  testWidgets('the list shows section headers, "Other" for unlinked lines', (
    t,
  ) async {
    repo.items = const [
      ShoppingItem(id: 'a', text: 'Bayam', done: false, category: 'Sayur'),
      ShoppingItem(id: 'b', text: 'Lilin', done: false),
    ];
    await pump(t);
    expect(find.text('Sayur'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);
  });
}
