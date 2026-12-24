import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/base.dart';

import 'package:provider/provider.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme_constant.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/auth_text.dart';

/// One line of text in a form sheet; null = cancelled or left empty.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String message,
  String initial = '',
  String? hint,
  String? helper,
  String? confirmLabel,
  int maxLength = 40,
}) async {
  final entered = await showBaseTextInputSheet(
    context,
    title: title,
    message: message,
    initial: initial,
    confirmLabel: confirmLabel,
    maxLength: maxLength,
    textCapitalization: TextCapitalization.words,
    decoration: InputDecoration(
      hintText: hint,
      helperText: helper,
      helperMaxLines: 3,
    ),
  );
  final text = entered?.trim();
  return text == null || text.isEmpty ? null : text;
}

/// The profile name has a short, focused form, so it opens in a sheet instead of interrupting with a dialog.
class _AskNameSheet extends StatefulWidget {
  const _AskNameSheet({required this.initial});

  final String initial;

  @override
  State<_AskNameSheet> createState() => _AskNameSheetState();
}

class _AskNameSheetState extends State<_AskNameSheet> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    final value = _controller.text.trim();
    Navigator.pop(context, value.isEmpty ? null : value);
  }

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
          Text(l.nameTitle, style: text.titleLarge),
          const SizedBox(height: spaceXs),
          Text(l.nameAsk, style: text.bodyMedium),
          const SizedBox(height: spaceM),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: 40,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _finish(),
            decoration: InputDecoration(helperText: l.nameRule),
          ),
          const SizedBox(height: spaceM),
          // The theme's FilledButton is full width (minimumSize fromHeight): in a Row it must be Expanded, or its
          // width is infinite and layout throws. Cancel left, Save right.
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
                child: FilledButton(onPressed: _finish, child: Text(l.save)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The server's rule for a name others see: 1-40 characters with a letter.
bool validName(String name) =>
    name.isNotEmpty &&
    name.length <= 40 &&
    RegExp(r'\p{L}', unicode: true).hasMatch(name);

/// Asks for the display name and saves it; true = saved.
Future<bool> askName(BuildContext context) async {
  final l = AppLocalizations.of(context);
  final auth = context.read<AuthController>();
  final messenger = ScaffoldMessenger.of(context);
  final name = await showBaseSheet<String>(
    context,
    floating: false,
    builder: (_) => _AskNameSheet(initial: auth.user?.name ?? ''),
  );
  final value = name?.trim();
  if (value == null || value.isEmpty) return false;
  if (!validName(value)) {
    messenger.showSnackBar(SnackBar(content: Text(l.errName)));
    return false;
  }
  try {
    await auth.setName(value);
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
    return false;
  }
}

/// Runs [action]; when the server answers name_required (a family, a public recipe), asks for the name once and
/// runs it again. Other errors are thrown to the caller. false = the user did not give a name.
Future<bool> withName(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
    return true;
  } on ApiException catch (e) {
    if (e.code != 'name_required' || !context.mounted) rethrow;
    if (!await askName(context)) return false;
    await action();
    return true;
  }
}
