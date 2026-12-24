import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/gen/app_localizations.dart';

/// A consistent shortcut to the user's saved recipes and places.
class SavedButton extends StatelessWidget {
  const SavedButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: AppLocalizations.of(context).savedTitle,
    icon: const Icon(Icons.bookmark_outline),
    onPressed: () => context.push('/saved'),
  );
}
