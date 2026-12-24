import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The frosted pill floating over the page's bottom edge: Home's tab bar and a detail page's action dock. A thin
/// tint over the blurred page, brighter at the top like light on a pane, a light rim instead of a drawn border.
class GlassBar extends StatelessWidget {
  const GlassBar({super.key, required this.child, this.vertical = false});

  final Widget child;

  /// Standing up (Home's rail on a wide screen): [height] is then its width.
  final bool vertical;

  static const height = 56.0;
  // The border adds one logical pixel to the padding.
  static const _padding = 2.0;
  static const inset = _padding + 1;
  static const _radius = BorderRadius.all(Radius.circular(28));

  @override
  Widget build(BuildContext context) {
    final nb = Notebook.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: _radius,
        boxShadow: [
          BoxShadow(
            color: nb.ink.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: _radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            height: vertical ? null : height,
            width: vertical ? height : null,
            padding: const EdgeInsets.all(_padding),
            decoration: BoxDecoration(
              borderRadius: _radius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  nb.paper.withValues(alpha: dark ? 0.62 : 0.58),
                  nb.paper.withValues(alpha: dark ? 0.46 : 0.38),
                ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: dark ? 0.10 : 0.65),
              ),
            ),
            child: Material(type: MaterialType.transparency, child: child),
          ),
        ),
      ),
    );
  }
}
