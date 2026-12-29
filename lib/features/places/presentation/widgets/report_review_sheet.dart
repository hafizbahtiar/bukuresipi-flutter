import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme_constant.dart';

import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/notebook.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../auth/presentation/auth_text.dart';
import '../../domain/review.dart';

/// Report a review (or, with [withNote] false, a saver's note) with a reason and an optional note.
class ReportReviewSheet extends StatefulWidget {
  const ReportReviewSheet({
    super.key,
    required this.onSubmit,
    this.title,
    this.submitLabel,
    this.withNote = true,
  });

  final Future<void> Function(ReviewReason reason, String? note) onSubmit;
  final String? title;
  final String? submitLabel;
  final bool withNote;

  @override
  State<ReportReviewSheet> createState() => _ReportReviewSheetState();
}

class _ReportReviewSheetState extends State<ReportReviewSheet> {
  ReviewReason _reason = ReviewReason.spam;
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _saving = true);
    try {
      await widget.onSubmit(
        _reason,
        _note.text.trim().isEmpty ? null : _note.text.trim(),
      );
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l.reviewReportSent)));
      if (mounted && isOnTop(context)) navigator.pop(true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _label(AppLocalizations l, ReviewReason reason) => switch (reason) {
    ReviewReason.spam => l.reviewReportSpam,
    ReviewReason.offensive => l.reviewReportOffensive,
    ReviewReason.wrongInfo => l.reviewReportWrong,
    ReviewReason.other => l.reviewReportOther,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    // The floating sheet keeps itself above the keyboard.
    return UnsavedGuard(
      dirty: () => !_saving && _note.text.trim().isNotEmpty,
      fields: [_note],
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
                    widget.title ?? l.reviewReportTitle,
                    style: text.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l.reviewReportReason,
                    style: text.labelLarge?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                  const SizedBox(height: 6),
                  NotebookSegmented<ReviewReason>(
                    selected: _reason,
                    onChanged: (reason) => setState(() => _reason = reason),
                    segments: [
                      for (final reason in ReviewReason.values)
                        NotebookSegment(
                          value: reason,
                          label: _label(l, reason),
                        ),
                    ],
                  ),
                  if (widget.withNote) ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: _note,
                      minLines: 2,
                      maxLines: 4,
                      maxLength: 500,
                      decoration: InputDecoration(
                        labelText: l.reviewReportNote,
                      ),
                    ),
                  ],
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
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: Text(l.cancel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _saving ? null : _submit,
                    child: _saving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator.adaptive(
                              strokeWidth: 2,
                            ),
                          )
                        : Text(widget.submitLabel ?? l.reviewReport),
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
