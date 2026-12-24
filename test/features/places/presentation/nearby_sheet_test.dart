import 'package:bukuresipi_flutter/core/widgets/base.dart';
import 'package:bukuresipi_flutter/features/auth/domain/user.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/places/domain/place.dart';
import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/features/places/domain/rating.dart';
import 'package:bukuresipi_flutter/features/places/domain/review.dart';
import 'package:bukuresipi_flutter/features/places/domain/saver.dart';
import 'package:bukuresipi_flutter/features/places/presentation/places_controller.dart';
import 'package:bukuresipi_flutter/features/places/presentation/widgets/map_sheet.dart';
import 'package:bukuresipi_flutter/features/places/presentation/widgets/nearby_sheet.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../../fakes.dart';
import '../places_fixtures.dart';

Widget app({
  required Widget home,
  required List<SingleChildWidget> providers,
}) => MultiProvider(
  providers: providers,
  child: MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en'), Locale('ms')],
    home: home,
  ),
);

/// The map's sheet with [child] in it; [pick] raises it to half, as a tapped pin does.
class _OnMap extends StatefulWidget {
  const _OnMap({required this.child});

  final Widget child;

  @override
  State<_OnMap> createState() => _OnMapState();
}

class _OnMapState extends State<_OnMap> {
  final controller = DraggableScrollableController();
  int shown = 0;

  void pick() => setState(() => shown++);

  @override
  Widget build(BuildContext context) => Scaffold(
    body: MapSheet(
      controller: controller,
      peek: 80,
      top: 60,
      shown: shown,
      showClose: shown > 0,
      onClose: (_) {},
      child: widget.child,
    ),
  );
}

void main() {
  testWidgets('edit from the nearby sheet is personal to this user', (t) async {
    final repo = FakePlaces()..places = [place(id: 'p')];
    final controller = PlacesController(repo);
    await controller.load();
    final auth = AuthController(FakeAuthRepository()..session = true);
    await auth.restore();
    var edited = false;

    await t.pumpWidget(
      app(
        providers: [
          ChangeNotifierProvider.value(value: controller),
          ChangeNotifierProvider.value(value: auth),
        ],
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showBaseSheet<void>(
                  context,
                  builder: (_) => NearbySheet(
                    place: nearbyBranch(),
                    onSave: () async {},
                    onEdited: () async => edited = true,
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Edit branch'));
    await t.pumpAndSettle();

    expect(find.text('Only you will see these changes.'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('branch-label')), 'My Branch');
    final save = find.byKey(const ValueKey('branch-save'));
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();

    expect(repo.branchUpdates.single.label, 'My Branch');
    expect(repo.branchUpdates.single.scope, BranchEditScope.personal);
    expect(edited, isTrue);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('the sheet shows a one-line rating summary, no star buttons', (
    t,
  ) async {
    final repo = FakePlaces()
      ..ratingResult = const RatingSummary(
        average: 4.3,
        count: 7,
        mine: 4,
        canRate: true,
      );
    final controller = PlacesController(repo);
    await controller.load();
    await t.pumpWidget(
      app(
        providers: [ChangeNotifierProvider.value(value: controller)],
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showBaseSheet<void>(
                  context,
                  builder: (_) => NearbySheet(
                    place: nearbyBranch(
                      saved: true,
                      rating: const RatingSummary(
                        average: 4.3,
                        count: 7,
                        canRate: true,
                      ),
                    ),
                    onSave: () async {},
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('rating-star-4')), findsNothing);
    expect(find.textContaining('4.3 · 7 ratings'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'the nearby sheet shows the branch, distance and halal, then saves',
    (t) async {
      final repo = FakePlaces()
        ..places = [place(id: 'p')]
        ..saveBranchResult = place(id: 'p');
      final controller = PlacesController(repo);
      await controller.load();

      await t.pumpWidget(
        app(
          providers: [ChangeNotifierProvider.value(value: controller)],
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showBaseSheet<void>(
                    context,
                    builder: (_) => NearbySheet(
                      place: nearbyBranch(),
                      onSave: () => controller.saveBranch('b-1'),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();

      expect(find.text('Kedai Sederhana'), findsOneWidget);
      expect(find.text('Kedai Sederhana Bangsar'), findsOneWidget);
      expect(find.text('Jalan Telawi'), findsOneWidget);
      expect(find.text('2.4 km'), findsOneWidget);
      expect(find.textContaining('Halal ya'), findsOneWidget);
      expect(find.textContaining('No ratings yet.'), findsOneWidget);

      await t.tap(find.text('Save'));
      await t.pumpAndSettle();

      expect(repo.savedBranches, ['b-1']);
      expect(find.text('Added to Saved.'), findsOneWidget);
      expect(find.text('Kedai Sederhana'), findsNothing);
    },
  );

  testWidgets(
    'the owner sees what any user sees: Save, Directions, Edit for themselves and Report',
    (t) async {
      final controller = PlacesController(FakePlaces());
      final auth = AuthController(
        FakeAuthRepository()
          ..session = true
          ..meResult = const User(
            id: 'u-1',
            email: 'o@example.com',
            name: null,
            role: 'owner',
            lang: 'en',
            emailVerified: true,
          ),
      );
      await auth.restore();
      await t.pumpWidget(
        app(
          providers: [
            ChangeNotifierProvider.value(value: controller),
            ChangeNotifierProvider.value(value: auth),
          ],
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showBaseSheet<void>(
                    context,
                    builder: (_) =>
                        NearbySheet(place: nearbyBranch(), onSave: () async {}),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('Report'), findsOneWidget);
      expect(find.byKey(const ValueKey('nearby-directions')), findsOneWidget);
      expect(find.text('Owner tools'), findsNothing);
      expect(find.byKey(const ValueKey('nearby-owner-edit')), findsNothing);
      await t.tap(find.text('Edit branch'));
      await t.pumpAndSettle();
      // The owner's pencil here is the personal edit too.
      expect(find.text('Only you will see these changes.'), findsOneWidget);
      expect(find.byKey(const ValueKey('owner-strip')), findsNothing);
    },
  );

  testWidgets(
    'on the map at half: Save and Directions stay in the shown part',
    (t) async {
      t.view.physicalSize = const Size(360, 560);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final controller = PlacesController(FakePlaces());
      await t.pumpWidget(
        app(
          providers: [ChangeNotifierProvider.value(value: controller)],
          home: _OnMap(
            child: NearbySheet(
              place: nearbyBranch(),
              onSave: () async {},
              onEdited: () async {},
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      t.state<_OnMapState>(find.byType(_OnMap)).pick();
      await t.pumpAndSettle();
      final sheet = t.getRect(find.byKey(const ValueKey('map-sheet')));
      final directions = t.getRect(
        find.byKey(const ValueKey('nearby-directions')),
      );
      expect(sheet.height, lessThan(300)); // half: the card is longer than this
      expect(directions.top, greaterThan(sheet.top));
      expect(directions.bottom, lessThanOrEqualTo(sheet.bottom));
      expect(t.takeException(), isNull);
    },
  );

  Saver saver(
    String id, {
    String? note,
    bool mine = false,
    bool anonymous = false,
  }) => Saver(
    saveId: id,
    name: 'Name $id',
    note: note,
    mine: mine,
    anonymous: anonymous,
  );

  Future<FakeAuthRepository> openSheet(
    WidgetTester t,
    FakePlaces repo, {
    double height = 3000,
  }) async {
    // Tall, so the whole list of the sheet is built.
    t.view.physicalSize = Size(800, height);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final controller = PlacesController(repo);
    final authRepo = FakeAuthRepository()..session = true;
    final auth = AuthController(authRepo);
    await auth.restore();
    await t.pumpWidget(
      app(
        providers: [
          ChangeNotifierProvider.value(value: controller),
          ChangeNotifierProvider.value(value: auth),
        ],
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showBaseSheet<void>(
                  context,
                  builder: (_) =>
                      NearbySheet(place: nearbyBranch(), onSave: () async {}),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    return authRepo;
  }

  group('Saved by', () {
    testWidgets('a named saver\'s avatar is asked for with the user id', (
      t,
    ) async {
      final repo = FakePlaces()
        ..saversPage = const SaversPage(
          count: 1,
          savers: [
            Saver(
              saveId: 's1',
              userId: 'u-7',
              avatar: 'av-1',
              name: 'Siti',
              anonymous: false,
              mine: false,
            ),
          ],
        );
      final auth = await openSheet(t, repo);
      expect(auth.avatarRequests, [('u-7', 'av-1')]);
    });

    testWidgets('a masked saver makes no avatar request', (t) async {
      final repo = FakePlaces()
        ..saversPage = const SaversPage(
          count: 2,
          savers: [
            Saver(
              saveId: 's1',
              avatar: 'av-1',
              name: 'sa***h',
              anonymous: true,
              mine: false,
            ),
            Saver(
              saveId: 's2',
              userId: 'u-8',
              avatar: 'av-2',
              name: 'Mine',
              anonymous: true,
              mine: true,
            ),
          ],
        );
      final auth = await openSheet(t, repo);
      expect(auth.avatarRequests, isEmpty);
    });

    testWidgets('the sheet shows 3 savers and the count', (t) async {
      final repo = FakePlaces()
        ..saversPage = SaversPage(
          count: 5,
          savers: [
            saver('s1', note: 'Sedap'),
            saver('s2', mine: true),
            saver('s3'),
            saver('s4'),
          ],
          next: 'c1',
        );
      await openSheet(t, repo);
      expect(repo.savedByCalls.single, ('r-1', null));
      expect(find.text('Saved by · 5'), findsOneWidget);
      expect(find.text('Name s1'), findsOneWidget);
      expect(find.text('Sedap'), findsOneWidget);
      expect(find.text('Name s3'), findsOneWidget);
      expect(find.text('Name s4'), findsNothing);
      expect(find.text('(you)'), findsOneWidget);
      expect(find.text('See all'), findsOneWidget);
    });

    testWidgets('see all pages on scroll (next cursor sent)', (t) async {
      final repo = FakePlaces()
        ..saversPage = SaversPage(
          count: 30,
          savers: [for (var i = 0; i < 20; i++) saver('a$i')],
          next: 'c1',
        )
        ..saversByCursor['c1'] = SaversPage(
          count: 30,
          savers: [for (var i = 0; i < 10; i++) saver('b$i')],
        );
      await openSheet(t, repo, height: 1000);
      await t.ensureVisible(find.text('See all'));
      await t.tap(find.text('See all'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('sheet-back')), findsOneWidget);
      expect(repo.savedByCalls, [('r-1', null)]);
      await t.drag(
        find.byKey(const ValueKey('saved-by-all')),
        const Offset(0, -3000),
      );
      await t.pumpAndSettle();
      expect(repo.savedByCalls.last, ('r-1', 'c1'));
      await t.drag(
        find.byKey(const ValueKey('saved-by-all')),
        const Offset(0, -3000),
      );
      await t.pumpAndSettle();
      expect(find.text('Name b9'), findsOneWidget);
      expect(repo.savedByCalls.length, 2);
      await t.tap(find.byKey(const ValueKey('sheet-back')));
      await t.pumpAndSettle();
      expect(find.text('Saved by · 30'), findsOneWidget);
    });

    testWidgets('report on another\'s note sends the reason', (t) async {
      final repo = FakePlaces()
        ..saversPage = SaversPage(
          count: 1,
          savers: [saver('s1', note: 'Sedap')],
        );
      await openSheet(t, repo);
      await t.ensureVisible(find.byIcon(Icons.more_vert));
      await t.tap(find.byIcon(Icons.more_vert));
      await t.pumpAndSettle();
      await t.tap(find.text('Report').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Offensive'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Report'));
      await t.pumpAndSettle();
      expect(repo.noteReports.single, ('s1', ReviewReason.offensive));
      expect(find.text('Report sent.'), findsOneWidget);
    });

    testWidgets('a 404 on report says the note is gone', (t) async {
      final repo = FakePlaces()
        ..saversPage = SaversPage(
          count: 1,
          savers: [saver('s1', note: 'Sedap')],
        )
        ..reportNoteError = const ApiException('not_found', status: 404);
      await openSheet(t, repo);
      await t.ensureVisible(find.byIcon(Icons.more_vert));
      await t.tap(find.byIcon(Icons.more_vert));
      await t.pumpAndSettle();
      await t.tap(find.text('Report').last);
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Report'));
      await t.pumpAndSettle();
      expect(find.text('This is no longer there.'), findsOneWidget);
    });

    testWidgets('no report on my own note', (t) async {
      final repo = FakePlaces()
        ..saversPage = SaversPage(
          count: 1,
          savers: [saver('s1', note: 'Sedap', mine: true)],
        );
      await openSheet(t, repo);
      expect(find.text('Sedap'), findsOneWidget);
      expect(find.byIcon(Icons.more_vert), findsNothing);
    });

    testWidgets('empty: no Saved by section when count is 0', (t) async {
      final repo = FakePlaces();
      await openSheet(t, repo);
      expect(repo.savedByCalls.length, 1);
      expect(find.textContaining('Saved by'), findsNothing);
    });

    testWidgets('error: a failed saved-by read leaves the sheet usable', (
      t,
    ) async {
      final repo = FakePlaces()..savedByError = const ApiException('network');
      await openSheet(t, repo);
      expect(find.textContaining('Saved by'), findsNothing);
      expect(find.text('Save'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });
}
