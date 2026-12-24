import 'package:bukuresipi_flutter/features/auth/domain/user.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/owner/domain/owner.dart';
import 'package:bukuresipi_flutter/features/owner/domain/owner_repository.dart';
import 'package:bukuresipi_flutter/features/owner/presentation/pages/owner_place_page.dart';
import 'package:bukuresipi_flutter/features/owner/presentation/pages/owner_place_photo_flight.dart';
import 'package:bukuresipi_flutter/features/places/presentation/widgets/cover_picker_sheet.dart'
    show BranchPhoto;
import 'package:bukuresipi_flutter/features/places/domain/market.dart';
import 'package:bukuresipi_flutter/features/places/domain/place.dart';
import 'package:bukuresipi_flutter/features/places/domain/rating.dart';
import 'package:bukuresipi_flutter/features/places/presentation/places_controller.dart';
import 'package:bukuresipi_flutter/features/shares/presentation/widgets/share_image.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../fakes.dart';
import '../../places/places_fixtures.dart';
import '../owner_fixtures.dart';

void main() {
  late FakeOwner owner;
  late FakePlaces places;
  late FakeAuthRepository authRepo;
  setUp(() {
    owner = FakeOwner();
    places = FakePlaces();
  });

  /// The page is pushed from a home screen, so "pops back" can be seen.
  Future<void> pump(WidgetTester t, {OwnerBranchPreview? preview}) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.6;
    addTearDown(t.view.reset);
    final controller = PlacesController(places);
    await controller.load();
    final auth = AuthController(
      (authRepo = FakeAuthRepository())
        ..session = true
        ..meResult = User(
          id: 'u-1',
          email: 'a@example.com',
          name: null,
          role: 'owner',
          lang: 'en',
          emailVerified: true,
        ),
    );
    await auth.restore();
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<OwnerRepository>.value(value: owner),
          ChangeNotifierProvider.value(value: controller),
          ChangeNotifierProvider.value(value: auth),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ms')],
          home: Builder(
            builder: (c) => Scaffold(
              body: TextButton(
                key: const ValueKey('home-open'),
                onPressed: () => Navigator.of(c).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        OwnerPlacePage(branchId: 'b-1', preview: preview),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.byKey(const ValueKey('home-open')));
    await t.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester t, String key) async {
    await t.tap(find.byKey(ValueKey(key)));
    await t.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester t, String text) async {
    await t.tap(find.text(text));
    await t.pumpAndSettle();
  }

  testWidgets(
    'tabs: Details, Reviews, Saved by (real names, levels), Reports',
    (t) async {
      owner.placeDetail = ownerPlaceDetail(
        rating: const RatingSummary(
          average: 4.3,
          count: 7,
          mine: 5,
          reviewCount: 2,
        ),
      );
      await pump(t);
      // The photo bar's title and the header's handwritten name; the branch has its own photo, not a ShareFill.
      expect(find.text('Nasi Kandar Pelita'), findsNWidgets(2));
      expect(find.byType(ShareFill), findsNothing);
      expect(find.text('Jalan Ampang 1'), findsOneWidget);
      expect(find.textContaining('3.157900, 101.711600'), findsOneWidget);

      await tapKey(t, 'owner-place-tab-reviews');
      expect(find.byKey(const ValueKey('owner-place-rating')), findsOneWidget);

      await tapKey(t, 'owner-place-tab-saved');
      expect(find.text('Aishah Rahman'), findsOneWidget); // real, not masked
      expect(find.text('Everyone'), findsOneWidget);
      expect(find.text('anonymous'), findsOneWidget);
      expect(find.text('Roti canai sedap'), findsOneWidget);
      expect(find.text('Lim Wei'), findsOneWidget);
      expect(find.text('Family'), findsOneWidget);

      await tapKey(t, 'owner-place-tab-reports');
      expect(find.text('Address'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Jalan Ampang 2'), findsOneWidget);
    },
  );

  testWidgets('only a shared cover has the parent photo Hero', (t) async {
    const preview = OwnerBranchPreview(
      branch: OwnerPlace(branchId: 'b-1', placeId: 'r-1', name: 'Pelita'),
      placeCover: 'photo',
    );
    owner.placeDetail = ownerPlaceDetail(
      parentCover: 'photo',
      branchCover: null,
    );
    await pump(t, preview: preview);
    expect(find.byType(ShareFill), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Hero && w.tag == ownerPlacePhotoTag('r-1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a branch cover takes precedence and has no shared Hero', (
    t,
  ) async {
    const preview = OwnerBranchPreview(
      branch: OwnerPlace(
        branchId: 'b-1',
        placeId: 'r-1',
        name: 'Pelita',
        cover: 'branch-c-1',
      ),
      placeCover: 'photo',
    );
    owner.placeDetail = ownerPlaceDetail(parentCover: 'photo');
    await pump(t, preview: preview);
    expect(t.widget<BranchPhoto>(find.byType(BranchPhoto)).cover, 'branch-c-1');
    expect(
      find.byWidgetPredicate(
        (w) => w is Hero && w.tag == ownerPlacePhotoTag('r-1'),
      ),
      findsNothing,
    );
  });

  testWidgets('a failed read shows the error, not an empty page', (t) async {
    owner.placeError = Exception('x');
    await pump(t);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('Edit saves with scope owner, then the page reads again', (
    t,
  ) async {
    await pump(t);
    expect(owner.placeReads, ['b-1']);
    await tapKey(t, 'owner-place-edit');
    expect(find.byKey(const ValueKey('owner-strip')), findsOneWidget);
    expect(find.byKey(const ValueKey('branch-existing-cover')), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('branch-label')), 'Kedai Baru');
    final save = find.byKey(const ValueKey('branch-save'));
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();
    expect(places.branchUpdates.single.id, 'b-1');
    expect(places.branchUpdates.single.label, 'Kedai Baru');
    expect(places.branchUpdates.single.scope, BranchEditScope.shared);
    expect(owner.placeReads, ['b-1', 'b-1']);
  });

  testWidgets('each owner action is reachable: Edit is the one main action', (
    t,
  ) async {
    await pump(t);
    expect(find.byKey(const ValueKey('owner-place-edit')), findsOneWidget);
    await tapKey(t, 'more-menu');
    for (final label in [
      'Edit place',
      'Check branches',
      'Change cover',
      'Merge with another place',
      'Delete branch',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    // The Edit button is not repeated inside the menu.
    expect(find.text('Edit branch'), findsNothing);
  });

  testWidgets('Check branches tidies the restaurant, then reads again', (
    t,
  ) async {
    await pump(t);
    await tapKey(t, 'more-menu');
    await tapText(t, 'Check branches');
    expect(places.tidied, ['r-1']);
    expect(owner.placeReads.length, 2);
  });

  testWidgets('schedule shares the Business tab and shows shop Hours', (
    t,
  ) async {
    await pump(t);
    await tapKey(t, 'owner-place-edit');
    await tapKey(t, 'branch-tab-company');
    expect(find.text('Opening hours'), findsOneWidget);
  });

  testWidgets('schedule shares the Business tab and shows market Days', (
    t,
  ) async {
    places.schedule = (
      market: true,
      days: const [MarketDay(day: 5, opens: '17:00', closes: '23:00')],
    );
    await pump(t);
    await tapKey(t, 'owner-place-edit');
    await tapKey(t, 'branch-tab-company');
    expect(find.text('Market days'), findsOneWidget);
  });

  testWidgets('Edit place opens for a place that is not in the book', (
    t,
  ) async {
    expect(places.places, isEmpty);
    await pump(t);
    await tapKey(t, 'more-menu');
    await tapText(t, 'Edit place');
    expect(find.byKey(const ValueKey('place-name')), findsOneWidget);
    expect(
      t
          .widget<TextField>(find.byKey(const ValueKey('place-cuisine')))
          .controller!
          .text,
      'Mamak',
    );
  });

  testWidgets('a saver\'s picture is asked for with the saver\'s user id', (
    t,
  ) async {
    await pump(t);
    await tapKey(t, 'owner-place-tab-saved');
    expect(authRepo.avatarRequests, [('u-aishah', 'av-1')]);
  });

  testWidgets('Merge: the pick shows city, the confirmation names both', (
    t,
  ) async {
    owner.placePages = {
      null: const OwnerPlacesPage(
        places: [
          OwnerPlace(
            branchId: 'b-1',
            placeId: 'r-1',
            name: 'Nasi Kandar Pelita',
            address: 'Jalan Ampang 1',
            city: 'Kuala Lumpur',
          ),
          OwnerPlace(
            branchId: 'b-9',
            placeId: 'r-9',
            name: 'Nasi Kandar Pelita',
            city: 'Bangi',
          ),
        ],
      ),
    };
    await pump(t);
    await tapKey(t, 'more-menu');
    await tapText(t, 'Merge with another place');
    // The search starts with the whole name; this restaurant itself is not offered.
    expect(owner.placeCalls.last.$1, 'Nasi Kandar Pelita');
    expect(find.textContaining('Bangi'), findsOneWidget);
    await t.tap(find.textContaining('Bangi'));
    await t.pumpAndSettle();
    await tapKey(t, 'merge-confirm');
    // Asked first, naming both with their cities.
    expect(places.merges, isEmpty);
    expect(find.textContaining('(Kuala Lumpur)'), findsOneWidget);
    expect(find.textContaining('(Bangi)'), findsOneWidget);
    await tapText(t, 'Merge');
    expect(places.merges.single.$1, ['r-9']);
    expect(places.merges.single.$2, 'r-1');
    expect(find.byType(OwnerPlacePage), findsNothing);
  });

  testWidgets('delete asks first, then deletes and pops', (t) async {
    await pump(t);
    await tapKey(t, 'more-menu');
    await tapText(t, 'Delete branch');
    expect(places.deletedBranches, isEmpty);
    expect(find.textContaining('This cannot be undone'), findsOneWidget);
    await tapText(t, 'Cancel');
    expect(places.deletedBranches, isEmpty);
    expect(find.byType(OwnerPlacePage), findsOneWidget);

    await tapKey(t, 'more-menu');
    await tapText(t, 'Delete branch');
    await t.tap(find.text('Delete').last);
    await t.pumpAndSettle();
    expect(places.deletedBranches, ['b-1']);
    expect(find.byType(OwnerPlacePage), findsNothing);
  });
}
