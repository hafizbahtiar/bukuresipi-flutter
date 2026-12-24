import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../../theme/app_theme_constant.dart';
import 'sheets.dart';

/// One item of a [MoreMenu]. No [onTap] = shown, but off. [danger] = red (remove, hide).
class MenuAction {
  const MenuAction({
    required this.icon,
    required this.label,
    this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool danger;
}

/// The app bar's ⋮ button: a page's actions in [showActionSheet], in the order given. Nothing to show = no button.
class MoreMenu extends StatelessWidget {
  const MoreMenu({super.key, required this.actions});

  final List<MenuAction> actions;

  @override
  Widget build(BuildContext context) => actions.isEmpty
      ? const SizedBox.shrink()
      : IconButton(
          key: const ValueKey('more-menu'),
          icon: const Icon(Icons.more_vert),
          tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
          onPressed: () => showActionSheet(context, actions: actions),
        );
}

/// [actions] as a bottom sheet, [title] on top: a tile's long-press menu and its ⋮ button. A danger action is
/// red and comes last, after a divider.
Future<void> showActionSheet(
  BuildContext context, {
  String? title,
  required List<MenuAction> actions,
}) {
  final nb = Notebook.of(context);
  return showBaseSheet<void>(
    context,
    builder: (sheet) => SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(spaceM, 0, spaceM, spaceS),
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(sheet).textTheme.titleMedium,
              ),
            ),
          for (final (i, a) in actions.indexed) ...[
            if (a.danger && i > 0 && !actions[i - 1].danger)
              const Divider(height: spaceS),
            ListTile(
              leading: Icon(a.icon, color: a.danger ? nb.margin : null),
              title: Text(
                a.label,
                style: a.danger ? TextStyle(color: nb.errorInk) : null,
              ),
              enabled: a.onTap != null,
              onTap: () {
                Navigator.pop(sheet);
                a.onTap?.call();
              },
            ),
          ],
        ],
      ),
    ),
  );
}
