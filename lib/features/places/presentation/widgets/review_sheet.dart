import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/base.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../auth/presentation/auth_text.dart';

/// Write or edit the optional text attached to the caller's rating.
class ReviewSheet extends StatefulWidget {
  const ReviewSheet({
    super.key,
    required this.initialStars,
    required this.initialText,
    required this.onSave,
    this.onRemove,
    this.initialAnonymous = false,
  });

  final int initialStars;
  final String? initialText;

  /// Gets the "Post anonymously" choice, starting at the user's last one.
  final Future<void> Function(int stars, String text, bool anonymous) onSave;
  final Future<void> Function()? onRemove;
  final bool initialAnonymous;

  @override
  State<ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<ReviewSheet> {
  late int _stars = widget.initialStars.clamp(1, 5);
  late final _text = TextEditingController(text: widget.initialText ?? '');
  late bool _anonymous = widget.initialAnonymous;
  bool _saving = false;
  bool _removing = false;

  bool _dirty() =>
      !_saving &&
      !_removing &&
      (_text.text.trim() != (widget.initialText ?? '').trim() ||
          _stars != widget.initialStars.clamp(1, 5) ||
          _anonymous != widget.initialAnonymous);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _saving = true);
    try {
      await widget.onSave(_stars, _text.text.trim(), _anonymous);
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l.reviewSaved)));
      if (mounted && isOnTop(context)) navigator.pop(true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _remove() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final ok = await showBaseDialog(
      context,
      message: l.reviewRemoveConfirm,
      tone: DialogTone.danger,
      confirmLabel: l.reviewRemove,
    );
    if (!ok || !mounted) return;
    setState(() => _removing = true);
    try {
      await widget.onRemove!();
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l.reviewRemoved)));
      if (mounted && isOnTop(context)) navigator.pop(true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
    } finally {
      if (mounted) setState(() => _removing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    final canSave = !_saving && !_removing && _text.text.trim().isNotEmpty;
    // The sheet keeps itself above the keyboard.
    return UnsavedGuard(
      dirty: _dirty,
      fields: [_text],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(spaceM, 0, spaceM, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.initialText == null ? l.reviewWrite : l.reviewEdit,
                    style: text.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      for (var n = 1; n <= 5; n++)
                        IconButton(
                          key: ValueKey('review-star-$n'),
                          tooltip: l.ratingStarLabel(n),
                          onPressed: _saving || _removing
                              ? null
                              : () => setState(() => _stars = n),
                          icon: Icon(
                            n <= _stars
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: n <= _stars ? nb.kunyitInk : nb.inkSoft,
                          ),
                        ),
                    ],
                  ),
                  TextField(
                    controller: _text,
                    minLines: 3,
                    maxLines: 6,
                    maxLength: 1000,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(hintText: l.reviewTextHint),
                  ),
                  SwitchListTile(
                    key: const ValueKey('review-anonymous'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.reviewAnonymous),
                    subtitle: Text(l.reviewAnonymousHint),
                    value: _anonymous,
                    onChanged: _saving || _removing
                        ? null
                        : (v) => setState(() => _anonymous = v),
                  ),
                  if (widget.onRemove != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _saving || _removing ? null : _remove,
                        child: Text(l.reviewRemove),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(spaceM, 8, spaceM, 16),
            child: Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _saving || _removing
                        ? null
                        : () => Navigator.pop(context, false),
                    child: Text(l.cancel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: canSave ? _save : null,
                    child: _saving || _removing
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator.adaptive(
                              strokeWidth: 2,
                            ),
                          )
                        : Text(l.save),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
