import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/app_theme_constant.dart';
import 'hero_motion.dart';

/// A page's photo as its top bar: full width at the top, about 4:3, zooming on overscroll and drifting slower than
/// the page (parallax) as it scrolls away, then a plain paper bar with [title]. Pinned: when [showBack] is true, the
/// back button stays in reach on a paper chip so it reads over any photo. The photo is wrapped in a [Hero] ([heroTag])
/// so a card's photo can fly into it; the flight shows the card's own picture (already decoded) both ways.
class CoverAppBar extends StatelessWidget {
  const CoverAppBar({
    super.key,
    required this.photo,
    required this.title,
    this.heroTag,
    this.actions = const [],
    this.height,
    this.showBack = true,
    this.fadeToBackground = false,
    this.overlay,
  });

  final Widget photo;
  final String title;
  final Object? heroTag;

  /// The bar's right side (e.g. a MoreMenu), each on the same paper chip as back.
  final List<Widget> actions;

  /// Whether to show the pinned back button. Root tabs use a cover without a back action.
  final bool showBack;

  /// Fade the photo into the page surface along its lower edge.
  final bool fadeToBackground;

  /// Drawn over the photo's bottom-left corner, inside the bar (a profile's avatar): with [fadeToBackground] and a
  /// [height] that leaves room below the photo, it reads as overlapping the photo's edge while every pixel of it
  /// still takes taps (a widget hanging below a sliver gets none there). Opt-in: null on every other page.
  final Widget? overlay;

  /// The open height; null = [heightFor] the screen (a photo). A placeholder with no photo is shorter.
  final double? height;

  /// The photo's height for a screen [width]: 4:3, at most 360 (a tablet keeps room for the recipe).
  static double heightFor(double width) => math.min(width * 3 / 4, 360);

  /// The path between a card's photo and this bar: give both Heroes this.
  static final flight = heroFlight();

  /// The card's photo's top corners (FeedCard clips the card at 11).
  static const _cardRadius = 11.0;

  /// The flight between a card and this bar: always the card's picture, so it never shows a blank while the bar's
  /// own copy decodes. Its top corners round off into the bar's square ones on the way (and back).
  static Widget cardShuttle(
    BuildContext flight,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext from,
    BuildContext to,
  ) {
    final card = direction == HeroFlightDirection.push ? from : to;
    // A card with its own way to fly (a list row's snapshot) uses it.
    if ((card.widget as Hero).flightShuttleBuilder case final own?
        when own != cardShuttle) {
      return own(flight, animation, direction, from, to);
    }
    final picture = (card.widget as Hero).child;
    final pace = heroPace(animation);
    return AnimatedBuilder(
      animation: pace,
      builder: (_, child) => ClipRRect(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(_cardRadius * (1 - pace.value)),
        ),
        child: child,
      ),
      child: picture,
    );
  }

  /// For a list row's photo (a small tilted, framed snapshot, decoded small): the flight shows the page's own photo
  /// (decoded at the screen's width before the push), so nothing stretched or tilted flies.
  static Widget pageShuttle(
    BuildContext _,
    Animation<double> _,
    HeroFlightDirection direction,
    BuildContext from,
    BuildContext to,
  ) => (((direction == HeroFlightDirection.push ? to : from).widget) as Hero)
      .child;

  @override
  Widget build(BuildContext context) {
    final nb = Notebook.of(context);
    final width = MediaQuery.sizeOf(context).width;
    return SliverAppBar(
      pinned: true,
      stretch: true,
      expandedHeight: height ?? heightFor(width),
      backgroundColor: nb.paper,
      surfaceTintColor: Colors.transparent,
      foregroundColor: nb.ink,
      automaticallyImplyLeading: false,
      leading: showBack ? const _Chip(child: BackButton()) : null,
      actions: [
        for (var i = 0; i < actions.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          _Chip(child: actions[i]),
        ],
        const SizedBox(width: 8),
      ],
      title: _CollapsedTitle(title),
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        stretchModes: const [StretchMode.zoomBackground],
        background: Stack(
          fit: StackFit.expand,
          children: [
            heroTag == null
                ? photo
                : Hero(
                    tag: heroTag!,
                    createRectTween: flight,
                    flightShuttleBuilder: cardShuttle,
                    child: photo,
                  ),
            // A soft shade at the top: the status bar's icons stay readable over a bright photo.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment(0, -0.4),
                  colors: [Color(0x55000000), Color(0x00000000)],
                ),
              ),
            ),
            if (fadeToBackground)
              // From the page's own colour at alpha 0 (Colors.transparent is black: it greys the middle into a
              // band), eased over several stops so no edge shows where the photo ends.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.45, 0.62, 0.76, 0.88, 1],
                    colors: [
                      for (final a in const [0.0, 0.2, 0.55, 0.88, 1.0])
                        nb.paper.withValues(alpha: a),
                    ],
                  ),
                ),
              ),
            if (overlay case final o?)
              Positioned(left: spaceM, bottom: 0, child: o),
          ],
        ),
      ),
    );
  }
}

/// A bar button on a round paper chip: readable over a photo and on the plain bar alike.
class _Chip extends StatelessWidget {
  const _Chip({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final nb = Notebook.of(context);
    return Center(
      child: SizedBox.square(
        dimension: kMinInteractiveDimension,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Material(
              color: nb.paper.withValues(alpha: 0.88),
              shape: const CircleBorder(),
              elevation: 1,
              shadowColor: nb.ink.withValues(alpha: 0.3),
              child: const SizedBox.square(dimension: 40),
            ),
            Positioned.fill(child: child),
          ],
        ),
      ),
    );
  }
}

/// The title appears only once the photo has scrolled away (it is already written under the photo).
class _CollapsedTitle extends StatelessWidget {
  const _CollapsedTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final s = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    // 1 = fully open, 0 = collapsed to the bar.
    final open = s == null || s.maxExtent == s.minExtent
        ? 0.0
        : ((s.currentExtent - s.minExtent) / (s.maxExtent - s.minExtent)).clamp(
            0.0,
            1.0,
          );
    return Opacity(
      opacity: (1 - open / 0.25).clamp(
        0.0,
        1.0,
      ), // fades in over the last quarter
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        // The app's page title: handwritten, as on every other page.
        style: Notebook.of(context).hand.copyWith(fontSize: 30, height: 1),
      ),
    );
  }
}
