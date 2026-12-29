import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/achievement.dart';

/// A badge, drawn (no picture files): one hexagon for all, a colour for what kind of thing it rewards, one icon, and
/// a metal rim for the tier. [locked] = not earned yet: a flat grey shape.
class AchievementBadge extends StatelessWidget {
  const AchievementBadge({
    super.key,
    required this.category,
    required this.tier,
    this.locked = false,
    this.size = 72,
    this.label,
  });

  final AchievementCategory category;
  final AchievementTier tier;
  final bool locked;
  final double size;

  /// For screen readers, e.g. "Explorer, gold".
  final String? label;

  @override
  Widget build(BuildContext context) {
    final nb = Notebook.of(context);
    return Semantics(
      image: label != null,
      label: label,
      child: CustomPaint(
        size: Size.square(size),
        painter: locked
            ? MedalPainter(
                rim: [nb.line, nb.line],
                fill: Color.lerp(nb.paper, nb.line, 0.45)!,
                icon: badgeIcon(category),
                ink: nb.inkSoft.withValues(alpha: 0.45),
              )
            : MedalPainter.earned(category, tier),
      ),
    );
  }
}

/// Four colours, one per kind of badge: places, food, habits, community. None is near a tier's metal: the rim must show.
Color badgeColor(AchievementCategory c) => switch (c) {
  AchievementCategory.explorer ||
  AchievementCategory.traveller ||
  AchievementCategory.variety ||
  AchievementCategory.market => const Color(0xFF2F6B3B),
  AchievementCategory.cook ||
  AchievementCategory.sharer ||
  AchievementCategory.diary => const Color(0xFFC2452F),
  AchievementCategory.regular ||
  AchievementCategory.loyal ||
  AchievementCategory.streak => const Color(0xFF7A3F6B),
  AchievementCategory.critic ||
  AchievementCategory.helper => const Color(0xFF2F5D8C),
};

IconData badgeIcon(AchievementCategory c) => switch (c) {
  AchievementCategory.explorer => Icons.storefront_rounded,
  AchievementCategory.traveller => Icons.map_rounded,
  AchievementCategory.regular => Icons.receipt_long_rounded,
  AchievementCategory.cook => Icons.soup_kitchen_rounded,
  AchievementCategory.critic => Icons.reviews_rounded,
  AchievementCategory.helper => Icons.where_to_vote_rounded,
  AchievementCategory.streak => Icons.local_fire_department_rounded,
  AchievementCategory.variety => Icons.signpost_rounded,
  AchievementCategory.market => Icons.shopping_basket_rounded,
  AchievementCategory.diary => Icons.restaurant_rounded,
  AchievementCategory.sharer => Icons.menu_book_rounded,
  AchievementCategory.loyal => Icons.favorite_rounded,
};

/// Light and dark of each tier's metal.
List<Color> tierMetal(AchievementTier t) => switch (t) {
  AchievementTier.bronze => const [Color(0xFFDDA077), Color(0xFFA8653A)],
  AchievementTier.silver => const [Color(0xFFDDE2E8), Color(0xFF9AA4B0)],
  AchievementTier.gold => const [Color(0xFFFFDD75), Color(0xFFDDA21B)],
  AchievementTier.platinum => const [Color(0xFFD3EEEA), Color(0xFF7FB5AF)],
  AchievementTier.diamond => const [Color(0xFFCFE8FF), Color(0xFF6FA9E6)],
};

/// The hexagon: a [rim], the [fill] inside it and an [icon] in [ink]. No [icon] = the plain back or edge.
class MedalPainter extends CustomPainter {
  const MedalPainter({
    required this.rim,
    required this.fill,
    this.icon,
    this.ink = Colors.white,
  });

  MedalPainter.earned(AchievementCategory c, AchievementTier t)
    : this(rim: tierMetal(t), fill: badgeColor(c), icon: badgeIcon(c));

  final List<Color> rim;
  final Color fill;
  final IconData? icon;
  final Color ink;

  /// A hexagon standing on its point, [r] from the centre to a corner, its corners rounded.
  static Path _hexagon(Offset c, double r) {
    final corners = [
      for (var i = 0; i < 6; i++)
        c + Offset.fromDirection(-math.pi / 2 + i * math.pi / 3, r),
    ];
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final corner = corners[i];
      final from = Offset.lerp(corner, corners[(i + 5) % 6], 0.24)!;
      final to = Offset.lerp(corner, corners[(i + 1) % 6], 0.24)!;
      i == 0 ? path.moveTo(from.dx, from.dy) : path.lineTo(from.dx, from.dy);
      path.quadraticBezierTo(corner.dx, corner.dy, to.dx, to.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final c = box.center;
    final r = size.width / 2;
    canvas.drawPath(
      _hexagon(c, r),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: rim,
        ).createShader(box),
    );
    canvas.drawPath(_hexagon(c, r * 0.86), Paint()..color = fill);
    final glyph = icon;
    if (glyph == null) return;
    final painter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(glyph.codePoint),
        style: TextStyle(
          fontFamily: glyph.fontFamily,
          package: glyph.fontPackage,
          fontSize: size.width * 0.46,
          height: 1,
          color: ink,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, c - painter.size.center(Offset.zero));
    painter.dispose();
  }

  @override
  bool shouldRepaint(MedalPainter old) =>
      old.rim != rim || old.fill != fill || old.icon != icon || old.ink != ink;
}
