import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/cover_app_bar.dart';
import '../../../../core/widgets/load_view.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../places/presentation/pages/place_edit_page.dart';
import '../../../places/presentation/widgets/halal_status.dart';
import '../../../places/presentation/widgets/notebook_rating.dart';
import '../../../shares/presentation/widgets/share_image.dart';
import '../../domain/owner.dart';
import '../../domain/owner_repository.dart';
import 'owner_place_photo_flight.dart';

/// Owner > Places > one restaurant: branch-level status stays on each outlet row.
class OwnerPlaceGroupPage extends StatefulWidget {
  const OwnerPlaceGroupPage({
    super.key,
    required this.placeId,
    this.initialName,
    this.initialCover,
    this.closePanel,
  });

  final String placeId;
  final String? initialName;
  final String? initialCover;
  final VoidCallback? closePanel;

  @override
  State<OwnerPlaceGroupPage> createState() => _OwnerPlaceGroupPageState();
}

class _OwnerPlaceGroupPageState extends State<OwnerPlaceGroupPage> {
  OwnerPlaceBranchesPage? _page;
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
      final page = await context.read<OwnerRepository>().placeBranches(
        widget.placeId,
      );
      if (mounted) {
        setState(() {
          _page = page;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final page = _page;
    final branches = page?.branches ?? const <OwnerPlace>[];
    final restaurant = page?.restaurant;
    final certified = [
      for (final branch in branches)
        if (branch.halalCert != null) branch,
    ];
    final brandOnly = restaurant?.halalBrand == null
        ? const <OwnerPlace>[]
        : [
            for (final branch in branches)
              if (branch.halalCert == null && !branch.closed) branch,
          ];
    final halalClaim =
        restaurant?.halalClaim != null && restaurant?.halalQuote != null;
    final cover = page == null ? widget.initialCover : restaurant?.cover;
    final photo = cover == null
        ? null
        : ShareFill(
            key: ValueKey('owner-place-group-cover-$cover'),
            id: cover,
            placeId: widget.placeId,
            fallback: ColoredBox(color: Theme.of(context).colorScheme.surface),
            cacheWidth:
                (MediaQuery.sizeOf(context).width *
                        MediaQuery.devicePixelRatioOf(context))
                    .round()
                    .clamp(600, 1600),
          );
    ShareFill.warm(context, photo);
    final coverBar = CoverAppBar(
      photo: photo ?? const _NoPlaceCover(),
      height: photo == null ? 140 : null,
      title: page?.place.name ?? widget.initialName ?? '',
      heroTag: photo == null ? null : ownerPlacePhotoTag(widget.placeId),
      showBack: widget.closePanel == null,
      actions: [
        if (widget.closePanel case final close?) CloseButton(onPressed: close),
        if (restaurant != null)
          IconButton(
            key: const ValueKey('owner-place-group-edit'),
            tooltip: l.placeEdit,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              await PlaceEditPage.open(context, restaurant);
              if (mounted) await _load();
            },
          ),
      ],
    );
    return Scaffold(
      body: page == null
          ? CustomScrollView(
              slivers: [
                coverBar,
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
            )
          : LoadView(
              loading: _loading,
              error: _error,
              onReload: _load,
              child: DetailTabs(
                coverBar: coverBar,
                header: SliverToBoxAdapter(
                  child: _PlaceSummary(place: page.place),
                ),
                sections: [
                  DetailSection(
                    id: 'owner-place-group-tab-branches',
                    label: '${l.branchesTitle} (${branches.length})',
                    rows: [
                      for (final branch in branches)
                        _BranchTile(
                          branch: branch,
                          onTap: () async {
                            await context.push(
                              '/owner/places/${branch.branchId}',
                              extra: OwnerBranchPreview(
                                branch: branch,
                                placeCover: cover,
                              ),
                            );
                            if (mounted) _load();
                          },
                        ),
                    ],
                  ),
                  if (restaurant!.isFood)
                    DetailSection(
                      id: 'owner-place-group-tab-halal',
                      label: l.placeTabHalal,
                      rows: [
                        if (certified.isNotEmpty) ...[
                          SectionHeader(l.halalCertTitle),
                          for (final branch in certified)
                            HalalCertRow(
                              key: ValueKey(
                                'owner-halal-cert-${branch.branchId}',
                              ),
                              title:
                                  branch.label ??
                                  branch.branch.where ??
                                  branch.halalCert!.premise,
                              cert: branch.halalCert!,
                              note: branch == certified.last,
                            ),
                        ],
                        if (restaurant.halalBrand case final brand?
                            when brandOnly.isNotEmpty) ...[
                          SectionHeader(l.halalBrandTitle),
                          HalalBrandRow(
                            outlets: brand.outlets,
                            url: brand.url,
                            branches: [
                              for (final branch in brandOnly) branch.branch,
                            ],
                          ),
                        ],
                        if (halalClaim) ...[
                          SectionHeader(l.halalTitle),
                          HalalQuoteRow(
                            claim: restaurant.halalClaim,
                            quote: restaurant.halalQuote!,
                            sourceUrl: restaurant.halalSourceUrl,
                          ),
                        ],
                        if (!halalClaim &&
                            certified.isEmpty &&
                            brandOnly.isEmpty)
                          ListTile(
                            key: const ValueKey('owner-halal-empty'),
                            leading: Icon(
                              Icons.help_outline,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                            title: Text(l.halalEmptyTitle),
                            subtitle: Text(l.halalEmptyText),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            spaceM,
                            spaceM,
                            spaceM,
                            0,
                          ),
                          child: Text(
                            l.halalDisclaimer,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ),
                      ],
                    ),
                  DetailSection(
                    id: 'owner-place-group-tab-reviews',
                    label: l.reviewsTitle,
                    rows: [
                      for (final branch in branches)
                        _ReviewBranchTile(
                          branch: branch,
                          onTap: () => context.push(
                            '/branches/${branch.branchId}/reviews',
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

class _NoPlaceCover extends StatelessWidget {
  const _NoPlaceCover();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return ColoredBox(
      color: color.surfaceContainerHighest,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: Icon(
            Icons.storefront_outlined,
            size: 48,
            color: color.onSurfaceVariant.withValues(alpha: 0.55),
          ),
        ),
      ),
    );
  }
}

class _PlaceSummary extends StatelessWidget {
  const _PlaceSummary({required this.place});

  final OwnerPlaceGroup place;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(spaceM, spaceM, spaceM, spaceS),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            place.name,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: spaceXs),
          if (place.locationSummary case final location?)
            Padding(
              padding: const EdgeInsets.only(bottom: spaceS),
              child: Text(
                location.replaceAll(RegExp(r',\s*'), ', '),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          Wrap(
            spacing: spaceXs,
            runSpacing: spaceXs,
            children: [
              TagChip(TileTag(l.branchesShowAll(place.branchCount))),
              if (place.saves > 0)
                TagChip(TileTag(l.ownerPlaceSaves(place.saves))),
              if (place.openReports > 0)
                TagChip(
                  TileTag(
                    l.ownerReviewReportCount(place.openReports),
                    tone: TagTone.danger,
                  ),
                ),
              if (place.hiddenHandPinBranches > 0)
                TagChip(TileTag(l.ownerPlaceHiddenHandPin, tone: TagTone.warn)),
              if (place.hiddenBranches > place.hiddenHandPinBranches)
                TagChip(
                  TileTag(l.ownerPlaceHiddenTextOnly, tone: TagTone.warn),
                ),
              if (place.closedBranches > 0)
                TagChip(TileTag(l.ownerPlaceClosed)),
              if (place.noPinBranches > 0)
                TagChip(TileTag(l.ownerPlacesFilterNoPin)),
            ],
          ),
        ],
      ),
    );
  }
}

class _BranchTile extends StatelessWidget {
  const _BranchTile({required this.branch, required this.onTap});

  final OwnerPlace branch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final where = [?branch.city, ?branch.state].join(', ');
    final tags = [
      if (branch.hidden case final hidden?)
        TileTag(
          hidden == OwnerPlaceHidden.handPin
              ? l.ownerPlaceHiddenHandPin
              : l.ownerPlaceHiddenTextOnly,
          tone: TagTone.warn,
        ),
      if (branch.closed) TileTag(l.ownerPlaceClosed),
      if (branch.lat == null || branch.lng == null)
        TileTag(l.ownerPlacesFilterNoPin),
      if (branch.openReports > 0)
        TileTag(
          l.ownerReviewReportCount(branch.openReports),
          tone: TagTone.danger,
        ),
      if (branch.saves > 0) TileTag(l.ownerPlaceSaves(branch.saves)),
    ];
    return ListTile(
      leading: Icon(
        Icons.storefront,
        color: Theme.of(context).colorScheme.primary,
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
      title: Text(
        branch.label?.isNotEmpty == true ? branch.label! : branch.name,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: branch.closed
              ? Theme.of(context).colorScheme.onSurfaceVariant
              : null,
          decoration: branch.closed ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (where.isNotEmpty || branch.address != null)
            Text(
              where.isNotEmpty ? where : branch.address!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: spaceXs),
            Wrap(
              spacing: spaceXs,
              runSpacing: spaceXs,
              children: [for (final tag in tags) TagChip(tag)],
            ),
          ],
        ],
      ),
    );
  }
}

class _ReviewBranchTile extends StatelessWidget {
  const _ReviewBranchTile({required this.branch, required this.onTap});

  final OwnerPlace branch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    key: ValueKey('owner-place-review-${branch.branchId}'),
    leading: const Icon(Icons.rate_review_outlined),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
    title: Text(branch.label?.isNotEmpty == true ? branch.label! : branch.name),
    subtitle: RatingLine(rating: branch.rating, onTap: onTap),
  );
}
