import 'dart:async';

import 'package:bukuresipi_flutter/features/auth/domain/user.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/places/domain/rating.dart';
import 'package:bukuresipi_flutter/features/places/domain/review.dart';
import 'package:bukuresipi_flutter/features/places/presentation/pages/reviews_page.dart';
import 'package:bukuresipi_flutter/features/places/presentation/places_controller.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../fakes.dart';
import '../places_fixtures.dart';

void main() {
  late FakePlaces repo;
  late PlacesController controller;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = FakePlaces()
      ..reviewPage = ReviewPage(
        branchId: 'b-1',
        branchName: 'Kedai Sederhana',
        branchLabel: 'Kedai Sederhana Bangsar',
        rating: const RatingSummary(
          average: 4.3,
          count: 7,
          mine: 4,
          canRate: true,
          reviewCount: 1,
          myReview: false,
        ),
        reviews: [
          Review(
            id: 'r-1',
            stars: 4,
            text: 'Nasi lemak sedap.',
            author: 'Aina',
            mine: false,
            hidden: false,
            createdAt: DateTime.utc(2026, 11, 4),
            updatedAt: DateTime.utc(2026, 11, 4),
          ),
        ],
      );
    controller = PlacesController(repo);
  });

  Future<void> pump(WidgetTester t, {AuthController? auth}) async {
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: controller),
          if (auth != null) ChangeNotifierProvider.value(value: auth),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: [Locale('en'), Locale('ms')],
          home: ReviewsPage(branchId: 'b-1'),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('lists reviews and records a helpful vote', (t) async {
    repo.voteResult = const ReviewVotes(up: 1, mine: ReviewVote.up);
    await pump(t);

    expect(find.text('Kedai Sederhana Bangsar'), findsOneWidget);
    expect(find.text('Nasi lemak sedap.'), findsOneWidget);
    expect(find.text('Aina'), findsOneWidget);

    await t.tap(find.byIcon(Icons.thumb_up_outlined));
    await t.pumpAndSettle();
    expect(repo.reviewVotes, [('r-1', ReviewVote.up)]);
    expect(find.text('1'), findsWidgets);
  });

  testWidgets('writes a review from the page', (t) async {
    await pump(t);
    await t.tap(find.text('Write a review'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Sedap, datang lagi.');
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await t.pumpAndSettle();

    expect(repo.reviewSaves, [('b-1', 4, 'Sedap, datang lagi.', false)]);
  });

  testWidgets('a review saved after its page closed throws nothing', (t) async {
    final slow = _SlowReview()..reviewPage = repo.reviewPage;
    controller = PlacesController(slow);
    await pump(t);
    await t.tap(find.text('Write a review'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Sedap, datang lagi.');
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await t.pump();
    await t.pumpWidget(const SizedBox()); // signed out, or the page was left
    final saving = slow.saving!;
    slow.gate.complete();
    await saving;
    await t.pump();
    expect(t.takeException(), isNull);
  });

  group('anonymous review', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('the switch sends anonymous and is remembered', (t) async {
      await pump(t);
      await t.tap(find.text('Write a review'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Sedap.');
      await t.tap(find.byKey(const ValueKey('review-anonymous')));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Save'));
      await t.pumpAndSettle();

      expect(repo.reviewSaves, [('b-1', 4, 'Sedap.', true)]);
      expect(
        (await SharedPreferences.getInstance()).getBool('review.anonymous'),
        isTrue,
      );
    });

    testWidgets('the switch starts at the last choice', (t) async {
      SharedPreferences.setMockInitialValues({'review.anonymous': true});
      await pump(t);
      await t.tap(find.text('Write a review'));
      await t.pumpAndSettle();

      final toggle = t.widget<SwitchListTile>(
        find.byKey(const ValueKey('review-anonymous')),
      );
      expect(toggle.value, isTrue);
    });

    testWidgets('a failed save remembers nothing', (t) async {
      await pump(t);
      repo.reviewError = Exception('no');
      await t.tap(find.text('Write a review'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Sedap.');
      await t.tap(find.byKey(const ValueKey('review-anonymous')));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Save'));
      await t.pumpAndSettle();

      expect(
        (await SharedPreferences.getInstance()).getBool('review.anonymous'),
        isNull,
      );
    });
  });

  testWidgets('my anonymous review shows my name with a mark', (t) async {
    final page = repo.reviewPage!;
    repo.reviewPage = ReviewPage(
      branchId: page.branchId,
      branchName: page.branchName,
      branchLabel: page.branchLabel,
      rating: page.rating,
      reviews: [
        Review(
          id: 'r-2',
          stars: 5,
          text: 'Sedap.',
          author: 'Hafiz',
          mine: true,
          hidden: false,
          anonymous: true,
          createdAt: DateTime.utc(2026, 11, 28),
          updatedAt: DateTime.utc(2026, 11, 28),
        ),
      ],
    );
    await pump(t);

    expect(find.text('Hafiz'), findsOneWidget);
    expect(find.text('anonymous'), findsOneWidget);
  });

  testWidgets('another\'s anonymous review shows the masked name, no mark', (
    t,
  ) async {
    final page = repo.reviewPage!;
    repo.reviewPage = ReviewPage(
      branchId: page.branchId,
      branchName: page.branchName,
      branchLabel: page.branchLabel,
      rating: page.rating,
      reviews: [
        Review(
          id: 'r-3',
          stars: 4,
          text: 'Ok.',
          author: 'ha***z',
          mine: false,
          hidden: false,
          anonymous: true,
          createdAt: DateTime.utc(2026, 11, 28),
          updatedAt: DateTime.utc(2026, 11, 28),
        ),
      ],
    );
    await pump(t);

    expect(find.text('ha***z'), findsOneWidget);
    expect(find.text('anonymous'), findsNothing);
    expect(find.byType(Image), findsNothing); // the phone draws no picture
  });

  testWidgets('reports a review with a reason', (t) async {
    await pump(t);
    await t.tap(find.text('Report review'));
    await t.pumpAndSettle();
    expect(find.text('Why report this review?'), findsOneWidget);
    await t.tap(find.text('Offensive'));
    await t.tap(find.widgetWithText(FilledButton, 'Report review'));
    await t.pumpAndSettle();

    expect(repo.reviewReports.single.$1, 'r-1');
    expect(repo.reviewReports.single.$2, ReviewReason.offensive);
  });

  testWidgets(
    'a saver with an unconfirmed email is asked to confirm it, not to save',
    (t) async {
      final page = repo.reviewPage!;
      repo.reviewPage = ReviewPage(
        branchId: page.branchId,
        branchName: page.branchName,
        branchLabel: page.branchLabel,
        rating: const RatingSummary(
          average: 4.3,
          count: 7,
          mine: null,
          canRate: false,
          reviewCount: 1,
          myReview: false,
        ),
        reviews: page.reviews,
      );
      final auth = AuthController(
        FakeAuthRepository()
          ..session = true
          ..meResult = User(
            id: testUser.id,
            email: testUser.email,
            name: testUser.name,
            role: testUser.role,
            lang: testUser.lang,
            emailVerified: false,
          ),
      );
      await auth.restore();
      await pump(t, auth: auth);
      expect(find.text('Verify your email to review.'), findsOneWidget);
      expect(find.text('Save this place before reviewing it.'), findsNothing);
    },
  );
}

/// Its save answers only when [gate] opens.
class _SlowReview extends FakePlaces {
  final gate = Completer<void>();
  Future<void>? saving;

  @override
  Future<({RatingSummary rating, Review? review})> saveReview(
    String branchId,
    int stars,
    String text, {
    bool anonymous = false,
  }) {
    final done = gate.future.then(
      (_) => super.saveReview(branchId, stars, text, anonymous: anonymous),
    );
    saving = done;
    return done;
  }
}
