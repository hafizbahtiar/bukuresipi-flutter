import 'dart:ui' show instantiateImageCodec;

import 'package:bukuresipi_flutter/features/achievements/data/achievements_api.dart';
import 'package:bukuresipi_flutter/features/achievements/domain/achievement.dart';
import 'package:bukuresipi_flutter/features/achievements/presentation/pages/badges_page.dart';
import 'package:bukuresipi_flutter/features/achievements/presentation/widgets/achievement_badge.dart';
import 'package:bukuresipi_flutter/features/achievements/presentation/widgets/share_badge.dart';
import 'package:bukuresipi_flutter/features/achievements/presentation/widgets/spinning_medal.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> badge(
  String category, {
  int count = 0,
  int tier = 0,
  int? next = 5,
  bool fresh = false,
}) => {
  'category': category,
  'count': count,
  'tier': tier,
  'next': next,
  'steps': [5, 25, 75, 150, 300],
  'earnedAt': tier > 0 ? '2026-11-09T10:00:00.000Z' : null,
  'fresh': fresh,
};

class _FakeApi extends AchievementsApi {
  _FakeApi(this.rows) : super(Dio());
  List<Map<String, dynamic>> rows;
  int calls = 0;
  @override
  Future<List<Achievement>> list() async {
    calls++;
    return [for (final r in rows) ?Achievement.fromJson(r)];
  }
}

void main() {
  test('parse: progress between steps; an unknown category is skipped', () {
    final a = Achievement.fromJson(
      badge('explorer', count: 15, tier: 1, next: 25),
    )!;
    expect(a.shown, AchievementTier.bronze);
    expect(a.progress, closeTo(0.5, 0.001)); // 5 -> 25, at 15
    final none = Achievement.fromJson(badge('cook', count: 2))!;
    expect(none.earned, isFalse);
    expect(none.progress, closeTo(0.4, 0.001));
    final top = Achievement.fromJson(
      badge('critic', count: 400, tier: 5, next: null),
    )!;
    expect(top.shown, AchievementTier.diamond);
    expect(top.progress, 1);
    expect(Achievement.fromJson(badge('astronaut')), isNull);
  });

  Future<_FakeApi> pump(WidgetTester t, List<Map<String, dynamic>> rows) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final api = _FakeApi(rows);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BadgesPage(api: api),
      ),
    );
    await t.pumpAndSettle();
    return api;
  }

  testWidgets(
    'the badge closest to its next tier leads; the rest are earned, then still to earn',
    (t) async {
      await pump(t, [
        badge('cook', count: 1),
        badge('regular', count: 6, tier: 1, next: 25),
        badge('explorer', count: 4),
        badge('streak', count: 80, tier: 3, next: 150),
      ]);
      expect(find.text('4 of 20 earned'), findsOneWidget);
      expect(find.text('Next up'), findsOneWidget);
      expect(find.text('1 more for Bronze'), findsOneWidget); // explorer, 4 / 5
      double y(String c) => t.getTopLeft(find.byKey(ValueKey('badge-$c'))).dy;
      expect(y('explorer'), lessThan(y('streak')));
      expect(y('streak'), y('regular')); // side by side, the higher tier first
      expect(
        t.getTopLeft(find.byKey(const ValueKey('badge-streak'))).dx,
        lessThan(t.getTopLeft(find.byKey(const ValueKey('badge-regular'))).dx),
      );
      expect(y('regular'), lessThan(y('cook')));
      t.view.physicalSize = const Size(640, 1600);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('every badge at the top: no Next up', (t) async {
    await pump(t, [badge('cook', count: 200, tier: 5, next: null)]);
    expect(find.text('Next up'), findsNothing);
    expect(find.text('Diamond'), findsOneWidget);
  });

  Finder greyed(String key) => find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byWidgetPredicate((w) => w is AchievementBadge && w.locked),
  );

  testWidgets('a tap opens the medal, its progress and five tiers', (t) async {
    await pump(t, [badge('explorer', count: 15, tier: 1, next: 25)]);
    await t.tap(find.byKey(const ValueKey('badge-explorer')));
    await t.pumpAndSettle();
    expect(find.text('Explorer · Bronze'), findsOneWidget);
    expect(find.text('Places saved in your book'), findsOneWidget);
    expect(find.text('You have 15'), findsOneWidget);
    expect(find.byKey(const ValueKey('badge-share')), findsOneWidget);
    // Earned tiers in colour, the rest greyed.
    expect(greyed('tier-bronze'), findsNothing);
    expect(greyed('tier-silver'), findsOneWidget);
    // A tier not earned yet: shown greyed, nothing to share.
    await t.tap(find.byKey(const ValueKey('tier-gold')));
    await t.pumpAndSettle();
    expect(find.text('Explorer · Gold'), findsOneWidget);
    expect(find.byType(SpinningMedal), findsNothing);
    expect(find.byKey(const ValueKey('badge-share')), findsNothing);
  });

  testWidgets('a tap turns the medal over, a swipe spins it and it settles', (
    t,
  ) async {
    await pump(t, [badge('explorer', count: 15, tier: 1, next: 25)]);
    await t.tap(find.byKey(const ValueKey('badge-explorer')));
    await t.pumpAndSettle();
    final medal = find.byType(SpinningMedal);
    final back = find.descendant(of: medal, matching: find.text('Bukuresipi'));
    expect(back, findsNothing);
    await t.tap(medal);
    await t.pumpAndSettle();
    expect(back, findsOneWidget);
    await t.tap(medal);
    await t.pumpAndSettle();
    expect(back, findsNothing);
    await t.fling(medal, const Offset(120, 0), 900);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'tiers reached on this read open "New badge", the highest first; pulling down reads again',
    (t) async {
      final api = await pump(t, [
        badge('critic', count: 1, tier: 1, next: 5, fresh: true),
        badge('loyal', count: 30, tier: 2, next: 75, fresh: true),
        badge('explorer'),
      ]);
      expect(find.byKey(const ValueKey('new-badges')), findsOneWidget);
      expect(find.text('Superfan · Silver'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('new-pick-critic')));
      await t.pumpAndSettle();
      expect(find.text('Critic · Bronze'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('new-badges-ok')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-badges')), findsNothing);
      api.rows = [
        badge('critic', count: 1, tier: 1, next: 5),
        badge('explorer'),
      ];
      await t.fling(find.text('Critic'), const Offset(0, 400), 1000);
      await t.pumpAndSettle();
      expect(api.calls, 2);
      expect(find.byKey(const ValueKey('new-badges')), findsNothing);
    },
  );

  testWidgets('"remove animations": the new badge is there at once, still', (
    t,
  ) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    t.view.physicalSize = const Size(800, 1600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BadgesPage(
          api: _FakeApi([badge('cook', count: 5, tier: 1, fresh: true)]),
        ),
      ),
    );
    await t.pump();
    await t.pump();
    await t.pump();
    expect(find.byKey(const ValueKey('new-badges')), findsOneWidget);
    expect(t.hasRunningAnimations, isFalse);
  });

  test('the shared picture is a 1080 x 1350 PNG', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final png = await badgePicture(
      AchievementCategory.streak,
      AchievementTier.gold,
      title: 'On a Roll',
      subtitle: 'Gold',
    );
    final image = (await (await instantiateImageCodec(
      png,
    )).getNextFrame()).image;
    expect((image.width, image.height), (1080, 1350));
  });
}
