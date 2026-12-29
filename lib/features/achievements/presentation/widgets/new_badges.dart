import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../domain/achievement.dart';
import 'achievement_badge.dart';
import 'badge_text.dart';
import 'share_badge.dart';
import 'spinning_medal.dart';

/// "New badge!": a full screen for every tier reached on this read, the highest first. The others wait in a row
/// under it; a tap brings one up.
Future<void> showNewBadges(BuildContext context, List<Achievement> fresh) {
  final still = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      transitionDuration: still
          ? Duration.zero
          : const Duration(milliseconds: 320),
      reverseTransitionDuration: still
          ? Duration.zero
          : const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => _NewBadgesPage(
        badges: [...fresh]..sort((a, b) => b.tier.compareTo(a.tier)),
      ),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

class _NewBadgesPage extends StatefulWidget {
  const _NewBadgesPage({required this.badges});

  final List<Achievement> badges;

  @override
  State<_NewBadgesPage> createState() => _NewBadgesPageState();
}

class _NewBadgesPageState extends State<_NewBadgesPage>
    with SingleTickerProviderStateMixin {
  late Achievement _shown = widget.badges.first;
  late final _party = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    HapticFeedback.heavyImpact();
    if (MediaQuery.disableAnimationsOf(context)) {
      _party.value = 1; // no confetti
    } else {
      _party.forward();
    }
  }

  @override
  void dispose() {
    _party.dispose();
    super.dispose();
  }

  void _show(Achievement a) {
    if (a == _shown) return;
    HapticFeedback.selectionClick();
    setState(() => _shown = a);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    final a = _shown;
    final name = categoryName(l, a.category);
    final tier = tierName(l, a.shown);

    final screen = MediaQuery.sizeOf(context);
    final size = math.min(screen.width * 0.52, screen.height * 0.3);
    return Scaffold(
      key: const ValueKey('new-badges'),
      backgroundColor: nb.paper,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: spaceL,
                    vertical: spaceM,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: math.max(0, box.maxHeight - spaceM * 2),
                      minWidth: double.infinity,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            l.badgeNew,
                            textAlign: TextAlign.center,
                            style: text.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: spaceL),
                        CustomPaint(
                          painter: _PartyPainter(_party),
                          child: SpinningMedal(
                            key: ValueKey('new-${a.category.name}'),
                            category: a.category,
                            tier: a.shown,
                            size: size,
                            label: '$name, $tier',
                            engraving: engravingOf(context, a),
                          ),
                        ),
                        const SizedBox(height: spaceL),
                        Text(
                          '$name · $tier',
                          textAlign: TextAlign.center,
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: spaceXs),
                        Text(
                          categoryHow(l, a.category),
                          textAlign: TextAlign.center,
                          style: text.bodyMedium?.copyWith(color: nb.inkSoft),
                        ),
                        if (widget.badges.length > 1) ...[
                          const SizedBox(height: spaceL),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: spaceS,
                            runSpacing: spaceS,
                            children: [
                              for (final b in widget.badges)
                                _Pick(
                                  badge: b,
                                  selected: b == a,
                                  onTap: () => _show(b),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                spaceL,
                spaceS,
                spaceL,
                spaceM,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Row(
                  children: [
                    Expanded(
                      child: Builder(
                        builder: (button) => OutlinedButton.icon(
                          key: const ValueKey('new-badges-share'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                          ),
                          onPressed: () =>
                              shareBadge(button, a.category, a.shown),
                          icon: const Icon(Icons.ios_share, size: 20),
                          label: Text(l.shareTitle),
                        ),
                      ),
                    ),
                    const SizedBox(width: spaceM),
                    Expanded(
                      child: FilledButton(
                        key: const ValueKey('new-badges-ok'),

                        onPressed: () => Navigator.pop(context),
                        child: Text(l.badgeNice),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pick extends StatelessWidget {
  const _Pick({
    required this.badge,
    required this.selected,
    required this.onTap,
  });

  final Achievement badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '${categoryName(l, badge.category)}, ${tierName(l, badge.shown)}',
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        key: ValueKey('new-pick-${badge.category.name}'),
        onTap: onTap,
        radius: 32,
        child: Container(
          padding: const EdgeInsets.all(spaceXs),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected
                  ? Notebook.of(context).pandan
                  : Colors.transparent,
              width: 2,
            ),
          ),
          child: AchievementBadge(
            category: badge.category,
            tier: badge.shown,
            size: 48,
          ),
        ),
      ),
    );
  }
}

/// One small burst of confetti from behind the medal, that falls away and ends.
class _PartyPainter extends CustomPainter {
  _PartyPainter(this.party) : super(repaint: party);

  final Animation<double> party;

  static const _colors = [
    Color(0xFFF6C945),
    Color(0xFF2F6B3B),
    Color(0xFFC2452F),
    Color(0xFF7FBF8A),
  ];

  /// Direction, speed, spin and size of each piece, the same every time.
  static final _pieces = () {
    final r = math.Random(7);
    return [
      for (var i = 0; i < 36; i++)
        (
          angle: r.nextDouble() * 2 * math.pi,
          speed: 0.5 + r.nextDouble() * 1.1,
          spin: (r.nextDouble() - 0.5) * 24,
          size: 5 + r.nextDouble() * 6,
          color: _colors[i % _colors.length],
        ),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final t = party.value;
    final center = size.center(Offset.zero);
    final r = size.width;
    canvas.save();
    canvas.translate(center.dx, center.dy);

    if (t < 1) {
      final out = 1 - math.pow(1 - t, 4).toDouble(); // fast out, then drifting
      final fade = ((1 - t) / 0.35).clamp(0.0, 1.0);
      for (final p in _pieces) {
        final d = r * p.speed * out;
        canvas.save();
        canvas.translate(
          math.cos(p.angle) * d,
          math.sin(p.angle) * d + r * 1.1 * t * t,
        );
        canvas.rotate(p.spin * t);
        canvas.drawRect(
          // Turning over as it falls: its height swells and thins.
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 0.7 * math.cos(p.spin * t * 1.7).abs() + 1,
          ),
          Paint()..color = p.color.withValues(alpha: fade),
        );
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PartyPainter old) => old.party != party;
}
