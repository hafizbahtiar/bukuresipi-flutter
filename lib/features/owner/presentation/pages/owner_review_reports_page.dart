import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/load_view.dart';
import '../../../../core/widgets/notebook.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../auth/presentation/auth_text.dart';
import '../../../places/presentation/widgets/owner_panel.dart';
import '../../domain/owner.dart';
import '../../domain/owner_repository.dart';

/// Owner moderation queue: reviews reported by the community; hide the text or keep it.
class OwnerReviewReportsPage extends StatefulWidget {
  const OwnerReviewReportsPage({super.key});

  @override
  State<OwnerReviewReportsPage> createState() => _OwnerReviewReportsPageState();
}

class _OwnerReviewReportsPageState extends State<OwnerReviewReportsPage> {
  List<ReviewReportGroup>? _groups;
  List<NoteReport> _notes = const [];
  bool _notesFailed = false;
  bool _reviewsFailed = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading && _groups != null) return;
    setState(() => _loading = true);
    final repo = context.read<OwnerRepository>();
    final (groups, notes) = await (
      _read(repo.reviewReports),
      _read(repo.noteReports),
    ).wait;
    if (!mounted) return;
    setState(() {
      _groups = [...?(groups ?? _groups)];
      _notes = notes ?? _notes;
      _reviewsFailed = groups == null;
      _notesFailed = notes == null;
      _loading = false;
    });
  }

  Future<List<T>?> _read<T>(Future<List<T>> Function() fetch) async {
    try {
      return await fetch();
    } catch (_) {
      return null;
    }
  }

  Future<void> _resolve(ReviewReportGroup group, bool hide) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repo = context.read<OwnerRepository>();
    final ok = await showBaseDialog(
      context,
      title: group.author,
      message: hide ? l.ownerReviewHideConfirm : l.ownerReviewKeepConfirm,
      tone: hide ? DialogTone.danger : DialogTone.confirm,
      confirmLabel: hide ? l.ownerReviewHide : l.ownerReviewKeep,
    );
    if (!ok) return;
    try {
      await repo.resolveReviewReport(reviewId: group.reviewId, hide: hide);
      if (mounted) {
        setState(
          () => _groups?.removeWhere((g) => g.reviewId == group.reviewId),
        );
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
    }
  }

  Future<void> _resolveNote(NoteReport report, bool hide) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repo = context.read<OwnerRepository>();
    final ok = await showBaseDialog(
      context,
      title: '${report.author} · ${report.place}',
      message: hide ? l.ownerNoteHideConfirm : l.ownerNoteKeepConfirm,
      tone: hide ? DialogTone.danger : DialogTone.confirm,
      confirmLabel: hide ? l.ownerNoteHide : l.ownerNoteKeep,
    );
    if (!ok) return;
    try {
      await repo.resolveNoteReport(report.saveId, hide: hide);
      if (mounted) {
        setState(
          () => _notes = [..._notes.where((n) => n.saveId != report.saveId)],
        );
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final groups = _groups;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        title: NotebookTitle(l.ownerReviewReports),
      ),
      body: LoadView(
        loading: _loading,
        error: null,
        onReload: _load,
        child: groups == null
            ? null
            : NotebookPage(
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    if (_reviewsFailed || _notesFailed)
                      NotebookRow(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_reviewsFailed) Text(l.ownerReviewsFailed),
                            if (_notesFailed) Text(l.ownerNoteReportsFailed),
                            TextButton(
                              onPressed: _loading ? null : _load,
                              child: Text(l.tryAgain),
                            ),
                          ],
                        ),
                      ),
                    if (groups.isEmpty &&
                        _notes.isEmpty &&
                        !_notesFailed &&
                        !_reviewsFailed)
                      NotebookRow(
                        minHeight: 110,
                        mark: Icon(
                          Icons.check_circle_outline,
                          color: nb.pandan,
                        ),
                        child: Text(l.ownerReviewReportsEmpty),
                      )
                    else ...[
                      for (final group in groups)
                        _ReviewReportRow(
                          group: group,
                          fieldReasons: l.ownerReviewReportReasons(
                            group.reasons.join(', '),
                          ),
                          onHide: () => _resolve(group, true),
                          onKeep: () => _resolve(group, false),
                        ),
                      if (_notes.isNotEmpty)
                        NotebookHeading(l.ownerNoteReports),
                      for (final n in _notes)
                        _NoteReportRow(
                          report: n,
                          onHide: () => _resolveNote(n, true),
                          onKeep: () => _resolveNote(n, false),
                        ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}

class _ReviewReportRow extends StatelessWidget {
  const _ReviewReportRow({
    required this.group,
    required this.fieldReasons,
    required this.onHide,
    required this.onKeep,
  });

  final ReviewReportGroup group;
  final String fieldReasons;
  final VoidCallback onHide;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    final m = MaterialLocalizations.of(context);
    return NotebookRow(
      mark: Icon(Icons.flag_outlined, size: 18, color: nb.margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  group.author,
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                l.ownerReviewReportCount(group.count),
                style: text.bodySmall?.copyWith(color: nb.inkSoft),
              ),
            ],
          ),
          Row(
            children: [
              for (var n = 1; n <= 5; n++)
                Icon(
                  n <= group.stars
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  size: 16,
                  color: n <= group.stars ? nb.kunyitInk : nb.inkSoft,
                ),
              if (group.hidden)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    l.ownerReviewHidden,
                    style: text.bodySmall?.copyWith(color: nb.errorInk),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(group.text, style: text.bodyMedium),
          Text(
            '$fieldReasons · ${m.formatShortDate(group.createdAt.toLocal())}',
            style: text.bodySmall?.copyWith(color: nb.inkSoft),
          ),
          if (group.latestNote case final note? when note.isNotEmpty)
            Text(
              note,
              style: text.bodySmall?.copyWith(
                color: nb.inkSoft,
                fontStyle: FontStyle.italic,
              ),
            ),
          Wrap(
            spacing: 4,
            children: [
              TextButton(onPressed: onKeep, child: Text(l.ownerReviewKeep)),
              FilledButton(onPressed: onHide, child: Text(l.ownerReviewHide)),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoteReportRow extends StatelessWidget {
  const _NoteReportRow({
    required this.report,
    required this.onHide,
    required this.onKeep,
  });

  final NoteReport report;
  final VoidCallback onHide;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    return NotebookRow(
      mark: Icon(Icons.flag_outlined, size: 18, color: nb.margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  report.author,
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                l.ownerReviewReportCount(report.count),
                style: text.bodySmall?.copyWith(color: nb.inkSoft),
              ),
            ],
          ),
          Text(
            report.place,
            style: text.bodySmall?.copyWith(color: nb.inkSoft),
          ),
          const SizedBox(height: spaceXs),
          Text(report.note, style: text.bodyMedium),
          Text(
            l.ownerReviewReportReasons(report.reasons.join(', ')),
            style: text.bodySmall?.copyWith(color: nb.inkSoft),
          ),
          const SizedBox(height: spaceS),
          PanelActions(
            children: [
              TextButton(onPressed: onKeep, child: Text(l.ownerNoteKeep)),
              FilledButton(onPressed: onHide, child: Text(l.ownerNoteHide)),
            ],
          ),
        ],
      ),
    );
  }
}
