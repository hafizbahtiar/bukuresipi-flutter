import 'package:material_ui/material_ui.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../domain/achievement.dart';

String categoryName(AppLocalizations l, AchievementCategory c) => switch (c) {
  AchievementCategory.explorer => l.badgeExplorer,
  AchievementCategory.traveller => l.badgeTraveller,
  AchievementCategory.regular => l.badgeRegular,
  AchievementCategory.cook => l.badgeCook,
  AchievementCategory.critic => l.badgeCritic,
  AchievementCategory.helper => l.badgeHelper,
  AchievementCategory.streak => l.badgeStreak,
  AchievementCategory.variety => l.badgeVariety,
  AchievementCategory.market => l.badgeMarket,
  AchievementCategory.diary => l.badgeDiary,
  AchievementCategory.sharer => l.badgeSharer,
  AchievementCategory.loyal => l.badgeLoyal,
};

/// What it counts.
String categoryHow(AppLocalizations l, AchievementCategory c) => switch (c) {
  AchievementCategory.explorer => l.badgeExplorerHow,
  AchievementCategory.traveller => l.badgeTravellerHow,
  AchievementCategory.regular => l.badgeRegularHow,
  AchievementCategory.cook => l.badgeCookHow,
  AchievementCategory.critic => l.badgeCriticHow,
  AchievementCategory.helper => l.badgeHelperHow,
  AchievementCategory.streak => l.badgeStreakHow,
  AchievementCategory.variety => l.badgeVarietyHow,
  AchievementCategory.market => l.badgeMarketHow,
  AchievementCategory.diary => l.badgeDiaryHow,
  AchievementCategory.sharer => l.badgeSharerHow,
  AchievementCategory.loyal => l.badgeLoyalHow,
};

String tierName(AppLocalizations l, AchievementTier t) => switch (t) {
  AchievementTier.bronze => l.tierBronze,
  AchievementTier.silver => l.tierSilver,
  AchievementTier.gold => l.tierGold,
  AchievementTier.platinum => l.tierPlatinum,
  AchievementTier.diamond => l.tierDiamond,
};

/// "3 more for Gold"; at the top, "Top tier reached".
String toGo(AppLocalizations l, Achievement a) => switch (a.next) {
  null => l.badgeTop,
  // At least 1: a count can sit past a step only until the server's next read.
  final next => l.badgeToGo(
    (next - a.count).clamp(1, next),
    tierName(l, AchievementTier.values[a.tier]),
  ),
};

/// Struck in the back of the medal: the day its tier was reached.
String engravingOf(BuildContext context, Achievement a) => switch (a.earnedAt) {
  null => '',
  final at => MaterialLocalizations.of(context).formatShortDate(at),
};
