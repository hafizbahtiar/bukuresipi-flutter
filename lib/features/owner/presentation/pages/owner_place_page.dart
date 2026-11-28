import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/utils/open_link.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/load_view.dart';
import '../../../../core/widgets/notebook.dart' show NotebookTitle;
import '../../../../l10n/gen/app_localizations.dart';
import '../../../auth/presentation/auth_text.dart';
import '../../../auth/presentation/widgets/avatar.dart';
import '../../../places/domain/place.dart';
import '../../../places/domain/saver.dart';
import '../../../places/presentation/pages/branch_edit_page.dart';
import '../../../places/presentation/pages/branch_page.dart' show deleteBranch;
import '../../../places/presentation/pages/place_edit_page.dart';
import '../../../places/presentation/places_controller.dart';
import '../../../places/presentation/widgets/cover_picker_sheet.dart';
import '../../../places/presentation/widgets/halal_status.dart';
import '../../../places/presentation/widgets/market_days.dart';
import '../../../places/presentation/widgets/merge_sheet.dart';
import '../../domain/owner.dart';
import '../../domain/owner_repository.dart';
import 'owner_reports_page.dart' show reportFieldLabel;

/// Owner > Places > one branch: what the server holds (shared row, never a personal edit), who saved it by real name,
/// open reports. Every owner tool for a place is here: Edit (for everyone) is the one main action; the rest is behind ⋮.
/// A user's place pages show the owner exactly what any user sees.
class OwnerPlacePage extends StatefulWidget {
  const OwnerPlacePage({super.key, required this.branchId});

  final String branchId;

  @override
  State<OwnerPlacePage> createState() => _OwnerPlacePageState();
}

class _OwnerPlacePageState extends State<OwnerPlacePage> {
  OwnerPlaceDetail? _d;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final d = await context.read<OwnerRepository>().place(widget.branchId);
      if (mounted) {
        setState(() {
          _d = d;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// Runs an owner action; a failure is said, success is the caller's.
  Future<bool> _try(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } catch (e) {
      if (mounted) _snack(errorText(AppLocalizations.of(context), e));
      return false;
    }
  }

  /// The shared edit: always for everyone ([BranchEditScope.shared] is `scope: 'owner'` on the wire).
  Future<void> _edit(OwnerPlaceDetail d) async {
    final places = context.read<PlacesController>();
    await showBranchEdit(
      context,
      builder: (_) => BranchEditPage(
        placeId: d.placeId,
        branch: d.branch,
        canEditShared: true,
        onSuggest: () => places.suggestBranch(d.branchId),
        onSave: (edit, scope) => places.updateBranch(
          d.branchId,
          label: edit.label,
          address: edit.address,
          city: edit.city,
          state: edit.state,
          lat: edit.lat,
          lng: edit.lng,
          scope: scope,
        ),
      ),
    );
    if (mounted) await _load();
  }

  /// Edit place needs the restaurant's category and cuisine, which only the owner's book carries.
  Future<void> _editPlace(OwnerPlaceDetail d) async {
    final r = context
        .read<PlacesController>()
        .places
        .map((p) => p.restaurant)
        .where((r) => r.id == d.placeId)
        .firstOrNull;
    if (r == null) {
      _snack(AppLocalizations.of(context).ownerPlaceEditNeedsBook);
      return;
    }
    await PlaceEditPage.open(context, r);
    if (mounted) await _load();
  }

  Future<void> _tidy(OwnerPlaceDetail d) async {
    final l = AppLocalizations.of(context);
    final places = context.read<PlacesController>();
    ({int merged, int removed})? done;
    if (!await _try(() async => done = await places.tidyBranches(d.placeId))) {
      return;
    }
    if (!mounted) return;
    _snack(l.branchesChecked(done!.merged, done!.removed));
    await _load();
  }

  Future<void> _cover(OwnerPlaceDetail d) async {
    final l = AppLocalizations.of(context);
    final places = context.read<PlacesController>();
    final picked = await showBaseSheet<CoverChoice>(
      context,
      builder: (_) => CoverPickerSheet(placeId: d.placeId),
    );
    if (picked == null || !mounted) return;
    final ok = await _try(
      () => picked.path != null
          ? places.uploadRestaurantCover(d.placeId, picked.path!)
          : places.setRestaurantCover(d.placeId, picked.cover),
    );
    if (!ok || !mounted) return;
    _snack(l.coverSaved);
    await _load();
  }

  /// The other restaurant is found by the first word of this one's name (the owner's list, 50 a page).
  Future<void> _merge(OwnerPlaceDetail d) async {
    final l = AppLocalizations.of(context);
    final owner = context.read<OwnerRepository>();
    final places = context.read<PlacesController>();
    final nav = Navigator.of(context);
    OwnerPlacesPage? page;
    if (!await _try(
      () async => page = await owner.places(q: d.name.split(' ').first),
    )) {
      return;
    }
    final others = <String, OwnerPlace>{
      for (final p in page!.places)
        if (p.placeId != d.placeId) p.placeId: p,
    };
    if (!mounted) return;
    if (others.isEmpty) {
      _snack(l.ownerPlaceMergeNone);
      return;
    }
    final other = await showBasePicker<OwnerPlace>(
      context,
      title: l.ownerPlaceMerge,
      options: others.values.toList(),
      selected: null,
      label: (p) => p.name,
    );
    if (other == null || !mounted) return;
    Place of(String id, String name) => Place(
      id: id,
      note: null,
      createdAt: DateTime.now(),
      branchId: '',
      restaurant: PlaceRestaurant(id: id, name: name),
      branches: const [],
    );
    final r = await showBaseSheet<({String into, String? name})>(
      context,
      builder: (_) => MergeSheet(
        places: [of(d.placeId, d.name), of(other.placeId, other.name)],
      ),
    );
    if (r == null || !mounted) return;
    final ok = await _try(
      () => places.mergeRestaurants(
        [
          for (final id in [d.placeId, other.placeId])
            if (id != r.into) id,
        ],
        r.into,
        name: r.name,
      ),
    );
    if (!ok || !mounted) return;
    _snack(l.mergeDone);
    nav.pop();
  }

  Future<void> _delete(OwnerPlaceDetail d) async {
    final nav = Navigator.of(context);
    if (await deleteBranch(context, d.branch)) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final soft = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: nb.inkSoft);
    final d = _d;
    Widget note(String text) => Padding(
      padding: const EdgeInsets.all(spaceM),
      child: Text(text, style: soft),
    );
    Widget fact(IconData icon, String label, String value) => ListTile(
      dense: true,
      leading: Icon(icon, color: nb.inkSoft),
      title: Text(value),
      subtitle: Text(label),
    );
    String level(SaveVisibility v) => switch (v) {
      SaveVisibility.public => l.visibilityEveryone,
      SaveVisibility.family => l.visibilityFamily,
      SaveVisibility.private => l.visibilityOnlyMe,
    };
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        title: NotebookTitle(d?.name ?? ''),
        actions: [
          if (d != null) ...[
            IconButton(
              key: const ValueKey('owner-place-edit'),
              tooltip: l.editBranch,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _edit(d),
            ),
            MoreMenu(
              actions: [
                MenuAction(
                  icon: Icons.storefront_outlined,
                  label: l.placeEdit,
                  onTap: () => _editPlace(d),
                ),
                MenuAction(
                  icon: Icons.merge_type,
                  label: l.checkBranches,
                  onTap: () => _tidy(d),
                ),
                MenuAction(
                  icon: Icons.image_outlined,
                  label: l.coverChange,
                  onTap: () => _cover(d),
                ),
                MenuAction(
                  icon: Icons.call_merge,
                  label: l.ownerPlaceMerge,
                  onTap: () => _merge(d),
                ),
                MenuAction(
                  icon: Icons.delete_outline,
                  label: l.deleteBranch,
                  danger: true,
                  onTap: () => _delete(d),
                ),
              ],
            ),
          ],
        ],
      ),
      body: LoadView(
        loading: _loading && d == null,
        error: _error,
        onReload: _load,
        child: d == null
            ? null
            : DetailTabs(
                header: SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      spaceM,
                      0,
                      spaceM,
                      spaceS,
                    ),
                    child: Wrap(
                      spacing: spaceXs,
                      runSpacing: spaceXs,
                      children: [
                        TagChip(TileTag(l.ownerPlaceSavers(d.savers.length))),
                        if (d.closed)
                          TagChip(
                            TileTag(l.branchClosed, tone: TagTone.danger),
                          ),
                      ],
                    ),
                  ),
                ),
                sections: [
                  DetailSection(
                    id: 'owner-place-tab-details',
                    label: l.branchDetails,
                    rows: [
                      if (d.label != null)
                        fact(Icons.store_outlined, l.branchLabel, d.label!),
                      if (d.address != null)
                        fact(Icons.place_outlined, l.branchAddress, d.address!),
                      if (d.city != null)
                        fact(Icons.location_city, l.branchCity, d.city!),
                      if (d.state != null)
                        fact(Icons.map_outlined, l.branchState, d.state!),
                      if (d.branch.hasPin) ...[
                        fact(
                          Icons.my_location,
                          '${l.branchLatitude}, ${l.branchLongitude}'
                              '${d.pinSource == null ? '' : ' · ${l.ownerPlacePinSource(d.pinSource!)}'}',
                          '${d.lat!.toStringAsFixed(6)}, ${d.lng!.toStringAsFixed(6)}',
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: spaceM,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              key: const ValueKey('owner-place-maps'),
                              icon: const Icon(Icons.directions_outlined),
                              onPressed: () => openLink(
                                context,
                                d.branch.mapsUrl!,
                                failed: l.openFailed,
                              ),
                              label: Text(l.directions),
                            ),
                          ),
                        ),
                      ] else
                        fact(Icons.location_off_outlined, l.noPin, '-'),
                      if (d.halalCert case final cert?)
                        HalalCertRow(
                          title: d.label ?? cert.premise,
                          cert: cert,
                        ),
                      fact(
                        Icons.image_outlined,
                        l.coverTitle,
                        d.cover == null ? l.coverNone : l.ownerPlaceCoverSet,
                      ),
                      if (d.marketDays.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: spaceM,
                          ),
                          child: MarketDaysList(schedule: d.marketDays),
                        ),
                      if (d.closed) fact(Icons.block, l.branchClosed, '-'),
                    ],
                  ),
                  DetailSection(
                    id: 'owner-place-tab-saved',
                    label: l.ownerPlaceTabSaved,
                    rows: [
                      if (d.savers.isEmpty) note(l.ownerPlaceNoSavers),
                      for (final s in d.savers)
                        Padding(
                          padding: const EdgeInsets.only(bottom: spaceXs),
                          child: BaseTile(
                            title: s.name,
                            subtitle: s.note,
                            // The owner's DTO has no user id, so no picture can be asked for: the initial.
                            leading: Avatar(
                              userId: '',
                              avatar: null,
                              name: s.name,
                            ),
                            tags: [
                              TileTag(level(s.visibility)),
                              if (s.anonymous) TileTag(l.savedByAnon),
                            ],
                          ),
                        ),
                    ],
                  ),
                  DetailSection(
                    id: 'owner-place-tab-reports',
                    label: l.ownerReports,
                    rows: [
                      if (d.reports.isEmpty) note(l.ownerPlaceNoReports),
                      for (final r in d.reports)
                        Padding(
                          padding: const EdgeInsets.only(bottom: spaceXs),
                          child: BaseTile(
                            title: reportFieldLabel(l, r.field),
                            subtitle: r.summary,
                            trailing: Text('${r.count}'),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}
