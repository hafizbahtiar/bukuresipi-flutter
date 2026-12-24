import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../auth/presentation/widgets/avatar.dart';
import '../../domain/saver.dart';
import '../places_controller.dart';
import 'report_review_sheet.dart';

/// Rows shown on the sheet itself; the rest is behind "See all".
const _preview = 3;

/// "Saved by · N" on a place's sheet: the first few Everyone savers and "See all". A failed read or no saves = nothing.
/// The sheet owns the read ([load]) so a scroll away and back, or Back from "See all", never asks again.
class SavedBy extends StatelessWidget {
  const SavedBy({super.key, required this.page, required this.onSeeAll});

  /// The first page; null = it failed.
  final Future<SaversPage?> page;

  /// Opens the paged list as the sheet's next step, starting from this first page.
  final void Function(SaversPage first) onSeeAll;

  /// Page 1 of [placeId]'s savers; a failed read is null (the section just stays away).
  static Future<SaversPage?> load(BuildContext context, String placeId) =>
      context
          .read<PlacesController>()
          .savedBy(placeId)
          .then<SaversPage?>((p) => p)
          .catchError((Object _) => null);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: page,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const SkeletonRows(rows: 1);
      }
      final first = snap.data;
      if (first == null || first.count == 0) return const SizedBox.shrink();
      final l = AppLocalizations.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(l.savedByTitle(first.count)),
          for (final s in first.savers.take(_preview)) SaverTile(s),
          if (first.next != null || first.savers.length > _preview)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: spaceS),
                child: TextButton(
                  onPressed: () => onSeeAll(first),
                  child: Text(l.savedBySeeAll),
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// The paged list, a step of the sheet ([SheetSwitcher]): loads the next page near the end.
class SavedByAll extends StatefulWidget {
  const SavedByAll({
    super.key,
    required this.placeId,
    required this.first,
    required this.onBack,
  });

  final String placeId;
  final SaversPage first;
  final VoidCallback onBack;

  @override
  State<SavedByAll> createState() => _SavedByAllState();
}

class _SavedByAllState extends State<SavedByAll> {
  late final _savers = [...widget.first.savers];
  late String? _next = widget.first.next;
  bool _loading = false;

  Future<void> _more() async {
    final cursor = _next;
    if (cursor == null || _loading) return;
    setState(() => _loading = true);
    try {
      final page = await context.read<PlacesController>().savedBy(
        widget.placeId,
        cursor: cursor,
      );
      if (!mounted) return;
      setState(() {
        _savers.addAll(page.savers);
        _next = page.next;
      });
    } catch (_) {
      // Stays on the cursor: the next scroll asks again.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetStepTitle(
          title: l.savedByTitle(widget.first.count),
          onBack: widget.onBack,
        ),
        Flexible(
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.extentAfter < 200) _more();
              return false;
            },
            child: ListView(
              key: const ValueKey('saved-by-all'),
              shrinkWrap: true,
              children: [
                for (final s in _savers) SaverTile(s),
                if (_loading) const SkeletonRows(rows: 1),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One saver: avatar (the default one when anonymous), name, the note under it; ⋮ Report on another's note.
class SaverTile extends StatelessWidget {
  const SaverTile(this.saver, {super.key});

  final Saver saver;

  Future<void> _report(BuildContext context) {
    final places = context.read<PlacesController>();
    final l = AppLocalizations.of(context);
    return showBaseSheet<void>(
      context,
      floating: false,
      builder: (_) => ReportReviewSheet(
        title: l.noteReportTitle,
        submitLabel: l.report,
        withNote: false,
        onSubmit: (reason, _) => places.reportNote(saver.saveId, reason),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final note = saver.note;
    return BaseTile(
      style: TileStyle.plain,
      dense: true,
      leading: Avatar(
        userId: saver.userId ?? '',
        // A masked row (no userId) or an anonymous one: the default avatar, no request.
        avatar: saver.userId == null || saver.anonymous ? null : saver.avatar,
        name: saver.name,
      ),
      title: saver.name,
      subtitle: note,
      tags: [
        if (saver.mine) TileTag(l.savedByMe),
        if (saver.mine && saver.anonymous) TileTag(l.savedByAnon),
      ],
      actions: [
        if (!saver.mine && note != null && note.isNotEmpty)
          MenuAction(
            icon: Icons.flag_outlined,
            label: l.report,
            onTap: () => _report(context),
          ),
      ],
    );
  }
}
