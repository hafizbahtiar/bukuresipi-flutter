import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/cover_app_bar.dart';
import '../../../../core/widgets/notebook.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../auth/presentation/auth_text.dart';
import '../../../family/presentation/family_controller.dart';
import '../../../recipes/domain/recipe.dart';
import '../../../recipes/presentation/recipes_controller.dart';
import '../../../shares/presentation/recent_shares.dart';
import '../../../shares/presentation/widgets/share_reading.dart';
import '../../domain/place.dart';
import '../../domain/nearby_branch.dart';
import '../../domain/nearby_math.dart';
import '../location.dart';
import '../places_controller.dart';
import '../widgets/nearby_card.dart';
import '../widgets/nearby_sheet.dart';
import '../widgets/merge_sheet.dart';
import '../../../shares/presentation/widgets/share_image.dart';
import '../../../recipes/presentation/pages/recipe_detail_page.dart'
    show RecipePreview, recipePhotoTag;
import 'place_detail_page.dart' show PlacePhotoFlight, placePhotoTag;
import '../widgets/visibility_choice.dart';

enum PlacesFilter { all, mine, family }

/// Been there (a confirmed receipt) / Want to try (none yet). Places only: recipes are hidden while it is set.
enum VisitFilter { all, been, toTry }

/// The Book tab: a notebook page, one saved place per line, newest first. In a family it also holds the members'
/// places (All · Mine · Family); the search box filters places and recipes by name on the phone (the book is small).
class PlacesListPage extends StatefulWidget {
  const PlacesListPage({super.key, this.locate = lastKnownPosition});

  /// Where the phone last was, for the nearby rows under All. Never asks for permission.
  final Future<({double lat, double lng})?> Function() locate;

  @override
  State<PlacesListPage> createState() => _PlacesListPageState();
}

class _PlacesListPageState extends State<PlacesListPage> {
  final _search = TextEditingController();
  PlacesFilter _filter = PlacesFilter.all;
  VisitFilter _visit = VisitFilter.all;

  /// Other people's places near the phone's last position (All only); empty with no position.
  List<NearbyBranch> _nearby = const [];
  static const _nearbyKm = 5.0; // as the map

  @override
  void initState() {
    super.initState();
    unawaited(_loadNearby());
  }

  // Loaded once per page open (and after a save or edit), not on every return to the tab.
  Future<void> _loadNearby() async {
    final here = await widget.locate();
    if (here == null || !mounted) return;
    try {
      final rows = await context.read<PlacesController>().nearby(
        here.lat,
        here.lng,
        _nearbyKm,
      );
      if (mounted) setState(() => _nearby = rows);
    } catch (_) {
      // Nearby is extra: the book works without it.
    }
  }

  void _openNearby(NearbyBranch n) {
    final places = context.read<PlacesController>();
    showBaseSheet<void>(
      context,
      builder: (_) => NearbySheet(
        place: n,
        onEdited: _loadNearby,
        onSave: () async {
          await saveAsMine(
            context,
            (a) => places.saveBranch(n.branchId, anonymous: a),
          );
          await _loadNearby();
        },
      ),
    );
  }

  /// Owner's Merge: the restaurants picked (null = not merging). Recipes can't be picked.
  Set<String>? _merging;

  /// The merge request is running: the button shows a spinner and can't be tapped again.
  bool _mergeBusy = false;

  Future<void> _merge(List<Place> picked) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final places = context.read<PlacesController>();
    final r = await showBaseSheet<({String into, String? name})>(
      context,
      builder: (_) => MergeSheet(places: picked),
    );
    if (r == null || !mounted) return;
    setState(() => _mergeBusy = true);
    try {
      await places.mergeRestaurants(
        [
          for (final p in picked)
            if (p.restaurant.id != r.into) p.restaurant.id,
        ],
        r.into,
        name: r.name,
      );
      if (mounted) setState(() => _merging = null);
      messenger.showSnackBar(SnackBar(content: Text(l.mergeDone)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
    } finally {
      if (mounted) setState(() => _mergeBusy = false);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final places = context.watch<PlacesController>();
    final recipes = context.watch<RecipesController>();
    final inFamily = context.watch<FamilyController?>()?.inFamily ?? false;
    final filter = inFamily ? _filter : PlacesFilter.all;
    final q = _search.text.trim().toLowerCase();
    bool hit(String? s) => q.isEmpty || (s?.toLowerCase().contains(q) ?? false);
    // Shown once a receipt has marked a place: before that every place would be "Want to try".
    final beenCount = places.places.where((p) => p.visited).length;
    final anyVisited = beenCount > 0;
    final visit = anyVisited ? _visit : VisitFilter.all;
    final searching =
        q.isNotEmpty || filter != PlacesFilter.all || visit != VisitFilter.all;
    final merging = _merging;
    final isOwner = context.watch<AuthController?>()?.user?.isOwner ?? false;
    final list = [
      for (final p in places.places)
        if ((hit(p.restaurant.name) ||
                hit(p.savedBranch?.where) ||
                hit(p.note)) &&
            switch (filter) {
              PlacesFilter.all => true,
              PlacesFilter.mine => p.mine,
              PlacesFilter.family => p.savedByOthers.isNotEmpty,
            } &&
            switch (visit) {
              VisitFilter.all => true,
              VisitFilter.been => p.visited,
              VisitFilter.toTry => !p.visited,
            })
          p,
    ];
    final bookRecipes = [
      for (final r
          in filter == PlacesFilter.family
              ? recipes.familyRecipes
              : recipes.recipes)
        if (visit == VisitFilter.all && hit(r.name)) r,
    ];
    // Under All, after the book: places nobody in it saved (the book's own row wins), nearest first.
    final nearby =
        filter != PlacesFilter.all ||
            visit != VisitFilter.all ||
            merging != null
        ? const <NearbyBranch>[]
        : [
            for (final n in othersNearby(_nearby, places.places))
              if (hit(n.name) || hit(n.label) || hit(n.address)) n,
          ];
    final tools = [
      NotebookRow(
        mark: Icon(Icons.search, size: 20, color: nb.inkSoft),
        trailing: q.isEmpty
            ? null
            : IconButton(
                tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => setState(_search.clear),
              ),
        child: TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: l.bookSearchHint,
            border: InputBorder.none,
          ),
        ),
      ),
      // One row of filters, as Home's: whose (in a family), then Been there / Want to try (tap again = off).
      SingleChildScrollView(
        key: const ValueKey('book-filters'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(notebookGutter + 4, 4, 12, 8),
        child: Row(
          spacing: 8,
          children: [
            for (final (f, label) in [
              (PlacesFilter.all, l.bookAll),
              (PlacesFilter.mine, l.bookMine),
              if (inFamily) (PlacesFilter.family, l.bookFamily),
            ])
              ChoiceChip(
                key: ValueKey('book-filter-${f.name}'),
                label: Text(label),
                selected: filter == f,
                onSelected: (_) => setState(() => _filter = f),
              ),
            if (anyVisited)
              SizedBox(height: 24, child: VerticalDivider(color: nb.line)),
            if (anyVisited)
              for (final (v, label, n) in [
                (VisitFilter.been, l.bookBeen, beenCount),
                (
                  VisitFilter.toTry,
                  l.bookToTry,
                  places.places.length - beenCount,
                ),
              ])
                FilterChip(
                  key: ValueKey('book-visit-${v.name}'),
                  label: Text('$label · $n'),
                  selected: visit == v,
                  onSelected: (on) =>
                      setState(() => _visit = on ? v : VisitFilter.all),
                ),
          ],
        ),
      ),
    ];
    final shared = context.watch<RecentShares>();
    // Shares the server is still reading, or could not read (last 24 h), above the saved places.
    final inbox = [
      if (merging == null)
        for (final s in shared.reading)
          ReadingShareRow(key: ValueKey('reading-${s.id}'), share: s),
      if (merging == null)
        for (final s in shared.failed)
          ShareProblemRow(key: ValueKey('problem-${s.id}'), share: s),
    ];

    final List<Widget> lines;
    if (!places.loaded || !recipes.loaded) {
      lines = const [
        Padding(
          padding: EdgeInsets.all(48),
          child: Center(child: CircularProgressIndicator.adaptive()),
        ),
      ];
    } else if (searching &&
        list.isEmpty &&
        bookRecipes.isEmpty &&
        nearby.isEmpty) {
      lines = [_Note(text: l.bookNoMatch)];
    } else if (list.isEmpty && places.error != null) {
      lines = [
        _Note(text: l.placesLoadFailed),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: notebookGutter + 2),
            child: TextButton(onPressed: places.load, child: Text(l.tryAgain)),
          ),
        ),
        if (recipes.error != null) _RecipesError(onRetry: recipes.load),
        for (final r in bookRecipes) RecipeTile(recipe: r),
      ];
    } else if (list.isEmpty && bookRecipes.isEmpty && recipes.error != null) {
      lines = [_RecipesError(onRetry: recipes.load)];
    } else if (list.isEmpty &&
        bookRecipes.isEmpty &&
        nearby.isEmpty &&
        inbox.isEmpty) {
      lines = [_Note(text: l.homeEmpty)];
    } else {
      // One list, newest first: a shop icon = a place, a book icon = a recipe.
      final items = <(DateTime, Widget)>[
        for (final p in list)
          (
            p.createdAt,
            FreshHighlight(
              key: ValueKey('place-${p.id}'),
              fresh: shared.isFresh(p.restaurant.id),
              child: merging == null
                  ? PlaceTile(place: p)
                  : _Pickable(
                      key: ValueKey('merge-${p.restaurant.id}'),
                      picked: merging.contains(p.restaurant.id),
                      onTap: () => setState(() {
                        if (!merging.remove(p.restaurant.id)) {
                          merging.add(p.restaurant.id);
                        }
                      }),
                      child: PlaceTile(place: p),
                    ),
            ),
          ),
        for (final r in bookRecipes)
          (
            r.createdAt,
            FreshHighlight(
              key: ValueKey('recipe-${r.id}'),
              fresh: shared.isFresh(r.id),
              // Merging is for places: a recipe stays greyed out and can't be picked.
              child: merging == null
                  ? RecipeTile(recipe: r)
                  : IgnorePointer(
                      child: Opacity(
                        opacity: 0.35,
                        child: RecipeTile(recipe: r),
                      ),
                    ),
            ),
          ),
      ]..sort((a, b) => b.$1.compareTo(a.$1));
      lines = [
        if (recipes.error != null) _RecipesError(onRetry: recipes.load),
        for (final i in items) i.$2,
        for (final n in nearby)
          Padding(
            padding: const EdgeInsets.fromLTRB(spaceM, 0, spaceM, spaceS),
            child: SizedBox(
              key: ValueKey('nearby-card-${n.branchId}'),
              height: NearbyCard.heightOf(context),
              child: NearbyCard(place: n, onTap: () => _openNearby(n)),
            ),
          ),
      ];
    }

    final picked = [
      if (merging != null)
        for (final p in places.places)
          if (merging.contains(p.restaurant.id)) p,
    ];
    return PopScope(
      // Back leaves merge mode first, not the page.
      canPop: merging == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_mergeBusy) setState(() => _merging = null);
      },
      child: Scaffold(
        appBar: merging != null
            ? AppBar(
                toolbarHeight: 76,
                leading: IconButton(
                  key: const ValueKey('merge-cancel'),
                  tooltip: MaterialLocalizations.of(context).cancelButtonLabel,
                  icon: const Icon(Icons.close),
                  onPressed: _mergeBusy
                      ? null
                      : () => setState(() => _merging = null),
                ),
                title: Text(l.mergePicked(picked.length)),
              )
            : AppBar(
                toolbarHeight: 76,
                title: NotebookTitle(l.homeTitle),
                actions: [
                  // Owner: one company saved under several names becomes one restaurant.
                  if (isOwner)
                    IconButton(
                      key: const ValueKey('book-merge'),
                      tooltip: l.mergeAction,
                      icon: const Icon(Icons.merge_type),
                      onPressed: () => setState(() => _merging = {}),
                    ),
                  IconButton(
                    key: const ValueKey('book-map'),
                    tooltip: l.navMap,
                    icon: const Icon(Icons.map_outlined),
                    onPressed: () => context.push('/map'),
                  ),
                ],
              ),
        // Merge mode: the button at the bottom, where the thumb is, with what to do next.
        bottomNavigationBar: merging == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (picked.length < 2)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            l.mergeNeedTwo,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          key: const ValueKey('merge-next'),
                          icon: _mergeBusy
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.merge_type),
                          onPressed: picked.length < 2 || _mergeBusy
                              ? null
                              : () => _merge(picked),
                          label: Text(
                            picked.length < 2
                                ? l.mergeAction
                                : '${l.mergeAction} (${picked.length})',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        body: NotebookPage(
          child: RefreshIndicator(
            // Everything on the page: a new recipe or a cleared share shows without a restart.
            onRefresh: () =>
                Future.wait([places.load(), recipes.load(), shared.load()]),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.only(bottom: navRoom(context)),
              // The search box once there is something to search.
              children: [
                ...inbox,
                if (places.places.isNotEmpty ||
                    recipes.recipes.isNotEmpty ||
                    searching)
                  ...tools,
                ...lines,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One saved place on its line: a mark in the margin (pinned or not), the name, then where it is.
class PlaceTile extends StatelessWidget {
  const PlaceTile({super.key, required this.place});

  final Place place;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    final branch = place.savedBranch;
    final pinned = place.pins.isNotEmpty;
    final where = pinned ? (branch?.where ?? branch?.label) : l.noPin;
    final others = place.savedByOthers;
    final r = place.restaurant;
    // As Home and the map: an outlet on JAKIM (valid) first, else the post's quoted claim. Food only.
    final halal = !r.isFood
        ? null
        : place.branches.any(
            (b) => !b.closed && b.halalCert?.expiredAt(DateTime.now()) == false,
          )
        ? TileTag(l.feedJakimHalal, tone: TagTone.good)
        : r.halalClaim == 'says_halal' && r.halalQuote != null
        ? TileTag(l.feedSaysHalal)
        : null;
    return NotebookRow(
      trailing:
          place.private ||
              place.shareId != null ||
              place.restaurant.cover != null
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (place.private)
                  Tooltip(
                    message: l.visibilityOnlyMe,
                    child: Icon(
                      Icons.lock_outline,
                      size: 18,
                      color: nb.inkSoft,
                    ),
                  ),
                // The same hero as Home's card: the photo flies into the page's header.
                if (placePhoto(place) case final photo?)
                  Hero(
                    tag: placePhotoTag(place.id),
                    flightShuttleBuilder: CoverAppBar.pageShuttle,
                    child: photo,
                  ),
              ],
            )
          : null,
      // Green = on the map, yellow = no pin yet (as PinMark).
      mark: Icon(
        Icons.storefront,
        size: 20,
        color: pinned ? nb.pandan : nb.kunyit,
      ),
      onTap: () => context.push(
        '/places/${place.id}',
        extra: placePhoto(place) == null ? null : const PlacePhotoFlight(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            place.restaurant.name,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (where != null && where.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                where,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium?.copyWith(color: nb.inkSoft),
              ),
            ),
          if (others.isNotEmpty)
            Text(
              others.join(', '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(
                color: nb.pandanDeep,
                fontWeight: FontWeight.w600,
              ),
            ),
          if (halal != null || place.regular)
            Padding(
              padding: const EdgeInsets.only(top: spaceXs),
              child: Wrap(
                spacing: spaceXs,
                runSpacing: spaceXs,
                children: [
                  if (halal != null)
                    TagChip(
                      halal,
                      key: ValueKey('place-halal-tag-${place.id}'),
                    ),
                  if (place.regular)
                    TagChip(
                      TileTag(l.placeRegular),
                      key: ValueKey('place-regular-tag-${place.id}'),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class RecipeTile extends StatelessWidget {
  const RecipeTile({super.key, required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    final counts = [
      if (recipe.ingredientCount > 0)
        l.recipeIngredientCount(recipe.ingredientCount),
      if (recipe.stepCount > 0) l.recipeStepCount(recipe.stepCount),
    ];
    return NotebookRow(
      mark: Icon(Icons.menu_book, size: 20, color: nb.inkSoft),
      // The same hero as Home's card when there is a photo (not the drawing).
      trailing: recipe.cover == null && recipe.shareId == null
          ? recipeSnapshot(recipe)
          : Hero(
              tag: recipePhotoTag(recipe.id),
              flightShuttleBuilder: CoverAppBar.pageShuttle,
              child: recipeSnapshot(recipe),
            ),
      onTap: () => context.push(
        '/recipes/${recipe.id}',
        extra: RecipePreview(
          name: recipe.name,
          cover: recipe.cover,
          shareId: recipe.shareId,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            recipe.name,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (counts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                counts.join(' · '),
                style: text.bodyMedium?.copyWith(color: nb.inkSoft),
              ),
            ),
        ],
      ),
    );
  }
}

/// A recipe reload that failed while the rest of the book still shows: the message and a retry.
class _RecipesError extends StatelessWidget {
  const _RecipesError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    return NotebookRow(
      mark: Icon(Icons.error_outline, size: 18, color: nb.margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.recipesLoadFailed),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: Text(l.tryAgain),
          ),
        ],
      ),
    );
  }
}

/// A line of guidance written on the page.
class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(notebookGutter + 10, 24, 24, 8),
    child: Text(
      text,
      style: Notebook.of(context).hand.copyWith(fontSize: 24, height: 1.25),
    ),
  );
}

/// A place in Merge mode: a tap picks it (tick on the right); its own taps are off.
class _Pickable extends StatelessWidget {
  const _Pickable({
    super.key,
    required this.picked,
    required this.onTap,
    required this.child,
  });

  final bool picked;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final nb = Notebook.of(context);
    return Semantics(
      selected: picked,
      button: true,
      child: Material(
        // A picked place stands out on the whole line, not only by its tick.
        color: picked ? nb.pandan.withValues(alpha: 0.10) : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Row(
            children: [
              Expanded(child: IgnorePointer(child: child)),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Icon(
                  picked ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: picked ? nb.pandan : nb.inkSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
