import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/load_view.dart';
import '../../../../core/widgets/notebook.dart' show NotebookTitle;
import '../../../../l10n/gen/app_localizations.dart';
import '../../data/achievements_api.dart';
import '../../domain/achievement.dart';
import '../widgets/achievement_badge.dart';
import '../widgets/badge_text.dart';
import '../widgets/new_badges.dart';
import '../widgets/share_badge.dart';
import '../widgets/spinning_medal.dart';

/// Account > Badges: the badge closest to its next tier on top (Next up), then the earned medals and those still to
/// earn (greyed). A tap opens the medal to spin, its five tiers and Share. A tier reached on this read opens the
/// "New badge" screen. Private: the caller's own.
class BadgesPage extends StatefulWidget {
  const BadgesPage({super.key, this.api});

  /// Tests pass a fake; the app builds one from the shared Dio.
  final AchievementsApi? api;

  @override
  State<BadgesPage> createState() => _BadgesPageState();
}

class _BadgesPageState extends State<BadgesPage> {
  late final AchievementsApi _api =
      widget.api ?? AchievementsApi(context.read<ApiClient>().dio);
  late Future<List<Achievement>> _badges = _load();

  Future<List<Achievement>> _load() async {
    final list = await apiCall(_api.list);
    final fresh = [
      for (final a in list)
        if (a.fresh) a,
    ];
    if (fresh.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showNewBadges(context, fresh);
      });
    }
    return list;
  }

  Future<void> _reload() async {
    final next = _load();
    setState(() {
      _badges = next;
    });
    // FutureBuilder owns the error state, including a failed pull to refresh.
    await next.then<void>((_) {}, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(toolbarHeight: 76, title: NotebookTitle(l.badgesTitle)),
      body: FutureBuilder(
        future: _badges,
        builder: (context, s) {
          if (s.hasError) {
            return LoadView(
              loading: false,
              error: s.error,
              onReload: _reload,
              child: null,
            );
          }
          final list = s.data;
          if (list == null) {
            return const Center(child: CircularProgressIndicator.adaptive());
          }
          final earned = list.fold(0, (n, a) => n + a.tier);
          final total = list.length * AchievementTier.values.length;
          final closest = list
              .where((a) => a.next != null)
              .fold<Achievement?>(
                null,
                (best, a) =>
                    best == null || a.progress > best.progress ? a : best,
              );
          final rest = list.where((a) => a != closest);
          final have = rest.where((a) => a.earned).toList()
            ..sort((a, b) => b.tier.compareTo(a.tier));
          final toEarn = rest.where((a) => !a.earned).toList()
            ..sort((a, b) => b.progress.compareTo(a.progress));
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              // The sides are each part's own: a SectionHeader brings its padding.
              padding: const EdgeInsets.only(top: spaceS, bottom: spaceL),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: spaceM),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l.badgesEarned(earned, total),
                        key: const ValueKey('badges-earned'),
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l.badgesHelp,
                        style: text.bodySmall?.copyWith(color: nb.inkSoft),
                      ),
                      if (closest != null) ...[
                        const SizedBox(height: spaceM),
                        _NextUp(
                          key: ValueKey('badge-${closest.category.name}'),
                          badge: closest,
                          onTap: () => _open(closest),
                        ),
                      ],
                    ],
                  ),
                ),
                if (have.isNotEmpty) ...[
                  SectionHeader(l.badgeEarnedSection),
                  _MedalGrid(badges: have, onTap: _open),
                ],
                if (toEarn.isNotEmpty) ...[
                  SectionHeader(l.badgeToEarnSection),
                  _MedalGrid(badges: toEarn, onTap: _open),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  void _open(Achievement a) =>
      showBaseSheet<void>(context, builder: (_) => _MedalSheet(badge: a));
}

/// The badge closest to its next tier, on a tinted card.
class _NextUp extends StatelessWidget {
  const _NextUp({super.key, required this.badge, required this.onTap});

  final Achievement badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    final a = badge;
    // The medal to win, not the one already held.
    final goal = AchievementTier.values[a.tier];
    return Material(
      color: nb.mist,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(spaceM),
          child: MergeSemantics(
            child: Row(
              children: [
                AchievementBadge(category: a.category, tier: goal, size: 88),
                const SizedBox(width: spaceM),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.badgeNextUp,
                        style: text.labelLarge?.copyWith(color: nb.pandan),
                      ),
                      Text(
                        categoryName(l, a.category),
                        style: text.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(toGo(l, a), style: text.bodyMedium),
                      const SizedBox(height: spaceS),
                      _Progress(
                        value: a.progress,
                        color: nb.pandan,
                        track: nb.line,
                      ),
                      const SizedBox(height: spaceXs),
                      Text(
                        l.badgeProgress(a.count, a.next!),
                        style: text.labelMedium?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({
    required this.value,
    required this.color,
    required this.track,
  });

  final double value;
  final Color color, track;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(99),
    child: LinearProgressIndicator(
      value: value,
      minHeight: 6,
      backgroundColor: track,
      color: color,
    ),
  );
}

/// Medals side by side, as many as fit: three on a phone, fewer with big text.
class _MedalGrid extends StatelessWidget {
  const _MedalGrid({required this.badges, required this.onTap});

  final List<Achievement> badges;
  final ValueChanged<Achievement> onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: spaceM),
    child: LayoutBuilder(
      builder: (context, box) {
        const gap = spaceS;
        final minWidth = MediaQuery.textScalerOf(context).scale(96);
        final count = ((box.maxWidth + gap) / (minWidth + gap)).floor().clamp(
          1,
          5,
        );
        // Floored: a rounding error must not push the last one to the next row.
        final width = ((box.maxWidth - gap * (count - 1)) / count)
            .floorToDouble();
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final a in badges)
              SizedBox(
                width: width,
                child: _MedalTile(
                  key: ValueKey('badge-${a.category.name}'),
                  badge: a,
                  onTap: () => onTap(a),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _MedalTile extends StatelessWidget {
  const _MedalTile({super.key, required this.badge, required this.onTap});

  final Achievement badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    final a = badge;
    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: spaceXs,
            vertical: spaceS,
          ),
          child: Column(
            children: [
              AchievementBadge(
                category: a.category,
                tier: a.shown,
                locked: !a.earned,
                size: 72,
              ),
              const SizedBox(height: spaceS),
              Text(
                categoryName(l, a.category),
                textAlign: TextAlign.center,
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                a.earned
                    ? tierName(l, a.shown)
                    : l.badgeProgress(a.count, a.next!),
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(
                  color: nb.inkSoft,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One badge: its medal to spin, what it counts, the way to the next tier and all five tiers (a tap shows that one).
class _MedalSheet extends StatefulWidget {
  const _MedalSheet({required this.badge});

  final Achievement badge;

  @override
  State<_MedalSheet> createState() => _MedalSheetState();
}

class _MedalSheetState extends State<_MedalSheet> {
  late AchievementTier _tier = widget.badge.shown;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    final a = widget.badge;
    final name = categoryName(l, a.category);
    final earned = _tier.index < a.tier;
    // The server keeps the day of the highest tier only.
    final date = _tier == a.shown ? engravingOf(context, a) : '';
    final size = (MediaQuery.sizeOf(context).height * 0.22).clamp(104.0, 168.0);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(spaceM, 0, spaceM, spaceS),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: earned
                ? SpinningMedal(
                    key: ValueKey('medal-${_tier.name}'),
                    category: a.category,
                    tier: _tier,
                    size: size,
                    label: '$name, ${tierName(l, _tier)}',
                    engraving: date.isEmpty ? tierName(l, _tier) : date,
                  )
                : AchievementBadge(
                    category: a.category,
                    tier: _tier,
                    locked: true,
                    size: size,
                    label: '$name, ${tierName(l, _tier)}, ${l.badgeNone}',
                  ),
          ),
          const SizedBox(height: spaceM),
          Text(
            '$name · ${tierName(l, _tier)}',
            textAlign: TextAlign.center,
            style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          Text(
            !earned
                ? l.badgeNone
                : date.isEmpty
                ? l.badgeEarnedSection
                : l.badgeEarnedOn(date),
            textAlign: TextAlign.center,
            style: text.labelLarge?.copyWith(
              color: earned ? nb.pandan : nb.inkSoft,
            ),
          ),
          const SizedBox(height: spaceXs),
          Text(
            categoryHow(l, a.category),
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: nb.inkSoft),
          ),
          const SizedBox(height: spaceM),
          _Progress(value: a.progress, color: nb.pandan, track: nb.line),
          const SizedBox(height: spaceXs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  l.badgeYourCount(a.count),
                  style: text.labelLarge?.copyWith(color: nb.pandan),
                ),
              ),
              const SizedBox(width: spaceS),
              Flexible(
                child: Text(
                  toGo(l, a),
                  textAlign: TextAlign.end,
                  style: text.labelLarge?.copyWith(color: nb.inkSoft),
                ),
              ),
            ],
          ),
          const SizedBox(height: spaceM),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final t in AchievementTier.values)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: t == _tier,
                    child: InkWell(
                      key: ValueKey('tier-${t.name}'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _tier = t),
                      child: Ink(
                        decoration: BoxDecoration(
                          color: t == _tier ? nb.mist : null,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: spaceXs),
                        child: Column(
                          children: [
                            AchievementBadge(
                              category: a.category,
                              tier: t,
                              locked: t.index >= a.tier,
                              size: 44,
                            ),
                            const SizedBox(height: spaceXs),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                tierName(l, t),
                                style: text.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (t.index < a.steps.length)
                              Text(
                                '${a.steps[t.index]}',
                                style: text.labelSmall?.copyWith(
                                  color: nb.inkSoft,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (earned) ...[
            const SizedBox(height: spaceM),
            Builder(
              builder: (button) => FilledButton.icon(
                key: const ValueKey('badge-share'),
                onPressed: () => shareBadge(button, a.category, _tier),
                icon: const Icon(Icons.ios_share, size: 20),
                label: Text(l.shareTitle),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
