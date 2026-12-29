import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/utils/open_link.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/cover_app_bar.dart';
import '../../../../core/widgets/load_view.dart';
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
import '../../../places/presentation/widgets/notebook_rating.dart';
import '../../../places/presentation/widgets/merge_sheet.dart';
import '../../../places/presentation/widgets/place_category.dart';
import '../../../shares/presentation/widgets/share_image.dart';
import '../../domain/owner.dart';
import '../../domain/owner_repository.dart';
import 'owner_place_photo_flight.dart'
    show ownerPlacePhotoTag, OwnerBranchPreview;
import 'owner_reports_page.dart' show reportFieldLabel;

/// Owner > Places > one branch: what the server holds (shared row, never a personal edit), who saved it by real name,
/// open reports. Opened from a restaurant's branch list. Edit (for everyone) is the main action; the rest is behind ⋮.
/// A user's place pages show the owner exactly what any user sees.
class OwnerPlacePage extends StatefulWidget {
  const OwnerPlacePage({super.key, required this.branchId, this.preview});

  final String branchId;
  final OwnerBranchPreview? preview;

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

  Future<void> _editPlace(OwnerPlaceDetail d) async {
    await PlaceEditPage.open(context, d.restaurant);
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

  /// Where a place is, for a pick and a question: its city, else its address.
  String _where(String? city, String? address) => city ?? address ?? '-';

  Future<void> _merge(OwnerPlaceDetail d) async {
    final l = AppLocalizations.of(context);
    final places = context.read<PlacesController>();
    final nav = Navigator.of(context);
    final other = await showBaseSheet<OwnerPlaceGroup>(
      context,
      builder: (_) => _PartnerSheet(
        owner: context.read<OwnerRepository>(),
        placeId: d.placeId,
        query: d.name,
      ),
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
      floating: false,
      builder: (_) => MergeSheet(
        places: [of(d.placeId, d.name), of(other.placeId, other.name)],
      ),
    );
    if (r == null || !mounted) return;
    // A merge cannot be undone: ask, naming both restaurants and where they are.
    if (!await showBaseDialog(
      context,
      message: l.ownerPlaceMergeConfirm(
        d.name,
        _where(d.city, d.address),
        other.name,
        other.locationSummary ?? '-',
        r.name ?? (r.into == d.placeId ? d.name : other.name),
      ),
      tone: DialogTone.danger,
      confirmLabel: l.mergeAction,
    )) {
      return;
    }
    if (!mounted) return;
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
    if (mounted && isOnTop(context)) nav.pop();
  }

  Future<void> _delete(OwnerPlaceDetail d) async {
    final nav = Navigator.of(context);
    if (await deleteBranch(context, d.branch, fallback: d.name) && mounted) {
      if (mounted && isOnTop(context)) nav.pop();
    }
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
    final initial = widget.preview;
    final placeId = d?.placeId ?? initial?.branch.placeId;
    final parentCover = d == null ? initial?.placeCover : d.restaurant.cover;
    final ownCover = d == null ? initial?.branch.cover : d.branchCover;
    final shared =
        parentCover != null && (ownCover == null || ownCover == parentCover);
    final fallback = ColoredBox(color: nb.mist);
    final Widget? photo;
    if (shared) {
      photo = ShareFill(
        key: ValueKey('owner-place-cover-$parentCover'),
        id: parentCover,
        placeId: placeId,
        fallback: fallback,
        cacheWidth:
            (MediaQuery.sizeOf(context).width *
                    MediaQuery.devicePixelRatioOf(context))
                .round()
                .clamp(600, 1600),
      );
      ShareFill.warm(context, photo);
    } else if (ownCover != null) {
      photo = BranchPhoto(
        branchId: widget.branchId,
        cover: ownCover,
        fallback: fallback,
      );
    } else {
      photo = null;
    }
    final tag = shared && placeId != null && initial?.placeCover == parentCover
        ? ownerPlacePhotoTag(placeId)
        : null;
    if (d == null) {
      return Scaffold(
        body: CustomScrollView(
          slivers: [
            CoverAppBar(
              photo: photo ?? const _NoCover(),
              height: photo == null ? 140 : null,
              title: initial?.branch.name ?? '',
              heroTag: tag,
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: LoadView(
                loading: _loading,
                error: _error,
                onReload: _load,
                child: null,
              ),
            ),
          ],
        ),
      );
    }
    final text = Theme.of(context).textTheme;
    final r = d.restaurant;
    return Scaffold(
      body: DetailTabs(
        coverBar: CoverAppBar(
          photo: photo ?? const _NoCover(),
          height: photo == null ? 140 : null,
          title: d.name,
          heroTag: tag,
          actions: [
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
        ),
        header: SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(spaceM, spaceM, spaceM, spaceS),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.name,
                  style: nb.hand.copyWith(fontSize: 34, height: 1.05),
                ),
                // "Mamak · Thai", then which outlet: as the user's place page.
                Padding(
                  padding: const EdgeInsets.only(top: spaceXs),
                  child: Row(
                    children: [
                      Icon(
                        placeCategoryIcon(r.category, r.subcategory),
                        size: 18,
                        color: nb.inkSoft,
                      ),
                      const SizedBox(width: spaceS),
                      Expanded(
                        child: Text(
                          <String>{
                            if (r.subcategory case final s?)
                              placeSubcategoryLabel(l, s)
                            else
                              placeCategoryLabel(l, r.category),
                            if (r.isFood) ?r.cuisine,
                            ?d.label,
                            ?d.city,
                          }.join(' · '),
                          style: text.bodyMedium?.copyWith(color: nb.inkSoft),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: spaceS),
                Wrap(
                  spacing: spaceXs,
                  runSpacing: spaceXs,
                  children: [
                    TagChip(TileTag(l.ownerPlaceSavers(d.savers.length))),
                    if (d.closed)
                      TagChip(TileTag(l.branchClosed, tone: TagTone.danger)),
                  ],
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
                  padding: const EdgeInsets.symmetric(horizontal: spaceM),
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
                HalalCertRow(title: d.label ?? cert.premise, cert: cert),
              fact(
                Icons.image_outlined,
                l.coverTitle,
                d.cover == null ? l.coverNone : l.ownerPlaceCoverSet,
              ),
              if (d.marketDays.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: spaceM),
                  child: MarketDaysList(schedule: d.marketDays),
                ),
              if (d.closed) fact(Icons.block, l.branchClosed, '-'),
            ],
          ),
          DetailSection(
            id: 'owner-place-tab-reviews',
            label: l.reviewsTitle,
            rows: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: spaceM),
                child: RatingLine(
                  key: const ValueKey('owner-place-rating'),
                  rating: d.rating,
                  onTap: () => context.push('/branches/${d.branchId}/reviews'),
                ),
              ),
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
                    leading: Avatar(
                      userId: s.userId,
                      avatar: s.avatar,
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
    );
  }
}

/// No cover yet: a short paper banner with a shop sign, as the user's place page.
class _NoCover extends StatelessWidget {
  const _NoCover();

  @override
  Widget build(BuildContext context) {
    final nb = Notebook.of(context);
    return ColoredBox(
      color: nb.mist,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: Icon(
            Icons.storefront_outlined,
            size: 48,
            color: nb.pandan.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
  }
}

/// Merge: finds the other restaurant. The search starts with the whole name; refine it by typing. Each row says
/// how many outlets it has, so the owner picks a restaurant group once. Pops the picked [OwnerPlaceGroup].
class _PartnerSheet extends StatefulWidget {
  const _PartnerSheet({
    required this.owner,
    required this.placeId,
    required this.query,
  });

  final OwnerRepository owner;
  final String placeId;
  final String query;

  @override
  State<_PartnerSheet> createState() => _PartnerSheetState();
}

class _PartnerSheetState extends State<_PartnerSheet> {
  late final _q = TextEditingController(text: widget.query);
  Timer? _debounce;
  List<OwnerPlaceGroup>? _hits;
  Object? _error;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final gen = ++_gen;
    try {
      final page = await widget.owner.places(q: _q.text.trim());
      if (mounted && gen == _gen) {
        setState(() {
          _hits = [
            for (final p in {
              for (final p in page.places)
                if (p.placeId != widget.placeId) p.placeId: p,
            }.values)
              p,
          ];
          _error = null;
        });
      }
    } catch (e) {
      if (mounted && gen == _gen) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final hits = _hits;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(spaceM, 0, spaceM, spaceS),
          child: TextField(
            key: const ValueKey('merge-partner-search'),
            controller: _q,
            decoration: InputDecoration(
              labelText: l.ownerPlaceMerge,
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: (_) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 400), _search);
            },
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.5,
          ),
          child: switch ((hits, _error)) {
            (_, final Object e) => Padding(
              padding: const EdgeInsets.all(spaceM),
              child: Text(errorText(l, e)),
            ),
            (null, _) => const Padding(
              padding: EdgeInsets.all(spaceM),
              child: Center(child: CircularProgressIndicator.adaptive()),
            ),
            (final h?, _) when h.isEmpty => Padding(
              padding: const EdgeInsets.all(spaceM),
              child: Text(l.ownerPlaceMergeNone),
            ),
            (final h?, _) => ListView(
              shrinkWrap: true,
              // Bottom only: each BaseTile keeps its own spaceM from the sheet's edges, in line with the search field.
              padding: const EdgeInsets.only(bottom: spaceM),
              children: [
                for (final p in h)
                  Padding(
                    padding: const EdgeInsets.only(bottom: spaceXs),
                    child: BaseTile(
                      dense: true,
                      title: p.name,
                      subtitle: [
                        l.branchesShowAll(p.branchCount),
                        ?p.locationSummary,
                      ].join(' · '),
                      onTap: () => Navigator.pop(context, p),
                    ),
                  ),
              ],
            ),
          },
        ),
      ],
    );
  }
}
