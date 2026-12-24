import 'package:material_ui/material_ui.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../theme/app_theme_constant.dart';
import 'sheets.dart';

/// A single-field form sheet with the same layout and keyboard handling as other full-width form sheets.
/// Returns the entered value, including an empty string, or null when cancelled.
Future<String?> showBaseTextInputSheet(
  BuildContext context, {
  required String title,
  required String message,
  required InputDecoration decoration,
  String initial = '',
  String? confirmLabel,
  int? maxLength,
  TextInputType? keyboardType,
  TextCapitalization textCapitalization = TextCapitalization.none,
  Key? fieldKey,
}) => showBaseSheet<String>(
  context,
  floating: false,
  builder: (_) => _TextInputSheet(
    title: title,
    message: message,
    decoration: decoration,
    initial: initial,
    confirmLabel: confirmLabel,
    maxLength: maxLength,
    keyboardType: keyboardType,
    textCapitalization: textCapitalization,
    fieldKey: fieldKey,
  ),
);

class _TextInputSheet extends StatefulWidget {
  const _TextInputSheet({
    required this.title,
    required this.message,
    required this.decoration,
    required this.initial,
    required this.confirmLabel,
    required this.maxLength,
    required this.keyboardType,
    required this.textCapitalization,
    required this.fieldKey,
  });

  final String title;
  final String message;
  final InputDecoration decoration;
  final String initial;
  final String? confirmLabel;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final Key? fieldKey;

  @override
  State<_TextInputSheet> createState() => _TextInputSheetState();
}

class _TextInputSheetState extends State<_TextInputSheet> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() => Navigator.pop(context, _controller.text);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(spaceM, 0, spaceM, spaceM),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: text.titleLarge),
          const SizedBox(height: spaceXs),
          Text(widget.message, style: text.bodyMedium),
          const SizedBox(height: spaceM),
          TextField(
            key: widget.fieldKey,
            controller: _controller,
            autofocus: true,
            maxLength: widget.maxLength,
            keyboardType: widget.keyboardType,
            textCapitalization: widget.textCapitalization,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _finish(),
            decoration: widget.decoration,
          ),
          const SizedBox(height: spaceM),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l.cancel),
                ),
              ),
              const SizedBox(width: spaceS),
              Expanded(
                child: FilledButton(
                  onPressed: _finish,
                  child: Text(widget.confirmLabel ?? l.save),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
