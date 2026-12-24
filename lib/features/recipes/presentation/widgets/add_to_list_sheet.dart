import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme_constant.dart';
import '../../../../l10n/gen/app_localizations.dart';

/// What the add-to-list sheet settled: which list, and what to leave out.
typedef AddToListChoice = ({bool family, bool skipOptional, bool skipHave});

/// Every question about adding a recipe to the shopping list, on one floating sheet: which list (in a family), the
/// optional lines, what the kitchen list already has. Only the questions that apply are shown; Add returns them.
class AddToListSheet extends StatefulWidget {
  const AddToListSheet({
    super.key,
    required this.inFamily,
    required this.family,
    required this.optional,
    required this.have,
  });

  final bool inFamily;

  /// The list picked last time (or Mine).
  final bool family;

  /// How many optional lines the recipe has.
  final int optional;

  /// What the What can I cook? list holds.
  final List<String> have;

  @override
  State<AddToListSheet> createState() => _AddToListSheetState();
}

class _AddToListSheetState extends State<AddToListSheet> {
  late bool _family = widget.family;
  // The old pickers listed "only what's needed" and "leave out what I have" first: they stay the defaults.
  bool _addOptional = false;
  bool _skipHave = true;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(horizontal: spaceM),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: spaceM),
          child: Text(l.shoppingAddRecipe, style: theme.textTheme.titleMedium),
        ),
        if (widget.inFamily) ...[
          Text(l.shoppingWhichList, style: theme.textTheme.bodyMedium),
          const SizedBox(height: spaceS),
          SegmentedButton<bool>(
            key: const ValueKey('add-list'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, label: Text(l.shoppingMine)),
              ButtonSegment(value: true, label: Text(l.shoppingFamily)),
            ],
            selected: {_family},
            onSelectionChanged: (s) => setState(() => _family = s.first),
          ),
          const SizedBox(height: spaceS),
        ],
        if (widget.optional > 0)
          SwitchListTile(
            key: const ValueKey('add-optional'),
            contentPadding: EdgeInsets.zero,
            title: Text(l.shoppingOptionalAdd(widget.optional)),
            value: _addOptional,
            onChanged: (v) => setState(() => _addOptional = v),
          ),
        if (widget.have.isNotEmpty)
          SwitchListTile(
            key: const ValueKey('add-skip-have'),
            contentPadding: EdgeInsets.zero,
            title: Text(l.shoppingHaveLeave),
            subtitle: Text(widget.have.join(', '), maxLines: 2),
            value: _skipHave,
            onChanged: (v) => setState(() => _skipHave = v),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: spaceM),
          child: FilledButton.icon(
            key: const ValueKey('add-confirm'),
            icon: const Icon(Icons.add_shopping_cart),
            label: Text(l.shoppingAddConfirm),
            onPressed: () => Navigator.of(context).pop<AddToListChoice>((
              family: _family,
              skipOptional: !_addOptional,
              skipHave: _skipHave,
            )),
          ),
        ),
      ],
    );
  }
}
