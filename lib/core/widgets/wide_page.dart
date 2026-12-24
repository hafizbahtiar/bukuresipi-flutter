import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/app_theme_constant.dart';

/// On a tablet, a desktop window or a phone on its side, a page of lists and forms stays a readable column (a
/// notebook page on the desk) instead of stretching edge to edge. Under [maxWidth] it is the page as is. Inside, the
/// page sees a [maxWidth]-wide screen (MediaQuery), so its own layout stays the phone's. Not for the map, the feed's
/// grid or photos: they use the whole screen.
class WidePage extends StatelessWidget {
  const WidePage({super.key, required this.child});

  static const maxWidth = readableWidth;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // Keep the same ancestors across a fold so the form retains its State.
    final wide = media.size.width > maxWidth;
    final nb = Notebook.of(context);
    return ColoredBox(
      color: wide ? nb.mist : Colors.transparent,
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: wide ? nb.paper : null,
            boxShadow: !wide
                ? null
                : [
                    BoxShadow(
                      color: nb.ink.withValues(alpha: 0.12),
                      blurRadius: 16,
                    ),
                  ],
          ),
          child: SizedBox(
            width: wide ? maxWidth : media.size.width,
            child: MediaQuery(
              // The side insets (a notch on its side) are outside the column now.
              data: !wide
                  ? media
                  : media
                        .removePadding(removeLeft: true, removeRight: true)
                        .copyWith(size: Size(maxWidth, media.size.height)),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
