import 'package:material_ui/material_ui.dart';

import 'notebook.dart';

/// A scrollable choice of content types, independent of any secondary filters.
class ContentTabs<T extends Enum> extends StatelessWidget {
  const ContentTabs({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
    required this.keyPrefix,
  });

  final List<(T, String)> items;
  final T selected;
  final ValueChanged<T> onChanged;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: NotebookSegmented<T>(
        minTarget: kMinInteractiveDimension,
        selected: selected,
        onChanged: onChanged,
        segments: [
          for (final (value, label) in items)
            NotebookSegment(
              value: value,
              label: label,
              key: ValueKey('$keyPrefix-${value.name}'),
            ),
        ],
      ),
    );
  }
}
