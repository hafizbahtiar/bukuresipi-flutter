import 'package:bukuresipi_flutter/features/achievements/domain/achievement.dart';
import 'package:bukuresipi_flutter/features/achievements/presentation/widgets/achievement_badge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('every category has its own icon, every tier its own metal', () {
    expect({
      for (final c in AchievementCategory.values) badgeIcon(c),
    }, hasLength(AchievementCategory.values.length));
    expect({
      for (final t in AchievementTier.values) tierMetal(t).last,
    }, hasLength(AchievementTier.values.length));
  });

  testWidgets('a locked badge is the same shape and icon, grey', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Row(
          children: [
            AchievementBadge(
              category: AchievementCategory.cook,
              tier: AchievementTier.gold,
              label: 'Cook, gold',
            ),
            AchievementBadge(
              category: AchievementCategory.cook,
              tier: AchievementTier.gold,
              locked: true,
            ),
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel('Cook, gold'), findsOneWidget);
    final [earned, locked] = [
      for (final e
          in find
              .descendant(
                of: find.byType(AchievementBadge),
                matching: find.byType(CustomPaint),
              )
              .evaluate())
        (e.widget as CustomPaint).painter! as MedalPainter,
    ];
    expect(earned.fill, badgeColor(AchievementCategory.cook));
    expect(locked.icon, earned.icon);
    expect(locked.fill, isNot(earned.fill));
  });
}
