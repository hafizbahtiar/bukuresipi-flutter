import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/features/shares/presentation/widgets/share_reading.dart';
import 'package:bukuresipi_flutter/features/auth/domain/user.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/family/presentation/family_controller.dart';
import 'package:bukuresipi_flutter/features/places/domain/place.dart';
import 'package:bukuresipi_flutter/features/places/domain/rating.dart';
import 'package:bukuresipi_flutter/features/places/domain/saver.dart';
import 'package:bukuresipi_flutter/features/places/presentation/pages/branch_edit_page.dart';
import 'package:bukuresipi_flutter/features/places/presentation/pages/branch_page.dart';
import 'package:bukuresipi_flutter/features/places/presentation/pages/place_detail_page.dart';
import 'package:bukuresipi_flutter/features/places/presentation/pages/places_list_page.dart';
import 'package:bukuresipi_flutter/features/places/presentation/places_controller.dart';
import 'package:bukuresipi_flutter/features/places/presentation/widgets/cover_picker_sheet.dart';
import 'package:bukuresipi_flutter/features/recipes/presentation/recipes_controller.dart';
import 'package:bukuresipi_flutter/core/router/base_page_transitions.dart';
import 'package:bukuresipi_flutter/features/places/presentation/pages/place_edit_page.dart';
import 'package:bukuresipi_flutter/features/places/presentation/place_photo_tag.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:async';

import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bukuresipi_flutter/features/places/presentation/widgets/merge_sheet.dart';
import 'package:bukuresipi_flutter/features/places/presentation/widgets/nearby_sheet.dart';
import 'package:bukuresipi_flutter/features/places/presentation/widgets/visibility_choice.dart';
import 'package:provider/provider.dart';

import 'package:bukuresipi_flutter/features/shares/domain/share.dart';
import 'package:bukuresipi_flutter/features/shares/domain/share_repository.dart';
import 'package:bukuresipi_flutter/features/shares/presentation/recent_shares.dart';

import '../../../fakes.dart';
import '../../family/family_fixtures.dart';
import '../../shares/presentation/share_intake_test.dart' show FakeShares;
import '../places_fixtures.dart';
import '../../recipes/recipes_fixtures.dart';

/// Space between the map picker and the search box below it.
double spacing(WidgetTester t) =>
    t.getTopLeft(find.byKey(const ValueKey('pin-search-query'))).dy -
    t.getBottomLeft(find.byKey(const ValueKey('pin-source-grab'))).dy;

/// Opens the first branch's actions: its ⋮ button, or a long press on the tile.
Future<void> branchMenu(WidgetTester t, {bool longPress = false}) async {
  final tile = find.byKey(const ValueKey('branch-b-1'));
  await t.ensureVisible(tile);
  if (longPress) {
    await t.longPress(tile);
  } else {
    await t.tap(find.descendant(of: tile, matching: find.byTooltip('More')));
  }
  await t.pumpAndSettle();
}

void main() {
  late FakePlaces repo;
  late PlacesController places;
  late FakeShares fakeShares;
  late FakeRecipes fakeRecipes;
  var shared = <Share>[];
  // A save reads the "Show my name" switch from the phone.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pump(
    WidgetTester t,
    Widget page, {
    String role = 'user',
    FamilyController? family,
  }) async {
    places = PlacesController(repo);
    await places.load();
    final recipes = RecipesController(fakeRecipes = FakeRecipes());
    await recipes.load();
    final shares = fakeShares = FakeShares()..recentList = shared;
    final auth = AuthController(
      FakeAuthRepository()
        ..session = true
        ..meResult = User(
          id: 'u-1',
          email: 'a@example.com',
          name: null,
          role: role,
          lang: 'en',
          emailVerified: true,
        ),
    );
    await auth.restore();
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: places),
          ChangeNotifierProvider.value(value: recipes),
          ChangeNotifierProvider.value(value: auth),
          Provider<ShareRepository>.value(value: shares),
          if (family != null)
            ChangeNotifierProvider<FamilyController?>.value(value: family),
          ChangeNotifierProvider(
            create: (_) =>
                RecentShares(shares, onFinished: () async {})..load(),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ms')],
          home: page,
        ),
      ),
    );
    await t.pump();
  }

  testWidgets(
    'short landscape keeps the focused name and draft when the keyboard opens',
    (t) async {
      addTearDown(t.view.reset);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(600, 320);
      t.view.padding = const FakeViewPadding(top: 24);
      final saved = place();
      repo = FakePlaces()..places = [saved];
      await pump(
        t,
        BranchEditPage(
          placeId: saved.id,
          branch: saved.branches.first,
          canEditShared: true,
          onSave: (_, _) async {},
        ),
        role: 'owner',
      );
      final field = find.byKey(const ValueKey('branch-label'));
      await t.ensureVisible(field);
      await t.enterText(field, 'Draft');
      t.view.viewInsets = const FakeViewPadding(bottom: 160);
      await t.pumpAndSettle();
      expect(field.hitTestable(), findsOneWidget);
      final input = find.descendant(
        of: field,
        matching: find.byType(EditableText),
      );
      expect(t.widget<EditableText>(input).focusNode.hasFocus, isTrue);
      expect(t.widget<TextField>(field).controller!.text, 'Draft');
      expect(find.byKey(const ValueKey('owner-strip')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('branch-save')).hitTestable(),
        findsOneWidget,
      );
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('branch-tab-details')), findsOneWidget);
      expect(t.widget<TextField>(field).controller!.text, 'Draft');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('the book lists saved places; a place without a pin says so', (
    t,
  ) async {
    repo = FakePlaces()
      ..places = [
        place(id: 'a', name: 'Kedai Kopi Ah Seng'),
        place(id: 'b', name: 'Mee Rebus Haji', lat: null),
      ];
    await pump(t, const PlacesListPage());
    expect(find.text('Kedai Kopi Ah Seng'), findsOneWidget);
    expect(find.text('Mee Rebus Haji'), findsOneWidget);
    expect(find.text('Location not found yet'), findsOneWidget);
    // The post says halal (the fixture's quote): tagged as such, never as certified.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('place-halal-tag-a')),
        matching: find.text('Says halal'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'the book tags a place with a valid JAKIM outlet; no claim, no tag',
    (t) async {
      repo = FakePlaces()
        ..places = [
          place(
            id: 'a',
            halal: null,
            cert: HalalCert(
              premise: 'X',
              expiresOn: DateTime(2099),
              url: 'https://www.halal.gov.my/x',
              checkedAt: DateTime(2026, 11, 17),
            ),
          ),
          place(id: 'b', name: 'Kedai B', halal: null),
        ];
      await pump(t, const PlacesListPage());
      expect(find.text('JAKIM halal'), findsOneWidget);
      expect(find.byKey(const ValueKey('place-halal-tag-b')), findsNothing);
    },
  );

  testWidgets('pulling the book down reloads places, recipes and shares', (
    t,
  ) async {
    repo = FakePlaces()..places = [place(id: 'a', name: 'Kedai Kopi Ah Seng')];
    await pump(t, const PlacesListPage());
    fakeRecipes.recipes = [recipe(id: 'r1', name: 'Ayam Masak Merah')];
    await t.fling(find.text('Kedai Kopi Ah Seng'), const Offset(0, 400), 1000);
    await t.pumpAndSettle();
    expect(find.text('Ayam Masak Merah'), findsOneWidget);
  });

  testWidgets(
    'the book has no FAB, and no Merge: it is the owner page\'s tool',
    (t) async {
      repo = FakePlaces()..places = [place(id: 'a', name: 'Kedai A')];
      await pump(t, const PlacesListPage(), role: 'owner');
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byKey(const ValueKey('book-merge')), findsNothing);
    },
  );

  test('sharedStart: the words every name starts with', () {
    expect(
      sharedStart(['Samurai Yakiniku Bangi', 'samurai yakiniku Setapak']),
      'Samurai Yakiniku',
    );
    expect(sharedStart(['Kedai A', 'Warung B']), '');
    expect(sharedStart(['Flow', 'Flow Bangi']), 'Flow');
  });

  testWidgets('an empty book tells the user how to add to it', (t) async {
    repo = FakePlaces();
    await pump(t, const PlacesListPage());
    expect(find.textContaining('Share a TikTok'), findsOneWidget);
  });

  testWidgets('an unreadable share can be retried or removed', (t) async {
    repo = FakePlaces();
    shared = [
      Share(
        id: 's1',
        status: 'done',
        kind: 'other',
        gaps: const ['unreadable'],
      ),
    ];
    await pump(t, const PlacesListPage());
    await t.pump(const Duration(milliseconds: 400)); // the row slides in
    expect(find.text('Try again'), findsOneWidget);

    await t.tap(find.text('Try again'));
    await t.pumpAndSettle();
    expect(fakeShares.retried, ['s1']);

    await t.tap(find.text('Remove'));
    await t.pumpAndSettle();
    expect(
      find.textContaining('Remove this post from your list'),
      findsOneWidget,
    );
    await t.tap(find.widgetWithText(FilledButton, 'Remove'));
    await t.pumpAndSettle();
    expect(fakeShares.dismissed, ['s1']);
    expect(find.text('Remove'), findsNothing);
  });

  testWidgets('a chain lists your branch and 10 more, then Show all', (
    t,
  ) async {
    final p = place(id: 'a');
    repo = FakePlaces()
      ..places = [
        p.copyWith(
          branches: [
            for (var i = 2; i <= 30; i++)
              Branch(id: 'b-$i', label: 'Cawangan $i'),
            ...p.branches,
          ],
        ),
      ];
    await pump(t, const PlaceDetailPage(id: 'a'));
    await tapKey(t, 'place-tab-branches');
    // Yours first, though the server sent it last.
    expect(find.byKey(const ValueKey('branch-b-1')), findsOneWidget);
    final more = find.byKey(const ValueKey('branches-show-all'));
    await t.scrollUntilVisible(
      more,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.byKey(const ValueKey('branch-b-11')), findsOneWidget);
    expect(find.byKey(const ValueKey('branch-b-12')), findsNothing);
    expect(find.text('Show all 30 branches'), findsOneWidget);
    await t.tap(more);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const ValueKey('branch-b-30')),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(more, findsNothing);
  });

  testWidgets('prices from receipts: a section only when the server has some', (
    t,
  ) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    await pump(t, const PlaceDetailPage(id: 'a'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('place-tab-prices')), findsNothing);

    await t.pumpWidget(const SizedBox()); // a fresh page, not the same state
    repo = FakePlaces()
      ..places = [place(id: 'a')]
      ..pricesList = [
        (name: 'TEH AIS', priceSen: 350, people: 3),
        (
          name: 'Nasi Lemak Ayam Goreng Berempah Special',
          priceSen: 1250,
          people: 12,
        ),
      ];
    await pump(t, const PlaceDetailPage(id: 'a'));
    await t.pumpAndSettle();
    await tapKey(t, 'place-tab-prices');
    expect(find.text('RM 3.50'), findsOneWidget);
    expect(find.text('3 people paid this'), findsOneWidget);
  });

  testWidgets('make this my branch: another branch of a saved place', (
    t,
  ) async {
    final p = place(id: 'a');
    repo = FakePlaces()
      ..places = [
        p.copyWith(
          branches: [
            ...p.branches,
            const Branch(id: 'b-2', label: 'Bangi'),
          ],
        ),
      ];
    await pump(t, const PlaceDetailPage(id: 'a'));
    await tapKey(t, 'place-tab-branches');
    expect(find.byKey(const ValueKey('branch-mine-b-1')), findsOneWidget);
    final tile = find.byKey(const ValueKey('branch-b-2'));
    await t.ensureVisible(tile);
    await t.tap(find.descendant(of: tile, matching: find.byTooltip('More')));
    await t.pumpAndSettle();
    await t.tap(find.text('Make this my branch'));
    await t.pumpAndSettle();
    expect(repo.myBranches, {'a': 'b-2'});
    expect(find.text('This is now your branch.'), findsOneWidget);
    expect(find.byKey(const ValueKey('branch-mine-b-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('branch-mine-b-1')), findsNothing);
    // Already yours: no such item.
    await t.tap(
      find.descendant(
        of: find.byKey(const ValueKey('branch-b-2')),
        matching: find.byTooltip('More'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Make this my branch'), findsNothing);
  });

  testWidgets(
    'halal is shown as the post\'s quote with its source, never as a badge',
    (t) async {
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      repo = FakePlaces()..places = [place(id: 'a')];
      await pump(t, const PlaceDetailPage(id: 'a'));
      await tapKey(t, 'place-tab-halal');
      expect(find.text('What the post says about halal'), findsOneWidget);
      expect(find.textContaining('Halal ya'), findsOneWidget);
      expect(find.text('Open the post'), findsOneWidget);
      expect(find.textContaining('not a halal certificate'), findsOneWidget);
      // "Halal" is only the tab's name, never a badge on the place.
      expect(find.text('Halal'), findsOneWidget);
      expect(
        find.text(
          'Bukuresipi does not certify halal. JAKIM certifies each outlet on its own and certificates change: check the certificate displayed at the premises.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'the place links to the post the user shared, when there is one',
    (t) async {
      repo = FakePlaces()
        ..places = [
          place(id: 'a', sourceUrl: 'https://www.tiktok.com/@makan/video/2'),
          place(id: 'b'),
        ];
      await pump(t, const PlaceDetailPage(id: 'a'));
      await tapKey(t, 'more-menu');
      expect(find.text('Open your post'), findsOneWidget);
      await closeMenu(t);
      await pump(t, const PlaceDetailPage(id: 'b'));
      await tapKey(t, 'more-menu');
      expect(find.text('Open your post'), findsNothing);
    },
  );

  testWidgets(
    'a JAKIM certificate shows on its branch with dates and JAKIM\'s link; expired stays, marked',
    (t) async {
      HalalCert cert(DateTime expires) => HalalCert(
        premise: 'NASI KANDAR PELITA - JALAN AMPANG',
        expiresOn: expires,
        url: 'https://www.halal.gov.my/x',
        checkedAt: DateTime(2026, 11, 17),
      );
      repo = FakePlaces()
        ..places = [
          place(id: 'a', halal: null, cert: cert(DateTime(2099, 1, 31))),
          place(id: 'b', halal: null, cert: cert(DateTime(2020, 1, 31))),
        ];
      await pump(t, const PlaceDetailPage(id: 'a'));
      // Under the name: a valid certificate is a JAKIM tag, in place of "No halal claim".
      expect(find.text('JAKIM halal · 1 outlet'), findsOneWidget);
      expect(find.text('No halal claim found'), findsNothing);
      await tapKey(t, 'place-tab-halal');
      expect(find.text('JAKIM halal certificate'), findsOneWidget);
      expect(find.text('NASI KANDAR PELITA - JALAN AMPANG'), findsOneWidget);
      expect(find.textContaining('Valid until Jan 31, 2099'), findsOneWidget);
      expect(find.text('Check on JAKIM'), findsOneWidget);
      expect(find.text('What the post says about halal'), findsNothing);
      await pump(t, const PlaceDetailPage(id: 'b'));
      expect(
        find.byKey(const ValueKey('place-jakim-tag')),
        findsNothing,
      ); // expired = no tag
      await tapKey(t, 'place-tab-halal');
      expect(find.textContaining('Expired Jan 31, 2020'), findsOneWidget);
    },
  );

  testWidgets(
    'the brand is on JAKIM but this outlet is not: said as not confirmed, with JAKIM\'s list; no check for users',
    (t) async {
      repo = FakePlaces()
        ..places = [
          place(
            id: 'a',
            halal: null,
            brand: (outlets: 22, url: 'https://www.halal.gov.my/brand'),
          ),
        ];
      await pump(t, const PlaceDetailPage(id: 'a'));
      await tapKey(t, 'place-tab-halal');
      expect(
        find.text('This brand has JAKIM-certified outlets'),
        findsOneWidget,
      );
      expect(
        find.text('JAKIM lists 22 premises under this name.'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Nasi Kandar Pelita Ampang: this outlet is not confirmed in JAKIM\'s directory.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('certifies each outlet separately'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('jakim-check-place')), findsNothing);
    },
  );

  testWidgets(
    'the owner works JAKIM from Edit place (the brand\'s outlets: pair, add as branch, own words) and Edit branch (Check)',
    (t) async {
      repo = FakePlaces()..places = [place(id: 'a', halal: null)];
      repo.outlets = (
        status: 'ok',
        url: 'https://www.halal.gov.my/x',
        rows: [
          (
            row: (
              premise: 'NASI KANDAR PELITA - JALAN AMPANG',
              company: null,
              address: '149 JALAN AMPANG, 50450',
              expiresOn: DateTime(2027, 1, 31),
            ),
            branchId: null,
            nearBranchId: 'b-1',
          ),
          (
            row: (
              premise: 'NASI KANDAR PELITA - BANGSAR',
              company: null,
              address: '1 JALAN TELAWI, 59100',
              expiresOn: DateTime(2027, 1, 31),
            ),
            branchId: null,
            nearBranchId: null,
          ),
        ],
        more: false,
      );
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      // The place page only shows: the owner's tools are on the edit pages.
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await tapKey(t, 'place-tab-halal');
      expect(find.byKey(const ValueKey('halal-empty')), findsOneWidget);
      expect(find.byKey(const ValueKey('jakim-outlet-0')), findsNothing);
      // Edit place > Halal: the brand's outlets, listed on open.
      await openPlaceEdit(t);
      // Its cover on top of Details, with Change (the place page has no owner tools).
      expect(find.byKey(const ValueKey('place-cover-field')), findsOneWidget);
      expect(find.byKey(const ValueKey('place-cover-change')), findsOneWidget);
      // JAKIM is asked only once the Halal tab opens (not on every Edit place).
      expect(repo.halalChecks, isEmpty);
      await tapKey(t, 'place-edit-tab-halal');
      expect(repo.halalChecks, ['place:r-a']);
      expect(find.text('2 outlets on JAKIM'), findsOneWidget);
      expect(
        find.text('Same postcode as Nasi Kandar Pelita Ampang'),
        findsOneWidget,
      );
      // The first is probably our branch (same postcode): one tap pairs it.
      await tapKey(t, 'jakim-pair-near-0');
      expect(repo.halalCerts, [
        (
          'b-1',
          'NASI KANDAR PELITA - JALAN AMPANG',
          'https://www.halal.gov.my/x',
        ),
      ]);
      // The second is not one of ours yet: its ⋮ sheet adds it as a branch with its certificate.
      await tapKey(t, 'jakim-more-1');
      await t.tap(find.text('Add as branch'));
      await t.pumpAndSettle();
      // Pair and add follow the book: no new JAKIM search.
      expect(repo.halalChecks, ['place:r-a']);
      expect(repo.siblings, [
        ('b-1', '1 JALAN TELAWI, 59100', null, 'NASI KANDAR PELITA - BANGSAR'),
      ]);
      // The field starts with the place's name (what the list searched).
      expect(
        t
            .widget<TextField>(find.byKey(const ValueKey('place-halal-query')))
            .controller!
            .text,
        isNotEmpty,
      );
      // Own words: the company name.
      await t.enterText(
        find.byKey(const ValueKey('place-halal-query')),
        'Pelita Sdn Bhd',
      );
      await tapKey(t, 'place-halal-search');
      expect(repo.halalChecks, contains('place:r-a:Pelita Sdn Bhd'));
      await t.pageBack();
      await t.pumpAndSettle();
      // Edit branch > Halal: Check JAKIM, or the owner's own words.
      await tapKey(t, 'place-tab-branches');
      await openBranchEdit(t);
      await tapKey(t, 'branch-tab-halal');
      String box() => t
          .widget<TextField>(find.byKey(const ValueKey('branch-halal-query')))
          .controller!
          .text;
      expect(box(), isEmpty); // no certificate: never our own name
      await tapKey(t, 'branch-halal-check');
      expect(repo.halalChecks.last, 'branch:b-1');
      expect(
        find.textContaining("no matching outlet in JAKIM's directory"),
        findsOneWidget,
      );
      await t.enterText(
        find.byKey(const ValueKey('branch-halal-query')),
        'Pelita Ampang',
      );
      await tapKey(t, 'branch-halal-search');
      expect(repo.halalChecks.last, 'branch:b-1:Pelita Ampang');
    },
  );

  testWidgets(
    'Edit branch: the certificate on Halal (search starts with its premise), its company on Company',
    (t) async {
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      repo = FakePlaces()
        ..places = [
          place(
            id: 'a',
            cert: HalalCert(
              premise: 'NASI KANDAR PELITA - JALAN AMPANG',
              expiresOn: DateTime(2028, 4, 15),
              url: 'https://www.halal.gov.my/x',
              checkedAt: DateTime.utc(2026, 11, 17),
            ),
          ),
        ]
        ..company = const BranchCompany(
          premise: 'NASI KANDAR PELITA - JALAN AMPANG',
          brand: 'Pelita',
          premiseAddress: '149 Jalan Ampang, 50450, Kuala Lumpur',
          company: HalalCompany(code: 'COMP-1', name: 'PELITA SDN BHD'),
        )
        ..refreshed = BranchCompany(
          status: 'ok',
          brand: 'Pelita',
          company: HalalCompany(
            code: 'COMP-1',
            name: 'PELITA SDN BHD',
            phone: '60321620000',
            website: 'www.pelita.com.my',
            readAt: DateTime.utc(2026, 11, 19),
          ),
        );
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await openBranchEdit(t);
      await tapKey(t, 'branch-tab-halal');
      expect(repo.companyCalls, ['get:b-1']);
      expect(
        t
            .widget<TextField>(find.byKey(const ValueKey('branch-halal-query')))
            .controller!
            .text,
        'NASI KANDAR PELITA - JALAN AMPANG', // JAKIM's own premise, not our name
      );
      expect(
        find.text('149 Jalan Ampang, 50450, Kuala Lumpur'),
        findsOneWidget,
      );
      // The certificate card: status at a glance, then JAKIM's rows and how it was linked.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('branch-cert-status')),
          matching: find.text('Valid'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('cert-brand')),
          matching: find.text('Pelita'),
        ),
        findsOneWidget,
      );
      expect(find.text('Apr 15, 2028'), findsOneWidget);
      expect(find.text('Matched by the JAKIM check'), findsOneWidget);

      await tapKey(t, 'branch-tab-company');
      expect(find.text('PELITA SDN BHD'), findsOneWidget);
      expect(find.text('Company page not read yet.'), findsOneWidget);
      await tapKey(t, 'branch-company-refresh');
      expect(repo.companyCalls.last, 'refresh:b-1');
      expect(find.text('60321620000'), findsOneWidget);
      expect(find.text('www.pelita.com.my'), findsOneWidget);
      expect(find.text('Read from JAKIM on Nov 19, 2026'), findsOneWidget);
      expect(find.text('Company info updated.'), findsOneWidget);
    },
  );

  testWidgets(
    'Edit branch > Company: no company yet = Same company as…, the owner picks a branch of the place',
    (t) async {
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      const kopi = HalalCompany(code: 'COMP-1', name: 'PELITA SDN BHD');
      repo = FakePlaces()
        ..places = [
          place(
            id: 'a',
            cert: HalalCert(
              premise: 'NASI KANDAR PELITA - JALAN AMPANG',
              expiresOn: DateTime(2028, 4, 15),
              url: 'https://www.halal.gov.my/x',
              checkedAt: DateTime.utc(2026, 11, 17),
            ),
          ),
        ]
        ..company = const BranchCompany(
          premise: 'NASI KANDAR PELITA - JALAN AMPANG',
          placeId: 'r-a',
        )
        ..placeCompaniesList = const [
          // This branch, and one with no company: neither is offered.
          (branchId: 'b-1', label: 'Pelita Ampang', info: BranchCompany()),
          (branchId: 'b-2', label: 'Pelita Cheras', info: BranchCompany()),
          (
            branchId: 'b-3',
            label: 'Pelita KLCC',
            info: BranchCompany(company: kopi),
          ),
        ]
        ..copied = const BranchCompany(
          premise: 'NASI KANDAR PELITA - JALAN AMPANG',
          placeId: 'r-a',
          company: kopi,
        );
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await openBranchEdit(t);
      await tapKey(t, 'branch-tab-company');
      await tapKey(t, 'branch-company-same');
      expect(repo.companyCalls.last, 'list:r-a');
      expect(find.text('PELITA SDN BHD\nPelita KLCC'), findsOneWidget);
      expect(find.textContaining('Pelita Cheras'), findsNothing);
      await t.tap(find.text('PELITA SDN BHD\nPelita KLCC'));
      await t.pumpAndSettle();
      expect(repo.companyCalls.last, 'copy:b-1:b-3');
      expect(find.byKey(const ValueKey('company-name')), findsOneWidget);
      expect(
        find.textContaining('Company taken from Pelita KLCC'),
        findsOneWidget,
      );
      // A company now: the pick is gone.
      expect(find.byKey(const ValueKey('branch-company-same')), findsNothing);
    },
  );

  testWidgets(
    'a branch with no certificate: Company says to link one first, asks nothing',
    (t) async {
      repo = FakePlaces()..places = [place(id: 'a')];
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await openBranchEdit(t);
      await tapKey(t, 'branch-tab-company');
      expect(find.textContaining('Link a JAKIM certificate'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('branch-company-refresh')),
        findsNothing,
      );
      expect(repo.companyCalls, isEmpty);
    },
  );

  testWidgets(
    'Book: Been there / Want to try with counts behind Filter, tap again for all',
    (t) async {
      repo = FakePlaces()
        ..places = [
          place(id: 'a', name: 'Kedai Satu', visited: true),
          place(id: 'b', name: 'Kedai Dua'),
          place(id: 'c', name: 'Kedai Tiga'),
        ];
      await pump(t, const PlacesListPage());
      // One chip row on the page; the rest is in the Filter sheet.
      expect(find.text('Been there · 1'), findsNothing);
      await tapKey(t, 'saved-filter-more');
      expect(find.text('Been there · 1'), findsOneWidget);
      expect(find.text('Want to try · 2'), findsOneWidget);
      await tapKey(t, 'book-visit-toTry');
      expect(find.text('Kedai Satu'), findsNothing);
      expect(find.text('Kedai Dua'), findsOneWidget);
      await tapKey(t, 'book-visit-been');
      expect(find.text('Kedai Satu'), findsOneWidget);
      expect(find.text('Kedai Dua'), findsNothing);
      await tapKey(t, 'book-visit-been'); // off again: everything
      expect(find.text('Kedai Dua'), findsOneWidget);
      expect(find.text('Kedai Satu'), findsOneWidget);
    },
  );

  testWidgets('Book: "Your regular" beside the halal tag, only on a regular', (
    t,
  ) async {
    repo = FakePlaces()
      ..places = [
        place(id: 'a', name: 'Kedai Satu', visited: true, regular: true),
        place(id: 'b', name: 'Kedai Dua', visited: true),
      ];
    await pump(t, const PlacesListPage());
    expect(find.byKey(const ValueKey('place-regular-tag-a')), findsOneWidget);
    expect(find.byKey(const ValueKey('place-halal-tag-a')), findsOneWidget);
    expect(find.byKey(const ValueKey('place-regular-tag-b')), findsNothing);
    expect(find.text('Your regular'), findsOneWidget);
  });

  testWidgets(
    'list All includes a nearby unsaved place, Mine only own saves, Family only family',
    (t) async {
      // Every row on screen: the list builds only what shows, and the filter rows push the nearby row down.
      t.view.physicalSize = const Size(2400, 6000);
      addTearDown(t.view.reset);
      repo = FakePlaces()
        ..places = [
          place(id: 'a', name: 'Kedai Satu'),
          place(
            id: 'b',
            name: 'Kedai Dua',
            mine: false,
            savedBy: [(name: 'Siti', isMe: false, userId: 'u-2', avatar: null)],
          ),
        ]
        ..nearbyResults = [
          nearbyBranch(branchId: 'b-1', name: 'Kedai Satu', saved: true),
          nearbyBranch(branchId: 'b-9', name: 'Warung Orang'),
        ];
      final family = FamilyController(FakeFamily()..current = aFamily());
      await family.load();
      await pump(
        t,
        PlacesListPage(locate: () async => (lat: 3.1, lng: 101.7)),
        family: family,
      );
      await t.pumpAndSettle();
      // The default is All; a book row wins over the same nearby row.
      expect(find.text('Kedai Satu'), findsOneWidget);
      expect(find.text('Kedai Dua'), findsOneWidget);
      expect(find.text('Warung Orang'), findsOneWidget);
      await tapKey(t, 'saved-filter-more');
      await tapKey(t, 'book-filter-mine');
      expect(find.text('Kedai Satu'), findsOneWidget);
      expect(find.text('Kedai Dua'), findsNothing);
      expect(find.text('Warung Orang'), findsNothing);
      await tapKey(t, 'book-filter-family');
      expect(find.text('Kedai Satu'), findsNothing);
      expect(find.text('Kedai Dua'), findsOneWidget);
      expect(find.text('Warung Orang'), findsNothing);
    },
  );

  testWidgets('the All / Mine / Family row is only for a user in a family', (
    t,
  ) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    await pump(t, PlacesListPage(locate: () async => null));
    expect(find.byKey(const ValueKey('saved-filter-more')), findsNothing);
    final family = FamilyController(FakeFamily()..current = aFamily());
    await family.load();
    await pump(t, PlacesListPage(locate: () async => null), family: family);
    await tapKey(t, 'saved-filter-more');
    expect(find.byKey(const ValueKey('book-filter-mine')), findsOneWidget);
    expect(find.byKey(const ValueKey('book-filter-family')), findsOneWidget);
  });

  testWidgets('with Been there / Want to try on, no nearby row shows', (
    t,
  ) async {
    repo = FakePlaces()
      ..places = [place(id: 'a', name: 'Kedai Satu', visited: true)]
      ..nearbyResults = [nearbyBranch(branchId: 'b-9', name: 'Warung Orang')];
    await pump(t, PlacesListPage(locate: () async => (lat: 3.1, lng: 101.7)));
    await t.pumpAndSettle();
    expect(find.text('Warung Orang'), findsOneWidget);
    await tapKey(t, 'saved-filter-more');
    await tapKey(t, 'book-visit-been');
    expect(find.text('Warung Orang'), findsNothing);
  });

  testWidgets('Filter counts what is on; its × clears it all', (t) async {
    repo = FakePlaces()
      ..places = [
        place(id: 'a', name: 'Kedai Satu', visited: true),
        place(id: 'b', name: 'Kedai Dua'),
      ];
    await pump(t, PlacesListPage(locate: () async => null));
    await tapKey(t, 'saved-filter-more');
    await tapKey(t, 'book-visit-been');
    await closeMenu(t);
    InputChip chip() =>
        t.widget<InputChip>(find.byKey(const ValueKey('saved-filter-more')));
    expect(chip().selected, isTrue);
    expect(find.text('Kedai Dua'), findsNothing);
    await t.tap(find.byTooltip('Clear filters'));
    await t.pumpAndSettle();
    expect(chip().selected, isFalse);
    expect(find.text('Kedai Dua'), findsOneWidget);
  });

  testWidgets('list All with no known position is the book only', (t) async {
    repo = FakePlaces()
      ..places = [place(id: 'a', name: 'Kedai Satu')]
      ..nearbyResults = [nearbyBranch(branchId: 'b-9', name: 'Warung Orang')];
    await pump(t, PlacesListPage(locate: () async => null));
    await t.pumpAndSettle();
    expect(find.text('Kedai Satu'), findsOneWidget);
    expect(find.text('Warung Orang'), findsNothing);
    expect(repo.nearbyCalls, isEmpty);
  });

  testWidgets('a nearby row in the list opens the unsaved-place sheet', (
    t,
  ) async {
    repo = FakePlaces()
      ..places = [place(id: 'a', name: 'Kedai Satu')]
      ..nearbyResults = [nearbyBranch(branchId: 'b-9', name: 'Warung Orang')];
    await pump(t, PlacesListPage(locate: () async => (lat: 3.1, lng: 101.7)));
    await t.pumpAndSettle();
    await tapKey(t, 'nearby-card-b-9');
    await t.pumpAndSettle();
    expect(find.byType(NearbySheet), findsOneWidget);
  });

  testWidgets(
    'Edit branch: tabs swipe; the search box starts with each map\'s own words, typed words stay',
    (t) async {
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      repo = FakePlaces()
        ..places = [place(id: 'a')]
        ..pinDefaults = {
          'osm': 'Nasi Kandar Pelita, Ampang',
          'here': 'Nasi Kandar Pelita, Ampang',
          'grab': 'Nasi Kandar Pelita',
          'jakim': 'nasi kandar pelita',
        };
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await openBranchEdit(t);
      // Swipe left from Branch: Find.
      Future<void> swipe() => t.flingFrom(
        t.getCenter(find.byType(PageView)),
        const Offset(-600, 0),
        1500,
      );
      await swipe();
      await t.pumpAndSettle();
      String box() => t
          .widget<TextField>(find.byKey(const ValueKey('pin-search-query')))
          .controller!
          .text;
      expect(box(), 'Nasi Kandar Pelita, Ampang'); // HERE, the first map
      await tapKey(t, 'pin-source-grab');
      expect(box(), 'Nasi Kandar Pelita');
      await t.enterText(
        find.byKey(const ValueKey('pin-search-query')),
        'Pelita Ampang Point',
      );
      await tapKey(t, 'pin-source-osm');
      expect(box(), 'Pelita Ampang Point'); // the owner's words stay
      expect(repo.pinSearches, isEmpty); // nothing asked yet
      // Swipe on: Halal.
      await swipe();
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('branch-halal-check')), findsOneWidget);
    },
  );

  testWidgets(
    'Edit place > Company: each certified branch with its company; Get all again reads each branch on its own',
    (t) async {
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      const kopi = HalalCompany(code: 'COMP-1', name: 'KOPITIAM SDN BHD');
      repo = FakePlaces()
        ..places = [place(id: 'a')]
        ..placeCompaniesList = const [
          (
            branchId: 'b-1',
            label: 'Pelita Ampang',
            info: BranchCompany(premise: 'P1', company: kopi),
          ),
          (
            branchId: 'b-3',
            label: 'Pelita Cheras',
            info: BranchCompany(premise: 'P3'),
          ),
        ]
        ..refreshed = const BranchCompany(
          status: 'ok',
          premise: 'P3',
          company: HalalCompany(
            code: 'COMP-1',
            name: 'KOPITIAM SDN BHD',
            phone: '60321620000',
          ),
        );
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await openPlaceEdit(t);
      expect(repo.companyCalls, isEmpty); // asked only when Company opens
      await tapKey(t, 'place-edit-tab-company');
      expect(repo.companyCalls, ['list:r-a']);
      // Each branch on its own: its company, or none yet.
      expect(find.text('KOPITIAM SDN BHD'), findsOneWidget);
      expect(find.textContaining('Pelita Cheras'), findsOneWidget);
      expect(find.textContaining('No company yet'), findsOneWidget);
      final go = find.byKey(const ValueKey('place-companies-refresh'));
      await t.ensureVisible(go);
      await t.tap(go);
      await t.pumpAndSettle();
      // One refresh per branch, in turn: never one branch's read applied to the others.
      expect(repo.companyCalls.skip(1), ['refresh:b-1', 'refresh:b-3']);
      expect(find.text('60321620000'), findsNWidgets(2));
      expect(find.text('Updated'), findsNWidgets(2));
      // One branch alone.
      await tapKey(t, 'place-company-refresh-b-3');
      expect(repo.companyCalls.last, 'refresh:b-3');
    },
  );

  testWidgets(
    'Edit place > Company: Get missing reads only branches with no company page read yet',
    (t) async {
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      repo = FakePlaces()
        ..places = [place(id: 'a')]
        ..placeCompaniesList = [
          (
            branchId: 'b-1',
            label: 'Pelita Ampang',
            info: BranchCompany(
              premise: 'P1',
              company: HalalCompany(
                code: 'COMP-1',
                name: 'KOPITIAM SDN BHD',
                readAt: DateTime(2026, 11, 1),
              ),
            ),
          ),
          // Only its name, from the directory row: its page still to read.
          (
            branchId: 'b-2',
            label: 'Pelita KLCC',
            info: const BranchCompany(
              premise: 'P2',
              company: HalalCompany(code: 'COMP-2', name: 'KLCC SDN BHD'),
            ),
          ),
          (
            branchId: 'b-3',
            label: 'Pelita Cheras',
            info: const BranchCompany(premise: 'P3'),
          ),
        ]
        ..refreshed = BranchCompany(
          status: 'ok',
          premise: 'P3',
          company: HalalCompany(
            code: 'COMP-3',
            name: 'CHERAS SDN BHD',
            readAt: DateTime(2026, 11, 19),
          ),
        );
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await openPlaceEdit(t);
      await tapKey(t, 'place-edit-tab-company');
      expect(find.text('Get missing (2)'), findsOneWidget);
      await tapKey(t, 'place-companies-missing');
      expect(repo.companyCalls.skip(1), ['refresh:b-2', 'refresh:b-3']);
      // Every page read: nothing missing, the button goes.
      expect(
        find.byKey(const ValueKey('place-companies-missing')),
        findsNothing,
      );
    },
  );

  testWidgets('no claim, no halal section', (t) async {
    repo = FakePlaces()..places = [place(id: 'a', halal: null)];
    await pump(t, const PlaceDetailPage(id: 'a'));
    expect(find.text('What the post says about halal'), findsNothing);
  });

  testWidgets(
    'removing says what it reaches: your own book, never other users',
    (t) async {
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      repo = FakePlaces()..places = [place(id: 'a')];
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await tapKey(t, 'more-menu');
      await t.tap(find.text('Remove from Saved'));
      await t.pumpAndSettle();
      // Only the caller's own save; the owner has no wider delete here.
      expect(find.byKey(const ValueKey('delete-scope-mine')), findsNothing);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(repo.removed, isEmpty);
    },
  );

  testWidgets(
    'a branch and the edit pages open with the standard transition, not the flip',
    (t) async {
      repo = FakePlaces()..places = [place(id: 'a')];
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      final branch = repo.places.single.branches.first;
      await t.tap(find.byKey(ValueKey('branch-${branch.id}')));
      await t.pumpAndSettle();
      expect(
        ModalRoute.of(t.element(find.byType(BranchPage))),
        isNot(isA<MaterialPageRoute<void>>()),
      );
      await tapKey(t, 'branch-edit');
      expect(
        ModalRoute.of(t.element(find.byType(BranchEditPage))),
        isA<PageRouteBuilder<bool>>(),
      );
    },
  );

  testWidgets('a matching place cover flies into branch detail', (t) async {
    repo = FakePlaces()
      ..places = [
        place(
          id: 'a',
          restaurantCover: 'same-cover',
          branchCover: 'same-cover',
        ),
      ];
    await t.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await pump(t, const PlaceDetailPage(id: 'a'));

    final tag = placePhotoTag('a');
    final sourceHero = find.byWidgetPredicate(
      (widget) => widget is Hero && widget.tag == tag,
    );
    expect(sourceHero, findsOneWidget);
    final sourceRect = t.getRect(sourceHero);

    await t.tap(find.byKey(const ValueKey('branch-b-1')));
    await t.pumpAndSettle();
    expect(find.byType(BranchPage), findsOneWidget);
    final destinationPhoto = find.byKey(const ValueKey('branch-photo'));
    expect(destinationPhoto, findsOneWidget);
    final destinationRect = t.getRect(destinationPhoto);

    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.byType(PlaceDetailPage), findsOneWidget);

    // Observe a second push mid-flight: the branch image must be between both page positions.
    await t.tap(find.byKey(const ValueKey('branch-b-1')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(BranchPage), findsOneWidget);

    // During flight this keyed branch image is rendered in the Navigator overlay.
    final flightPhoto = find.byKey(const ValueKey('branch-photo'));
    expect(flightPhoto, findsOneWidget);
    final flightRect = t.getRect(flightPhoto);
    expect(flightRect, isNot(sourceRect));
    expect(flightRect, isNot(destinationRect));

    await t.pumpAndSettle();
    final destinationHero = find.byWidgetPredicate(
      (widget) => widget is Hero && widget.tag == tag,
    );
    expect(destinationHero, findsOneWidget);
    expect(find.byKey(const ValueKey('branch-photo')), findsOneWidget);
  });

  testWidgets('remove asks first, then takes the place off the book', (
    t,
  ) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    await pump(t, const PlaceDetailPage(id: 'a'));
    // In the app bar's ⋮ menu: always in reach, no scrolling.
    await tapKey(t, 'more-menu');
    await t.tap(find.text('Remove from Saved'));
    await t.pumpAndSettle();
    expect(repo.removed, isEmpty);
    // A user has only their own book: no scope card.
    expect(find.byKey(const ValueKey('delete-scope-mine')), findsNothing);
    await t.tap(find.widgetWithText(FilledButton, 'Remove'));
    await t.pumpAndSettle();
    expect(repo.removed, ['a']);
    expect(places.places, isEmpty);
  });

  testWidgets('a branch without a pin offers Find location; a hit says so', (
    t,
  ) async {
    repo = FakePlaces()..places = [place(id: 'a', lat: null)];
    await pump(t, const PlaceDetailPage(id: 'a'));
    expect(find.text('Set on map'), findsOneWidget);
    await t.tap(find.text('Find location'));
    await t.pumpAndSettle();
    expect(repo.located, ['b-1']);
    expect(find.text('Found it. It is on your map now.'), findsOneWidget);
    expect(find.widgetWithText(AlertDialog, 'Set on map'), findsNothing);
  });

  testWidgets('Find location says plainly when it was already tried today', (
    t,
  ) async {
    repo = FakePlaces()
      ..places = [place(id: 'a', lat: null)]
      ..locateResult = LocateResult.triedToday;
    await pump(t, const PlaceDetailPage(id: 'a'));
    await t.tap(find.text('Find location'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.textContaining('already looked for this shop today'),
      findsOneWidget,
    );
    expect(find.widgetWithText(AlertDialog, 'Set on map'), findsOneWidget);
    await t.tap(find.widgetWithText(TextButton, 'OK'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets(
    'no one deletes a branch from the place page (the owner page does)',
    (t) async {
      repo = FakePlaces()..places = [place(id: 'a')];
      await pump(t, const PlaceDetailPage(id: 'a'));
      await branchMenu(t);
      expect(find.text('Delete branch'), findsNothing);
      await t.tapAt(const Offset(10, 10)); // closes the sheet
      await t.pumpAndSettle();

      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await branchMenu(t, longPress: true);
      expect(find.text('Delete branch'), findsNothing);
      expect(repo.deletedBranches, isEmpty);
    },
  );

  testWidgets('the owner edits a branch from the place page', (t) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    await t.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
    await t.tap(find.byKey(const ValueKey('branch-b-1')));
    await t.pumpAndSettle();
    // A user's pencil here is the personal edit, the owner's included.
    await tapKey(t, 'branch-edit');
    await t.pumpAndSettle();
    expect(find.text('Only you will see these changes.'), findsOneWidget);
    expect(find.byKey(const ValueKey('owner-strip')), findsNothing);
    expect(find.text('Suggest with AI'), findsNothing);

    await t.enterText(find.byKey(const ValueKey('branch-label')), 'Kedai Baru');
    final save = find.byKey(const ValueKey('branch-save'));
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();

    expect(repo.branchUpdates.single.label, 'Kedai Baru');
    expect(repo.branchUpdates.single.scope, BranchEditScope.personal);
  });

  testWidgets(
    'an owner account sees no owner strip, AI draft, JAKIM, pin numbers or delete on the branch page, and Edit saves scope self',
    (t) async {
      repo = FakePlaces()..places = [place(id: 'a')];
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await t.tap(find.byKey(const ValueKey('branch-b-1')));
      await t.pumpAndSettle();
      expect(find.byType(BranchPage), findsOneWidget);
      expect(find.byKey(const ValueKey('owner-strip')), findsNothing);
      expect(find.textContaining('Latitude'), findsNothing);
      expect(find.text('Check JAKIM'), findsNothing);
      await tapKey(t, 'more-menu');
      expect(find.text('Delete branch'), findsNothing);
      await closeMenu(t);

      await tapKey(t, 'branch-edit');
      expect(find.byKey(const ValueKey('owner-strip')), findsNothing);
      expect(find.text('Suggest with AI'), findsNothing);
      expect(find.byKey(const ValueKey('branch-tab-halal')), findsNothing);
      await t.enterText(
        find.byKey(const ValueKey('branch-label')),
        'Kedai Baru',
      );
      final save = find.byKey(const ValueKey('branch-save'));
      await t.ensureVisible(save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(repo.branchUpdates.single.scope, BranchEditScope.personal);
    },
  );

  testWidgets('the owner edits a branch for everyone from the owner page', (
    t,
  ) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
    await openBranchEdit(t);
    // One door: the owner edits for everyone, said by the strip under the bar.
    expect(find.byKey(const ValueKey('owner-strip')), findsOneWidget);

    await t.enterText(find.byKey(const ValueKey('branch-label')), 'Kedai Baru');
    await t.enterText(
      find.byKey(const ValueKey('branch-address')),
      'Jalan Baru',
    );
    final save = find.byKey(const ValueKey('branch-save'));
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();

    expect(repo.branchUpdates.single.label, 'Kedai Baru');
    expect(repo.branchUpdates.single.address, 'Jalan Baru');
    expect(repo.branchUpdates.single.lat, isNull);
    expect(repo.branchUpdates.single.lng, isNull);
    expect(repo.branchUpdates.single.scope, BranchEditScope.shared);
  });

  testWidgets(
    'Edit place: a picked cover shows as pending; only Save saves it',
    (t) async {
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      repo = FakePlaces()
        ..places = [place(id: 'a')]
        ..coverIds = ['aa', 'bb'];
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await openPlaceEdit(t);
      await tapKey(t, 'place-cover-change');
      await tapKey(t, 'cover-bb');
      expect(repo.coverPicks, isEmpty);
      expect(find.byKey(const ValueKey('place-cover-pending')), findsOneWidget);
      await tapKey(t, 'place-save');
      expect(repo.coverPicks, ['bb']);
    },
  );

  testWidgets('the owner edits the main place: name, category, type, cuisine', (
    t,
  ) async {
    // The cover sits on top of the form: a tall window keeps every field in reach.
    await t.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    repo = FakePlaces()..places = [place(id: 'a')];
    await pump(t, const PlaceDetailPage(id: 'a'));
    await tapKey(t, 'more-menu');
    expect(find.text('Edit place'), findsNothing);
    expect(find.text('Check branches'), findsNothing);
    await closeMenu(t);

    // The owner sees what any user sees here: their tools live on Owner > Places.
    await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
    await tapKey(t, 'more-menu');
    expect(find.text('Edit place'), findsNothing);
    expect(find.text('Check branches'), findsNothing);
    await closeMenu(t);

    await openPlaceEdit(t);
    // A name is required.
    await t.enterText(find.byKey(const ValueKey('place-name')), ' ');
    await t.tap(find.byKey(const ValueKey('place-save')));
    await t.pump();
    expect(find.text("Enter the place's name."), findsOneWidget);
    expect(repo.restaurantUpdates, isEmpty);

    await t.enterText(find.byKey(const ValueKey('place-name')), 'Kedai Baru');
    // Food (the default) offers cuisine and food types.
    expect(find.byKey(const ValueKey('place-cuisine')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('place-subcategory')));
    await t.pumpAndSettle();
    await t.tap(find.text('Mamak'));
    await t.pumpAndSettle();
    expect(find.text('Mamak'), findsOneWidget);
    // A shop: no cuisine, and the food type is cleared.
    await t.tap(find.byKey(const ValueKey('place-category')));
    await t.pumpAndSettle();
    await t.tap(find.text('Shop'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('place-cuisine')), findsNothing);
    expect(find.text('Mamak'), findsNothing);
    await t.tap(find.byKey(const ValueKey('place-subcategory')));
    await t.pumpAndSettle();
    await t.tap(find.text('Market'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('place-save')));
    await t.pumpAndSettle();
    final saved = repo.restaurantUpdates.single;
    expect(
      (saved.$2, saved.$3, saved.$4, saved.$5),
      ('Kedai Baru', 'shop', 'market', null),
    );
    expect(find.byKey(const ValueKey('place-save')), findsNothing);
  });

  testWidgets(
    'the branch page: a JAKIM tag and its certificate in Halal; none = the brand note, else nothing known',
    (t) async {
      final cert = HalalCert(
        premise: 'NASI KANDAR PELITA - JALAN AMPANG',
        expiresOn: DateTime(2099, 1, 31),
        url: 'https://www.halal.gov.my/x',
        checkedAt: DateTime(2026, 11, 17),
      );
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      Future<void> open(Place p) async {
        repo = FakePlaces()..places = [p];
        await pump(t, PlaceDetailPage(id: p.id));
        await t.tap(find.byKey(const ValueKey('branch-b-1')));
        await t.pumpAndSettle();
      }

      await open(place(id: 'a', halal: null, cert: cert));
      expect(find.byKey(const ValueKey('halal-cert-b-1')), findsOneWidget);
      expect(find.text('JAKIM halal'), findsWidgets); // the tag
      await t.pageBack();
      await t.pumpAndSettle();
      await open(
        place(
          id: 'c',
          halal: null,
          brand: (outlets: 22, url: 'https://www.halal.gov.my/brand'),
        ),
      );
      expect(find.byKey(const ValueKey('halal-brand')), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await open(place(id: 'd', halal: null));
      expect(find.byKey(const ValueKey('branch-halal-empty')), findsOneWidget);
    },
  );

  testWidgets(
    'a branch\'s own photo tops its page; the owner takes one in Edit branch (saved at once)',
    (t) async {
      final p = place(id: 'a');
      repo = FakePlaces()
        ..places = [
          Place(
            id: p.id,
            sourceUrl: p.sourceUrl,
            note: null,
            createdAt: p.createdAt,
            branchId: 'b-1',
            restaurant: p.restaurant,
            branches: [
              Branch(
                id: 'b-1',
                label: 'Pelita Ampang',
                lat: 3.1,
                lng: 101.7,
                pinSource: 'osm',
                cover: 'c1',
              ),
            ],
          ),
        ];
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await t.tap(find.byKey(const ValueKey('branch-b-1')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('branch-photo')), findsOneWidget);
      // The photo is the shared branch's: the owner's page edits it (a user's edit has no cover field).
      await openBranchEdit(t);
      expect(find.byKey(const ValueKey('branch-cover-field')), findsOneWidget);
      await tapKey(t, 'branch-cover-remove');
      expect(repo.branchCovers, [('b-1', null)]);
    },
  );

  testWidgets(
    'Edit branch photo search starts on open; Remove discards a draft before deleting the saved photo',
    (t) async {
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      repo = FakePlaces()
        ..places = [place(id: 'a', branchCover: 'saved-cover')]
        ..branchCoverPhotoResults = ['https://example.test/ai-cover.jpg'];
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await openBranchEdit(t);

      await tapKey(t, 'branch-cover-ai-search');
      expect(repo.branchCoverPhotoSearches, ['b-1']);
      expect(find.byKey(const ValueKey('cover-ai-search')), findsNothing);
      expect(
        find.byKey(const ValueKey('cover-ai-search-again')),
        findsOneWidget,
      );
      await tapKey(t, 'cover-ai-search-again');
      expect(repo.branchCoverPhotoSearches, ['b-1', 'b-1']);
      await tapKey(t, 'ai-cover-photo-0');
      expect(find.byKey(const ValueKey('branch-cover-draft')), findsOneWidget);

      await tapKey(t, 'branch-cover-remove');
      expect(repo.branchCovers, isEmpty);
      expect(find.byKey(const ValueKey('branch-cover-draft')), findsNothing);
      expect(
        find.byKey(const ValueKey('branch-existing-cover')),
        findsOneWidget,
      );

      // A second Remove now targets the saved cover.
      await tapKey(t, 'branch-cover-remove');
      expect(repo.branchCovers, [('b-1', null)]);
    },
  );

  testWidgets(
    'Edit branch can remove an AI draft with no saved cover and Save will not restore it',
    (t) async {
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      repo = FakePlaces()
        ..places = [place(id: 'a')]
        ..branchCoverPhotoResults = ['https://example.test/ai-cover.jpg'];
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await openBranchEdit(t);
      await tapKey(t, 'branch-cover-ai-search');
      await tapKey(t, 'ai-cover-photo-0');
      await tapKey(t, 'branch-cover-remove');

      expect(find.byKey(const ValueKey('branch-cover-draft')), findsNothing);
      expect(find.byKey(const ValueKey('branch-cover-remove')), findsNothing);
      expect(repo.branchCovers, isEmpty);
      await tapKey(t, 'branch-save');
      expect(repo.branchCovers, isEmpty);
    },
  );

  testWidgets(
    'Edit place photo search starts on open, labels results distinctly, and saves only on Save',
    (t) async {
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      repo = FakePlaces()
        ..places = [place(id: 'a')]
        ..restaurantCoverPhotoResults = [
          'https://example.test/cover-1.jpg',
          'https://example.test/cover-2.jpg',
        ];
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await openPlaceEdit(t);
      await tapKey(t, 'place-cover-ai-search');

      expect(repo.restaurantCoverPhotoSearches, ['r-a']);
      expect(find.byKey(const ValueKey('cover-ai-search')), findsNothing);
      expect(
        find.byKey(const ValueKey('cover-ai-search-again')),
        findsOneWidget,
      );
      final semantics = t.ensureSemantics();
      try {
        final firstPhoto = find.bySemanticsLabel('Use photo 1');
        final secondPhoto = find.bySemanticsLabel('Use photo 2');
        expect(firstPhoto, findsOneWidget);
        expect(secondPhoto, findsOneWidget);
        final firstPhotoNode = t.getSemantics(firstPhoto);
        expect(firstPhotoNode.label, 'Use photo 1');
        expect(
          firstPhotoNode.getSemanticsData().flagsCollection.isButton,
          isTrue,
        );
      } finally {
        semantics.dispose();
      }

      final firstTile = find.byKey(const ValueKey('ai-cover-photo-0'));
      final firstImage = find.descendant(
        of: firstTile,
        matching: find.byType(Image),
      );
      final image = t.widget<Image>(firstImage);
      final loading = image.loadingBuilder!(
        t.element(firstImage),
        const SizedBox.shrink(),
        const ImageChunkEvent(
          cumulativeBytesLoaded: 25,
          expectedTotalBytes: 50,
        ),
      );
      expect(loading, isA<Center>());
      final ring =
          ((loading as Center).child as SizedBox).child
              as CircularProgressIndicator;
      expect(ring.key, const ValueKey('ai-cover-photo-loading-0'));
      expect(ring.value, 0.5);

      await tapKey(t, 'ai-cover-photo-0');
      expect(repo.coverUrls, isEmpty);
      expect(find.byKey(const ValueKey('place-cover-pending')), findsOneWidget);
      await tapKey(t, 'place-save');
      expect(repo.coverUrls, [('r-a', 'https://example.test/cover-1.jpg')]);
    },
  );

  testWidgets('AI cover search shows an error and empty result with a retry', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    repo = FakePlaces()
      ..places = [place(id: 'a')]
      ..restaurantCoverPhotoSearchError = StateError('offline');
    await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
    await openPlaceEdit(t);
    await tapKey(t, 'place-cover-ai-search');

    expect(repo.restaurantCoverPhotoSearches, ['r-a']);
    expect(find.byKey(const ValueKey('cover-ai-search-again')), findsOneWidget);
    final l = AppLocalizations.of(
      t.element(find.byKey(const ValueKey('cover-ai-search-again'))),
    );
    expect(find.text(l.errUnknown), findsOneWidget);

    repo.restaurantCoverPhotoSearchError = null;
    await tapKey(t, 'cover-ai-search-again');
    expect(repo.restaurantCoverPhotoSearches, ['r-a', 'r-a']);
    expect(
      find.text(
        "AI couldn't verify a suitable photo. Try again later or use your own photo.",
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('cover-ai-search-again')), findsOneWidget);
  });

  testWidgets(
    'Edit place closes after a cover-save failure so retry cannot resubmit saved details',
    (t) async {
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      repo = FakePlaces()
        ..places = [place(id: 'a')]
        ..restaurantCoverPhotoResults = ['https://example.test/cover.jpg']
        ..coverUrlError = StateError('cover failed');
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await openPlaceEdit(t);
      await t.enterText(find.byKey(const ValueKey('place-name')), 'New name');
      await tapKey(t, 'place-cover-ai-search');
      await tapKey(t, 'ai-cover-photo-0');
      await tapKey(t, 'place-save');

      expect(repo.restaurantUpdates, hasLength(1));
      expect(repo.coverUrls, [('r-a', 'https://example.test/cover.jpg')]);
      expect(find.byKey(const ValueKey('place-save')), findsNothing);
    },
  );

  testWidgets(
    'Edit place stays open when detail saving fails, then retries the update',
    (t) async {
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      repo = FakePlaces()
        ..places = [place(id: 'a')]
        ..restaurantUpdateError = StateError('update failed');
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await openPlaceEdit(t);
      await t.enterText(find.byKey(const ValueKey('place-name')), 'New name');

      await tapKey(t, 'place-save');
      expect(find.byKey(const ValueKey('place-save')), findsOneWidget);
      expect(repo.restaurantUpdates, isEmpty);

      repo.restaurantUpdateError = null;
      await tapKey(t, 'place-save');
      expect(repo.restaurantUpdates, hasLength(1));
      expect(repo.restaurantUpdates.single.$2, 'New name');
      expect(find.byKey(const ValueKey('place-save')), findsNothing);
    },
  );

  testWidgets(
    'a cancelled or failed branch photo upload preserves the AI draft; success replaces it',
    (t) async {
      String? selectedPath;
      repo = FakePlaces()
        ..places = [place(id: 'a')]
        ..branchCoverUploadError = StateError('upload failed');
      await pump(
        t,
        _BranchCoverHarness(photoPicker: (_, _) async => selectedPath),
        role: 'owner',
      );
      final gallery = find.byKey(const ValueKey('branch-cover-gallery'));
      await t.ensureVisible(gallery);
      await t.pumpAndSettle();

      await tapKey(t, 'branch-cover-gallery'); // user cancelled the picker
      expect(find.byKey(const ValueKey('branch-cover-draft')), findsOneWidget);
      expect(repo.branchCovers, isEmpty);

      selectedPath = '/tmp/shop-front.jpg';
      await tapKey(t, 'branch-cover-gallery'); // upload failed
      expect(find.byKey(const ValueKey('branch-cover-draft')), findsOneWidget);
      expect(repo.branchCovers, isEmpty);

      repo.branchCoverUploadError = null;
      // The failure's snack bar covers the button on a short landscape screen: let it go first.
      t
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
          .removeCurrentSnackBar();
      await t.pumpAndSettle();
      await tapKey(t, 'branch-cover-gallery'); // upload succeeded
      expect(repo.branchCovers, [('b-1', 'file:/tmp/shop-front.jpg')]);
      expect(find.byKey(const ValueKey('branch-cover-draft')), findsNothing);
    },
  );

  testWidgets('a branch opens in view mode; the pencil switches to edit', (
    t,
  ) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
    final tile = find.byKey(const ValueKey('branch-b-1'));
    await t.ensureVisible(tile);
    await t.tap(tile);
    await t.pumpAndSettle();
    // View mode: the facts, read only.
    expect(find.byType(TextField), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('branch-view-address')),
        matching: find.text('—'),
      ),
      findsOneWidget,
    );
    await t.tap(find.byKey(const ValueKey('branch-edit')));
    await t.pumpAndSettle();
    await t.enterText(
      find.byKey(const ValueKey('branch-address')),
      'Jalan Baru',
    );
    await t.tap(find.byKey(const ValueKey('branch-save')));
    await t.pumpAndSettle();
    expect(repo.branchUpdates.single.address, 'Jalan Baru');
    // Saved: back on the view page.
    expect(find.byKey(const ValueKey('branch-edit')), findsOneWidget);
  });

  testWidgets('town and state are dropdowns from the server list', (t) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    await pump(t, const PlaceDetailPage(id: 'a'));
    await openBranchEdit(t);
    TextEditingController ctl(String key) => t
        .widget<TextField>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(TextField),
          ),
        )
        .controller!;
    // A town picked first brings its state.
    final city = find.byKey(const ValueKey('branch-city'));
    await t.ensureVisible(city);
    await t.tap(city);
    await t.pumpAndSettle();
    await t.tap(find.text('Ketereh').last);
    await t.pumpAndSettle();
    expect(ctl('branch-state').text, 'Kelantan');
    // Another state clears a town that is not in it; its towns are the only ones listed.
    final state = find.byKey(const ValueKey('branch-state'));
    await t.ensureVisible(state);
    await t.tap(state);
    await t.pumpAndSettle();
    await t.tap(find.text('Selangor').last);
    await t.pumpAndSettle();
    expect(ctl('branch-city').text, '');
    await t.tap(city);
    await t.pumpAndSettle();
    expect(find.text('Kajang'), findsWidgets);
    expect(find.text('Ketereh'), findsNothing);
    await t.tap(find.text('Kajang').last);
    await t.pumpAndSettle();
    final save = find.byKey(const ValueKey('branch-save'));
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();
    expect(repo.branchUpdates.single.city, 'Kajang');
    expect(repo.branchUpdates.single.state, 'Selangor');
  });

  testWidgets('a user can edit a branch for themselves only', (t) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    await pump(t, const PlaceDetailPage(id: 'a'));

    await openBranchEdit(t, shared: false);
    expect(find.text('Only you will see these changes.'), findsOneWidget);
    expect(find.byKey(const ValueKey('owner-strip')), findsNothing);
    expect(find.text('Suggest with AI'), findsNothing);

    await t.enterText(find.byKey(const ValueKey('branch-label')), 'My Kedai');
    final save = find.byKey(const ValueKey('branch-save'));
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();

    expect(repo.branchUpdates.single.label, 'My Kedai');
    expect(repo.branchUpdates.single.scope, BranchEditScope.personal);
    expect(find.text('Saved for you.'), findsOneWidget);
  });

  testWidgets('a branch row shows its rating as one line, without overflow', (
    t,
  ) async {
    repo = FakePlaces()
      ..places = [
        place(
          id: 'a',
          rating: const RatingSummary(average: 4.3, count: 7, canRate: true),
        ),
      ]
      ..ratingResult = const RatingSummary(
        average: 4.3,
        count: 7,
        mine: 4,
        canRate: true,
      );
    t.view.physicalSize = const Size(320 * 3, 640 * 3); // a small phone
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await pump(t, const PlaceDetailPage(id: 'a'));
    expect(find.byKey(const ValueKey('rating-star-4')), findsNothing);
    expect(find.textContaining('4.3 · 7 ratings'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the owner reviews an AI draft before saving it', (t) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    repo.suggestion = const BranchSuggestion(
      draft: BranchDraft(
        label: 'AI Label',
        address: 'AI Address',
        city: 'AI City',
        state: 'Selangor',
        lat: 2.991234,
        lng: 101.791234,
      ),
      sources: ['nominatim'],
      aiUsed: true,
      changed: true,
      summary: 'Cleaned from the map.',
    );
    await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
    await openBranchEdit(t);

    await tapKey(t, 'branch-tab-find');
    final suggest = find.text('Suggest with AI');
    await t.ensureVisible(suggest);
    await t.tap(suggest);
    await t.pumpAndSettle();

    expect(repo.suggested, ['b-1']);
    expect(find.text('AI draft — review before saving'), findsOneWidget);
    expect(find.text('Source: OpenStreetMap'), findsOneWidget);
    expect(
      find.text(
        "Already filled into the Branch tab. Untick any you don't want.",
      ),
      findsOneWidget,
    );
    // The owner leaves the AI's address: the form goes back to the current one; ticked again, the AI's returns.
    final address = find.descendant(
      of: find.byKey(const ValueKey('draft-address')),
      matching: find.byType(Checkbox),
    );
    await t.ensureVisible(address);
    await t.tap(address);
    await t.pumpAndSettle();
    // The form is on the Branch tab (kept, offstage, while Find shows).
    String text(String key) => t
        .widget<TextField>(find.byKey(ValueKey(key), skipOffstage: false))
        .controller!
        .text;
    expect(text('branch-address'), '');
    await t.tap(address);
    await t.pumpAndSettle();
    expect(text('branch-address'), 'AI Address');
    await t.tap(address);
    await t.pumpAndSettle();
    expect(find.text('AI'), findsWidgets);
    expect(
      t
          .widget<TextField>(
            find.byKey(const ValueKey('branch-label'), skipOffstage: false),
          )
          .controller!
          .text,
      'AI Label',
    );
    expect(
      t
          .widget<TextField>(
            find.byKey(const ValueKey('branch-lat'), skipOffstage: false),
          )
          .controller!
          .text,
      '2.991234',
    );

    final save = find.byKey(const ValueKey('branch-save'));
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();

    expect(repo.branchUpdates.single.label, 'AI Label');
    expect(repo.branchUpdates.single.lat, 2.991234);
    expect(
      repo.branchUpdates.single.address,
      isNull,
    ); // unticked: kept as it was (none)
    expect(repo.branchUpdates.single.city, 'AI City');
    expect(repo.branchUpdates.single.state, 'Selangor');
    expect(repo.branchUpdates.single.lng, 101.791234);
    expect(repo.branchUpdates.single.scope, BranchEditScope.shared);
  });

  testWidgets(
    'the draft offers web photos and page links; a picked photo becomes the branch photo when it is saved',
    (t) async {
      repo = FakePlaces()..places = [place(id: 'a')];
      repo.suggestion = const BranchSuggestion(
        draft: BranchDraft(label: 'AI Label'),
        sources: [],
        aiUsed: true,
        changed: true,
        pages: [(url: 'https://www.flow.my/bangi', title: 'FLOW Bangi')],
        photos: ['https://flow.my/a.jpg', 'https://flow.my/b.jpg'],
        placeId: 'r-9',
      );
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await openBranchEdit(t);
      await tapKey(t, 'branch-tab-find');
      final suggest = find.text('Suggest with AI');
      await t.ensureVisible(suggest);
      await t.tap(suggest);
      await t.pumpAndSettle();

      expect(find.widgetWithText(ActionChip, 'flow.my'), findsOneWidget);
      final photo = find.byKey(
        const ValueKey('draft-photo-https://flow.my/b.jpg'),
      );
      await t.ensureVisible(photo);
      await t.tap(photo);
      await t.pumpAndSettle();

      final save = find.byKey(const ValueKey('branch-save'));
      await t.ensureVisible(save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(repo.branchUpdates.single.label, 'AI Label');
      // The outlet's own photo; the place's cover is untouched (Edit place may take it from the branch).
      expect(repo.branchCovers, [('b-1', 'https://flow.my/b.jpg')]);
      expect(repo.coverUrls, isEmpty);
    },
  );

  testWidgets(
    'the draft\'s JAKIM rows show in the Halal tab with the AI pick marked; Save stores one at once',
    (t) async {
      repo = FakePlaces()..places = [place(id: 'a')];
      repo.suggestion = BranchSuggestion(
        draft: const BranchDraft(label: 'AI Label'),
        sources: const ['jakim'],
        aiUsed: true,
        changed: true,
        jakim: (
          url: 'https://www.halal.gov.my/index.php?cari=pelita',
          rows: [
            (
              premise: 'NASI KANDAR PELITA - JALAN AMPANG',
              company: 'PELITA SDN BHD',
              address: '149 JALAN AMPANG, 50450, Kuala Lumpur',
              expiresOn: DateTime(2026, 11, 30),
            ),
            (
              premise: 'NASI KANDAR PELITA - KLCC',
              company: 'PELITA SDN BHD',
              address: 'LOT 1, 50088, Kuala Lumpur',
              expiresOn: DateTime(2027, 1, 31),
            ),
          ],
          pick: 0,
        ),
      );
      await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
      await openBranchEdit(t);
      await tapKey(t, 'branch-tab-find');
      final suggest = find.text('Suggest with AI');
      await t.ensureVisible(suggest);
      await t.tap(suggest);
      await t.pumpAndSettle();

      // The Find tab only says where they are.
      expect(
        find.text('JAKIM: outlets found. Pick one in the Halal tab.'),
        findsOneWidget,
      );
      await tapKey(t, 'branch-tab-halal');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('jakim-row-0')),
          matching: find.text('NASI KANDAR PELITA - JALAN AMPANG'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('valid until Nov 30, 2026'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('jakim-row-0')),
          matching: find.text('AI pick'),
        ),
        findsOneWidget,
      );
      // The owner disagrees: KLCC instead.
      await t.ensureVisible(find.byKey(const ValueKey('jakim-save-1')));
      await tapKey(t, 'jakim-save-1');
      expect(repo.halalCerts, [
        (
          'b-1',
          'NASI KANDAR PELITA - KLCC',
          'https://www.halal.gov.my/index.php?cari=pelita',
        ),
      ]);
    },
  );

  testWidgets('unpairing an outlet in Edit place asks first', (t) async {
    const premise = 'NASI KANDAR PELITA - JALAN AMPANG';
    repo = FakePlaces()
      ..places = [
        place(
          id: 'a',
          cert: HalalCert(
            premise: premise,
            expiresOn: DateTime(2030),
            checkedAt: DateTime(2026, 12),
            url: 'https://www.halal.gov.my/x',
          ),
        ),
      ]
      ..outlets = (
        status: 'ok',
        url: 'https://www.halal.gov.my/x',
        rows: [
          (
            row: (
              premise: premise,
              company: null,
              address: '149 JALAN AMPANG, 50450',
              expiresOn: DateTime(2030),
            ),
            branchId: 'b-1',
            nearBranchId: null,
          ),
        ],
        more: false,
      );
    await t.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
    await openPlaceEdit(t);
    await tapKey(t, 'place-edit-tab-halal');
    await tapKey(t, 'jakim-unpair-0');
    await tapKey(t, 'dialog-cancel');
    expect(repo.halalCerts, isEmpty);
    await tapKey(t, 'jakim-unpair-0');
    await tapKey(t, 'dialog-confirm');
    expect(repo.halalCerts, [('b-1', null, '')]);
  });

  testWidgets('removing a halal certificate asks first', (t) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    await pump(
      t,
      BranchEditPage(
        placeId: 'a',
        branch: Branch(
          id: 'b-1',
          halalCert: HalalCert(
            premise: 'NASI KANDAR PELITA',
            expiresOn: DateTime(2030),
            checkedAt: DateTime(2026, 12),
            url: 'https://www.halal.gov.my/x',
          ),
        ),
        canEditShared: true,
        onSave: (_, _) async {},
      ),
      role: 'owner',
    );
    await tapKey(t, 'branch-tab-halal');
    await tapKey(t, 'branch-halal-remove');
    await tapKey(t, 'dialog-cancel');
    expect(repo.halalCerts, isEmpty);
    await tapKey(t, 'branch-halal-remove');
    await tapKey(t, 'dialog-confirm');
    expect(repo.halalCerts, [('b-1', null, '')]);
  });

  testWidgets('the owner can type coordinates instead of using the map', (
    t,
  ) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
    await openBranchEdit(t);
    await tapKey(t, 'branch-tab-find');

    final lat = find.byKey(const ValueKey('branch-lat'));
    final lng = find.byKey(const ValueKey('branch-lng'));
    await t.ensureVisible(lat);
    await t.enterText(lat, '2.991234');
    await t.ensureVisible(lng);
    await t.enterText(lng, '101.791234');
    final save = find.byKey(const ValueKey('branch-save'));
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();

    expect(repo.branchUpdates.single.lat, 2.991234);
    expect(repo.branchUpdates.single.lng, 101.791234);
  });

  testWidgets('a user pastes a Google Maps link and the pin is filled in', (
    t,
  ) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    await pump(t, const PlaceDetailPage(id: 'a'));
    await openBranchEdit(t, shared: false);

    final link = find.byKey(const ValueKey('branch-maps-link'));
    await t.ensureVisible(link);
    await t.enterText(link, 'https://maps.app.goo.gl/AbC123');
    await t.tap(find.text('Use link'));
    await t.pumpAndSettle();

    expect(repo.mapsLinks, ['https://maps.app.goo.gl/AbC123']);
    String field(String key) =>
        t.widget<TextField>(find.byKey(ValueKey(key))).controller!.text;
    expect(field('branch-lat'), '3.199464');
    expect(field('branch-lng'), '101.695650');
    final save = find.byKey(const ValueKey('branch-save'));
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();
    expect(repo.branchUpdates.single.lat, 3.199464);
    expect(repo.branchUpdates.single.scope, BranchEditScope.personal);
  });

  testWidgets('the owner sees every pin the draft found and can pick one', (
    t,
  ) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    repo.suggestion = const BranchSuggestion(
      draft: BranchDraft(lat: 3.2001, lng: 101.6901),
      sources: ['here'],
      aiUsed: false,
      changed: true,
      warnings: ['The pins found are up to 550 m apart'],
      candidates: [
        (
          source: 'here',
          lat: 3.2001,
          lng: 101.6901,
          address: null,
          fromDraftM: 0,
        ),
        (
          source: 'grab',
          lat: 3.205,
          lng: 101.69,
          address: null,
          fromDraftM: 545,
        ),
      ],
    );
    await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
    await openBranchEdit(t);
    await tapKey(t, 'branch-tab-find');
    final suggest = find.text('Suggest with AI');
    await t.ensureVisible(suggest);
    await t.tap(suggest);
    await t.pumpAndSettle();

    expect(find.text('Pins found'), findsOneWidget);
    expect(find.textContaining('545 m'), findsOneWidget);
    // The draft always says what JAKIM gave, here nothing (no answer).
    expect(
      find.text(
        'JAKIM did not answer. Try Check JAKIM in the Halal tab later.',
      ),
      findsOneWidget,
    );
    final use = find.descendant(
      of: find.byKey(const ValueKey('pin-grab')),
      matching: find.text('Use'),
    );
    await t.ensureVisible(use);
    await t.tap(use);
    await t.pumpAndSettle();
    expect(
      t
          .widget<TextField>(
            find.byKey(const ValueKey('branch-lat'), skipOffstage: false),
          )
          .controller!
          .text,
      '3.205000',
    );
  });

  testWidgets('the owner picks a map, searches it and uses a hit', (t) async {
    repo = FakePlaces()
      ..places = [place(id: 'a')]
      ..pinHits = const [
        (
          lat: 3.1591,
          lng: 101.7122,
          address: 'P&C Kitchen, Jalan Ampang, Kuala Lumpur',
          city: 'Kuala Lumpur',
          state: 'Wilayah Persekutuan Kuala Lumpur',
          source: 'grab',
          name: null,
        ),
        (
          lat: null,
          lng: null,
          address: 'D-7-G, Bangi Gateway',
          city: 'Bandar Baru Bangi',
          state: 'Selangor',
          source: 'jakim',
          name: 'FLOW SMOKE & BREW - BANGI GATEWAY',
        ),
      ];
    await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
    await openBranchEdit(t);
    await tapKey(t, 'branch-tab-find');
    Future<void> search(String source) async {
      await t.ensureVisible(find.byKey(ValueKey('pin-source-$source')));
      await tapKey(t, 'pin-source-$source');
      final go = find.byKey(const ValueKey('pin-search-go'));
      await t.ensureVisible(go);
      await t.tap(go);
      await t.pumpAndSettle();
    }

    // Picking a map asks nothing (HERE and GrabMaps are metered): it says what the map is, Search asks it.
    await t.ensureVisible(find.byKey(const ValueKey('pin-source-osm')));
    await tapKey(t, 'pin-source-osm');
    expect(find.textContaining('monthly quota'), findsNothing);
    await t.ensureVisible(find.byKey(const ValueKey('pin-source-here')));
    await tapKey(t, 'pin-source-here');
    expect(repo.pinSearches, isEmpty);
    expect(find.textContaining('monthly quota'), findsOneWidget);
    await search('osm');
    expect(repo.pinSearches.last.$2, 'osm');
    // Results show in the tab, each with Use and New branch.
    expect(find.text('2 results from OpenStreetMap'), findsOneWidget);
    // JAKIM: the halal-listed outlets, each named as JAKIM lists it.
    await search('jakim');
    expect(repo.pinSearches.last.$2, 'jakim');
    expect(find.text('FLOW SMOKE & BREW - BANGI GATEWAY'), findsOneWidget);
    expect(find.textContaining('No pin: pin it with'), findsOneWidget);
    await search('grab');
    expect(repo.pinSearches.last.$2, 'grab');
    // The first map's default words are not sent to the next: each map gets its own.
    expect(repo.pinSearches.last.$3, isNull);
    expect(spacing(t), greaterThanOrEqualTo(8));

    // Another outlet in the results: added as a new branch, the form untouched.
    final add = find.byKey(const ValueKey('pin-hit-add-0'));
    await t.ensureVisible(add);
    await t.tap(add);
    await t.pumpAndSettle();
    expect(repo.siblings, [
      ('b-1', 'P&C Kitchen, Jalan Ampang, Kuala Lumpur', 3.1591, null),
    ]);
    expect(
      find.text('Branch added. Edit its name on the map if needed.'),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('pin-hit-0')),
        matching: find.text('Added'),
      ),
      findsOneWidget,
    );

    final use = find.byKey(const ValueKey('pin-hit-use-0'));
    await t.ensureVisible(use);
    await t.tap(use);
    await t.pumpAndSettle();
    String field(String key) => t
        .widget<TextField>(
          find.descendant(
            of: find.byKey(ValueKey(key), skipOffstage: false),
            matching: find.byType(TextField, skipOffstage: false),
            matchRoot: true,
          ),
        )
        .controller!
        .text;
    expect(field('branch-lat'), '3.159100');
    expect(field('branch-address'), 'P&C Kitchen, Jalan Ampang, Kuala Lumpur');
    expect(field('branch-city'), 'Kuala Lumpur');
    expect(field('branch-state'), 'Wilayah Persekutuan Kuala Lumpur');
    expect(
      field('pin-search-query'),
      'Shop, Kuala Lumpur',
    ); // what was asked, to change and search again
    // Back on the Location tab, the pin says it is new.
    await tapKey(t, 'branch-tab-find');
    expect(find.text('New pin, not saved yet'), findsOneWidget);
  });

  testWidgets('a pinned place has a Map item that opens the map on its pin', (
    t,
  ) async {
    repo = FakePlaces()..places = [place(id: 'a', lat: 3.15)];
    await pump(t, const PlaceDetailPage(id: 'a'));
    await tapKey(t, 'more-menu');
    expect(find.text('Map'), findsOneWidget);
  });

  testWidgets(
    'a report can take the pin from a Google Maps link, sent with the link',
    (t) async {
      repo = FakePlaces()..places = [place(id: 'a')];
      await pump(t, const PlaceDetailPage(id: 'a'));
      await tapKey(t, 'more-menu');
      await t.tap(find.text('Report').last);
      await t.pumpAndSettle();
      final link = find.byKey(const ValueKey('report-maps-link'));
      await t.ensureVisible(link);
      await t.enterText(link, 'https://maps.app.goo.gl/AbC123');
      await t.tap(find.descendant(of: link, matching: find.text('Use link')));
      await t.pumpAndSettle();
      expect(find.text('3.199464, 101.695650'), findsOneWidget);
      final send = find.widgetWithText(FilledButton, 'Report');
      await t.ensureVisible(send);
      await t.tap(send);
      await t.pumpAndSettle();
      final r = repo.reports.single;
      expect(r.lat, closeTo(3.1994645, 1e-9));
      expect(r.lng, closeTo(101.6956504, 1e-9));
      expect(r.note, 'https://maps.app.goo.gl/AbC123');
    },
  );

  testWidgets('a user does not see the map search', (t) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    await pump(t, const PlaceDetailPage(id: 'a'));
    await openBranchEdit(t);
    expect(find.byKey(const ValueKey('pin-search-query')), findsNothing);
  });

  testWidgets('no one checks a restaurant\'s branches from the place page', (
    t,
  ) async {
    repo = FakePlaces()..places = [place(id: 'a')];
    await pump(t, const PlaceDetailPage(id: 'a'));
    await tapKey(t, 'more-menu');
    expect(find.text('Check branches'), findsNothing);
    await closeMenu(t);

    await pump(t, const PlaceDetailPage(id: 'a'), role: 'owner');
    await tapKey(t, 'more-menu');
    expect(find.text('Check branches'), findsNothing);
    await closeMenu(t);
    expect(repo.tidied, isEmpty);
  });

  testWidgets(
    'the book shows a post still being read, and one that could not be read',
    (t) async {
      repo = FakePlaces();
      shared = [
        const Share(
          id: 's1',
          status: 'processing',
          kind: 'unknown',
          platform: 'tiktok',
          attempts: 1,
        ),
        const Share(
          id: 's2',
          status: 'failed',
          kind: 'unknown',
          error: 'ai_failed',
        ),
      ];
      await pump(t, const PlacesListPage());
      await t.pump(const Duration(milliseconds: 400)); // the rows slide in
      expect(find.text('Reading your TikTok post…'), findsOneWidget);
      expect(find.text('Reading the caption and the page'), findsOneWidget);
      expect(
        find.text('Something went wrong while reading it. Try again.'),
        findsOneWidget,
      );
      // The server's code is for the owner only.
      expect(find.textContaining('ai_failed'), findsNothing);
      // Or the post as a screenshot instead.
      expect(
        find.byKey(const ValueKey('problem-screenshot-s2')),
        findsOneWidget,
      );
      shared = [];
    },
  );

  testWidgets('waiting for quota or a caption never shows a retry count', (
    t,
  ) async {
    repo = FakePlaces();
    shared = [
      const Share(
        id: 's',
        status: 'pending',
        kind: 'unknown',
        attempts: 2,
        error: 'quota',
      ),
      const Share(
        id: 'ig',
        status: 'pending',
        kind: 'unknown',
        attempts: 2,
        error: 'unreadable',
        url: 'https://instagram.com/p/abc/',
      ),
    ];
    await pump(t, const PlacesListPage());
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const ValueKey('reading-summary')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(
      find.text('Waiting for the caption from your phone'),
      findsOneWidget,
    );
    expect(
      find.text('Busy right now. We’ll retry automatically.'),
      findsOneWidget,
    );
    expect(find.textContaining('Trying again ('), findsNothing);
    shared = [];
  });

  testWidgets(
    'a post with no runs left offers no "Try again", only a screenshot',
    (t) async {
      repo = FakePlaces();
      shared = [
        const Share(
          id: 's1',
          status: 'failed',
          kind: 'unknown',
          error: 'ai_failed',
        ),
        const Share(
          id: 's2',
          status: 'failed',
          kind: 'unknown',
          error: 'ai_failed',
          canRetry: false,
        ),
      ];
      await pump(t, const PlacesListPage());
      await t.pump(const Duration(milliseconds: 400)); // the rows slide in
      expect(
        find.text('Something went wrong while reading it. Try again.'),
        findsOneWidget,
      );
      expect(
        find.text('We couldn’t read this share after several attempts.'),
        findsOneWidget,
      );
      final retry = find.ancestor(
        of: find.text('Try again'),
        matching: find.byWidgetPredicate((w) => w is TextButton),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('problem-s1')),
          matching: retry,
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('problem-s2')),
          matching: retry,
        ),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('problem-screenshot-s2')),
        findsOneWidget,
      );
      shared = [];
    },
  );

  testWidgets('two posts being read fold into one line; a tap shows each', (
    t,
  ) async {
    repo = FakePlaces();
    shared = [
      for (final id in ['s1', 's2'])
        Share(
          id: id,
          status: 'processing',
          kind: 'unknown',
          platform: 'tiktok',
          attempts: 1,
        ),
    ];
    await pump(t, const PlacesListPage());
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Reading 2 posts…'), findsOneWidget);
    expect(find.text('Reading your TikTok post…'), findsNothing);
    await t.tap(find.byKey(const ValueKey('reading-summary')));
    await t.pump(); // the rows start sliding in
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Reading your TikTok post…'), findsNWidgets(2));
    shared = [];
  });

  testWidgets(
    'Save note under the note is off until the note changes, then saves it',
    (t) async {
      repo = FakePlaces()..places = [place(id: 'a')];
      await pump(t, const PlaceDetailPage(id: 'a'));
      await tapKey(t, 'place-tab-note');
      final save = find.byKey(const ValueKey('note-save'));
      expect(t.widget<ButtonStyleButton>(save).enabled, isFalse);
      await t.enterText(find.byType(TextField), 'Order the ayam goreng');
      await t.pump();
      await t.ensureVisible(save);
      await t.pumpAndSettle();
      await t.tap(save);
      await t.pumpAndSettle();
      expect(repo.notes, {'a': 'Order the ayam goreng'});
    },
  );

  testWidgets('Saved keeps its places after a failed refresh, and says so', (
    t,
  ) async {
    repo = FakePlaces()..places = [place(id: 'a', name: 'Kedai A')];
    await pump(t, const PlacesListPage(savedOnly: true));
    final note = find.byKey(const ValueKey('saved-refresh-failed'));
    expect(note, findsNothing);
    repo.error = const ApiException('network');
    await places.load();
    await t.pumpAndSettle();
    expect(find.text('Kedai A'), findsOneWidget);
    expect(note, findsOneWidget);
    repo.error = null;
    await t.tap(note);
    await t.pumpAndSettle();
    expect(note, findsNothing);
  });

  testWidgets('words typed while a note saves are kept as unsaved', (t) async {
    final slow = _SlowNotes()..places = [place(id: 'a')];
    repo = slow;
    await pump(t, const PlaceDetailPage(id: 'a'));
    await tapKey(t, 'place-tab-note');
    final save = find.byKey(const ValueKey('note-save'));
    await t.enterText(find.byType(TextField), 'one');
    await t.pump();
    await t.ensureVisible(save);
    await t.pumpAndSettle();
    await t.tap(save);
    await t.pump();
    await t.enterText(find.byType(TextField), 'one two');
    slow.gate.complete();
    await t.pumpAndSettle();
    expect(slow.notes, {'a': 'one'});
    expect(t.widget<ButtonStyleButton>(save).enabled, isTrue);
    await t.ensureVisible(save);
    await t.pumpAndSettle();
    await t.tap(save);
    await t.pumpAndSettle();
    expect(slow.notes, {'a': 'one two'});
    expect(t.widget<ButtonStyleButton>(save).enabled, isFalse);
  });

  testWidgets(
    'typing a note with the keyboard open: the note shows above the keyboard',
    (t) async {
      t.view.physicalSize = const Size(1080, 1800); // a short phone
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      repo = FakePlaces()..places = [place(id: 'a')];
      await pump(t, const PlaceDetailPage(id: 'a'));
      await tapKey(t, 'place-tab-note');
      await t.showKeyboard(find.byType(TextField));
      t.view.viewInsets = const FakeViewPadding(
        bottom: 900,
      ); // 300 logical px of keyboard
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Sedap, datang lagi');
      await t.pumpAndSettle();
      final field = t.getRect(find.byType(TextField));
      expect(field.bottom, lessThanOrEqualTo(1800 / 3 - 300));
      expect(field.top, greaterThanOrEqualTo(0));
    },
  );
  group('who sees a save', () {
    Future<void> bigPage(WidgetTester t) async {
      await t.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => t.binding.setSurfaceSize(null));
    }

    // The choice's own segment (the header line may say the same word).
    Finder seg(String text) => find.descendant(
      of: find.byType(SegmentedButton<SaveVisibility>),
      matching: find.text(text),
    );

    Future<void> showChoice(WidgetTester t, String text) async {
      await tapKey(t, 'place-tab-note');
      final f = seg(text);
      await t.ensureVisible(f);
      await t.pumpAndSettle();
    }

    testWidgets('the header line shows the level; a tap opens the choice', (
      t,
    ) async {
      repo = FakePlaces()
        ..places = [place(id: 'a').copyWith(visibility: SaveVisibility.public)];
      await pump(t, const PlaceDetailPage(id: 'a'));
      expect(find.text('Everyone · Show my name'), findsOneWidget);
      await tapKey(t, 'place-visibility-line');
      expect(find.byType(SaveChoiceSheet), findsOneWidget);
      await t.tap(
        find.descendant(
          of: find.byType(SaveChoiceSheet),
          matching: find.text('Only me'),
        ),
      );
      await t.pumpAndSettle();
      expect(repo.visibilities, {'a': SaveVisibility.private});
      expect(find.text('Only me'), findsWidgets);
    });

    testWidgets('a failed change does not remember the switch', (t) async {
      await bigPage(t);
      repo = FakePlaces()
        ..places = [place(id: 'a').copyWith(visibility: SaveVisibility.public)];
      await pump(t, const PlaceDetailPage(id: 'a'));
      repo.error = Exception('no');
      await showChoice(t, 'Everyone');
      await t.tap(find.byType(Switch).last);
      await t.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text(
            AppLocalizations.of(t.element(find.byType(Scaffold).first))
                .errUnknown,
          ),
        ),
        findsOneWidget,
      );
      expect(
        (await SharedPreferences.getInstance()).getBool('save.anonymous'),
        isNull,
      );
    });

    testWidgets('picking Only me sends visibility private', (t) async {
      await bigPage(t);
      repo = FakePlaces()..places = [place(id: 'a')];
      await pump(t, const PlaceDetailPage(id: 'a'));
      await showChoice(t, 'Only me');
      await t.tap(seg('Only me'));
      await t.pumpAndSettle();
      expect(repo.visibilities, {'a': SaveVisibility.private});
      expect(repo.anonymousSent['a'], isNull); // only Everyone sends it
    });

    testWidgets('Family is disabled outside a family, with a hint', (t) async {
      await bigPage(t);
      repo = FakePlaces()..places = [place(id: 'a')];
      await pump(t, const PlaceDetailPage(id: 'a'));
      await showChoice(t, 'Family');
      await t.tap(seg('Family'));
      await t.pumpAndSettle();
      expect(repo.visibilities, isEmpty);
      expect(find.text('Join a family to share with it'), findsOneWidget);
    });

    testWidgets('Family is a choice inside a family', (t) async {
      await bigPage(t);
      repo = FakePlaces()
        ..places = [
          place(id: 'a').copyWith(visibility: SaveVisibility.private),
        ];
      final family = FamilyController(FakeFamily()..current = aFamily());
      await family.load();
      await pump(t, const PlaceDetailPage(id: 'a'), family: family);
      await t.pumpAndSettle();
      await showChoice(t, 'Family');
      await t.tap(seg('Family'));
      await t.pumpAndSettle();
      expect(repo.visibilities, {'a': SaveVisibility.family});
      expect(find.text('Join a family to share with it'), findsNothing);
    });

    testWidgets(
      'the anonymous switch is sent and remembered for the next save',
      (t) async {
        await bigPage(t);
        repo = FakePlaces()..places = [place(id: 'a')];
        await pump(t, const PlaceDetailPage(id: 'a'));
        await showChoice(t, 'Everyone');
        await t.tap(seg('Everyone'));
        await t.pumpAndSettle();
        await t.tap(find.byType(Switch).last);
        await t.pumpAndSettle();
        expect(repo.visibilities, {'a': SaveVisibility.public});
        expect(repo.anonymousSent['a'], isTrue);
        expect(
          (await SharedPreferences.getInstance()).getBool('save.anonymous'),
          isTrue,
        );
      },
    );

    Future<void> saveNearby(WidgetTester t) async {
      await t.tap(find.byKey(const ValueKey('nearby-card-b-9')));
      await t.pumpAndSettle();
      await t.tap(
        find
            .descendant(
              of: find.byType(NearbySheet),
              matching: find.byType(FilledButton),
            )
            .first,
      );
      await t.pumpAndSettle();
    }

    FakePlaces nearbyRepo() => FakePlaces()
      ..places = [place(id: 'a', name: 'Kedai Satu')]
      ..nearbyResults = [nearbyBranch(branchId: 'b-9', name: 'Warung Orang')];

    testWidgets('a new save sends visibility public by default', (t) async {
      repo = nearbyRepo();
      await pump(t, PlacesListPage(locate: () async => (lat: 3.1, lng: 101.7)));
      await t.pumpAndSettle();
      await saveNearby(t);
      expect(repo.saves, [('b-9', SaveVisibility.public, false)]);
    });

    testWidgets('a save sends the remembered anonymous switch', (t) async {
      SharedPreferences.setMockInitialValues({'save.anonymous': true});
      repo = nearbyRepo();
      await pump(t, PlacesListPage(locate: () async => (lat: 3.1, lng: 101.7)));
      await t.pumpAndSettle();
      await saveNearby(t);
      expect(repo.saves, [('b-9', SaveVisibility.public, true)]);
      expect(find.textContaining('masked name'), findsOneWidget);
    });

    testWidgets('the first save shows the note once, the second does not', (
      t,
    ) async {
      repo = nearbyRepo();
      await pump(t, PlacesListPage(locate: () async => (lat: 3.1, lng: 101.7)));
      await t.pumpAndSettle();
      await saveNearby(t);
      expect(
        find.text('Your name and note show on this place for everyone'),
        findsOneWidget,
      );
      expect(find.text('Change'), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getBool('save.firstNoteShown'),
        isTrue,
      );
      ScaffoldMessenger.of(t.element(find.byType(PlacesListPage)))
          .clearSnackBars();
      await t.pumpAndSettle();
      repo.nearbyResults = [
        nearbyBranch(branchId: 'b-9', name: 'Warung Orang'),
      ];
      await saveNearby(t);
      expect(repo.saves.length, 2);
      expect(
        find.text('Your name and note show on this place for everyone'),
        findsNothing,
      );
    });

    testWidgets('Change opens the choice for that save', (t) async {
      repo = nearbyRepo();
      repo.saveBranchResult = place(id: 'a', visibility: SaveVisibility.public);
      await pump(t, PlacesListPage(locate: () async => (lat: 3.1, lng: 101.7)));
      await t.pumpAndSettle();
      await saveNearby(t);
      await t.tap(find.text('Change'));
      await t.pumpAndSettle();
      await t.tap(seg('Only me'));
      await t.pumpAndSettle();
      expect(repo.visibilities, {'a': SaveVisibility.private});
    });

    testWidgets('a failed save shows no note and leaves the pref unset', (
      t,
    ) async {
      repo = nearbyRepo()..saveBranchError = Exception('no');
      await pump(t, PlacesListPage(locate: () async => (lat: 3.1, lng: 101.7)));
      await t.pumpAndSettle();
      await saveNearby(t);
      expect(find.text('Change'), findsNothing);
      expect(
        (await SharedPreferences.getInstance()).getBool('save.firstNoteShown'),
        isNull,
      );
    });
  });

  testWidgets(
    'a place opened while the list could not load: try again, not "gone"',
    (t) async {
      repo = FakePlaces()
        ..places = [place()]
        ..error = const ApiException(ApiException.network);
      await pump(t, const PlaceDetailPage(id: 'p-1'));
      final l = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l.placeGone), findsNothing);
      repo.error = null;
      await t.tap(find.text(l.tryAgain));
      await t.pumpAndSettle();
      expect(find.text(place().restaurant.name), findsWidgets);
    },
  );

  for (final role in ['user', 'owner']) {
    testWidgets(
      'a failed share shows its server code to the owner only: $role',
      (t) async {
        await pump(
          t,
          const Scaffold(
            body: ShareProblemRow(
              share: Share(
                id: 's1',
                status: 'failed',
                kind: 'unknown',
                error: 'ai_failed',
              ),
            ),
          ),
          role: role,
        );
        await t.pumpAndSettle();
        final l = lookupAppLocalizations(const Locale('en'));
        expect(find.text(l.shareWhyError), findsOneWidget);
        expect(
          find.text('ai_failed'),
          role == 'owner' ? findsOneWidget : findsNothing,
        );
      },
    );
  }
}

/// Taps the widget with [key] (a tab, the ⋮ menu) and waits for it to settle.
Future<void> tapKey(WidgetTester t, String key) async {
  await t.tap(find.byKey(ValueKey(key)));
  await t.pumpAndSettle();
}

/// Closes an open popup menu (a tap outside it).
Future<void> closeMenu(WidgetTester t) async {
  await t.tapAt(const Offset(1, 1));
  await t.pumpAndSettle();
}

/// The branch's edit page as the owner's place page opens it (the user pages have no owner tools):
/// the shared form, `BranchEditPage(canEditShared: true)`.
Future<void> openBranchEdit(WidgetTester t, {bool shared = true}) async {
  final places = Provider.of<PlacesController>(
    t.element(find.byType(Scaffold)),
    listen: false,
  );
  final place = places.places.first;
  final branch = place.branches.first;
  unawaited(
    Navigator.of(t.element(find.byType(Scaffold))).push(
      standardRoute(
        (_) => BranchEditPage(
          placeId: place.id,
          branch: branch,
          canEditShared: shared,
          onSuggest: shared ? () => places.suggestBranch(branch.id) : null,
          onSave: (edit, scope) => places.updateBranch(
            branch.id,
            label: edit.label,
            address: edit.address,
            city: edit.city,
            state: edit.state,
            lat: edit.lat,
            lng: edit.lng,
            scope: scope,
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

/// The place's edit page as Owner > Places opens it.
Future<void> openPlaceEdit(WidgetTester t) async {
  final places = Provider.of<PlacesController>(
    t.element(find.byType(Scaffold)),
    listen: false,
  );
  unawaited(
    PlaceEditPage.open(
      t.element(find.byType(Scaffold)),
      places.places.first.restaurant,
    ),
  );
  await t.pumpAndSettle();
}

class _BranchCoverHarness extends StatefulWidget {
  const _BranchCoverHarness({required this.photoPicker});

  final Future<String?> Function(BuildContext, ImageSource) photoPicker;

  @override
  State<_BranchCoverHarness> createState() => _BranchCoverHarnessState();
}

class _BranchCoverHarnessState extends State<_BranchCoverHarness> {
  String? _picked = 'https://example.test/ai-cover.jpg';

  @override
  // Scrolls like Edit branch's tab: a wide 16:9 photo is taller than a landscape screen.
  Widget build(BuildContext context) => Scaffold(
    body: SingleChildScrollView(
      child: BranchCoverField(
        branchId: 'b-1',
        picked: _picked,
        photoPicker: widget.photoPicker,
        onPhotoPicked: (url) => setState(() => _picked = url),
      ),
    ),
  );
}

class _SlowNotes extends FakePlaces {
  final gate = Completer<void>();

  @override
  Future<void> updateNote(String id, String? note) async {
    await gate.future;
    return super.updateNote(id, note);
  }
}
