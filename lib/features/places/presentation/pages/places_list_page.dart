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
import '../place_photo_tag.dart';
import '../widgets/nearby_card.dart';
import '../widgets/nearby_sheet.dart';
import '../../../shares/presentation/widgets/share_image.dart';
import '../../../recipes/presentation/pages/recipe_detail_page.dart'
    show RecipePreview, recipePhotoTag;
import 'place_detail_page.dart' show PlacePhotoFlight;
import '../widgets/visibility_choice.dart';

enum PlacesFilter { all, mine, family }

enum SavedKind { all, recipes, places }

/// Been there (a confirmed receipt) / Want to try (none yet). Places only: recipes are hidden while it is set.
enum VisitFilter { all, been, toTry }

/// A notebook of saved places and recipes, newest first. In a family it can also show members' places and recipes.
class PlacesListPage extends StatefulWidget {
  const PlacesListPage({
    super.key,
    this.locate = lastKnownPosition,
    this.savedOnly = false,
  });

  /// Where the phone last was, for the nearby rows under All. Never asks for permission.
  final Future<({double lat, double lng})?> Function() locate;

  /// Simpanan omits nearby suggestions and its redundant map shortcut.
  final bool savedOnly;

  @override
  State<PlacesListPage> createState() => _PlacesListPageState();
}

class _PlacesListPageState extends State<PlacesListPage> {
  final _search = TextEditingController();
  PlacesFilter _filter = PlacesFilter.all;
  VisitFilter _visit = VisitFilter.all;
  SavedKind _kind = SavedKind.all;

  /// Other people's places near the phone's last position (All only); empty with no position.
  List<NearbyBranch> _nearby = const [];
  static const _nearbyKm = 5.0; // as the map

  @override
  void initState() {
    super.initState();
    if (!widget.savedOnly) unawaited(_loadNearby());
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
        q.isNotEmpty ||
        filter != PlacesFilter.all ||
        visit != VisitFilter.all ||
        _kind != SavedKind.all;
    final list = [
      for (final p in places.places)
        if (_kind != SavedKind.recipes &&
            (hit(p.restaurant.name) ||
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
          in _kind == SavedKind.places
              ? const <Recipe>[]
              : filter == PlacesFilter.family
              ? recipes.familyRecipes
              : recipes.recipes)
        if ((_kind == SavedKind.recipes || visit == VisitFilter.all) &&
            hit(r.name))
          r,
    ];
    // Under All, after the book: places nobody in it saved (the book's own row wins), nearest first.
    final nearby =
        widget.savedOnly ||
            _kind == SavedKind.recipes ||
            filter != PlacesFilter.all ||
            visit != VisitFilter.all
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
      SingleChildScrollView(
        key: const ValueKey('saved-kind-filters'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(notebookGutter + 4, 4, 12, 8),
        child: Row(
          spacing: 8,
          children: [
            for (final (kind, label) in [
              (SavedKind.all, l.savedFilterAll),
              (SavedKind.recipes, l.savedFilterRecipes),
              (SavedKind.places, l.savedFilterPlaces),
            ])
              ChoiceChip(
                key: ValueKey('saved-filter-${kind.name}'),
                label: Text(label),
                selected: _kind == kind,
                onSelected: (_) => setState(() {
                  _kind = kind;
                  if (kind == SavedKind.recipes) _visit = VisitFilter.all;
                }),
              ),
          ],
        ),
      ),
      if (inFamily)
        SingleChildScrollView(
          key: const ValueKey('book-filters'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(notebookGutter + 4, 0, 12, 8),
          child: Row(
            spacing: 8,
            children: [
              for (final (f, label) in [
                (PlacesFilter.all, l.bookAll),
                (PlacesFilter.mine, l.bookMine),
                (PlacesFilter.family, l.bookFamily),
              ])
                ChoiceChip(
                  key: ValueKey('book-filter-${f.name}'),
                  label: Text(label),
                  selected: filter == f,
                  onSelected: (_) => setState(() => _filter = f),
                ),
            ],
          ),
        ),
      if (anyVisited && _kind != SavedKind.recipes)
        SingleChildScrollView(
          key: const ValueKey('saved-visit-filters'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(notebookGutter + 4, 0, 12, 8),
          child: Row(
            spacing: 8,
            children: [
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
      for (final s in shared.reading)
        ReadingShareRow(key: ValueKey('reading-${s.id}'), share: s),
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
    } else if (_kind != SavedKind.recipes &&
        list.isEmpty &&
        places.error != null) {
      lines = [
        _Note(text: l.placesLoadFailed),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: notebookGutter + 2),
            child: TextButton(onPressed: places.load, child: Text(l.tryAgain)),
          ),
        ),
        if (_kind != SavedKind.places && recipes.error != null)
          _RecipesError(onRetry: recipes.load),
        for (final r in bookRecipes) RecipeTile(recipe: r),
      ];
    } else if (_kind != SavedKind.places &&
        list.isEmpty &&
        bookRecipes.isEmpty &&
        recipes.error != null) {
      lines = [_RecipesError(onRetry: recipes.load)];
    } else if (list.isEmpty &&
        bookRecipes.isEmpty &&
        nearby.isEmpty &&
        inbox.isEmpty) {
      lines = [_Note(text: widget.savedOnly ? l.savedEmpty : l.homeEmpty)];
    } else {
      // One list, newest first: a shop icon = a place, a book icon = a recipe.
      final items = <(DateTime, Widget)>[
        for (final p in list)
          (
            p.createdAt,
            FreshHighlight(
              key: ValueKey('place-${p.id}'),
              fresh: shared.isFresh(p.restaurant.id),
              child: PlaceTile(place: p),
            ),
          ),
        for (final r in bookRecipes)
          (
            r.createdAt,
            FreshHighlight(
              key: ValueKey('recipe-${r.id}'),
              fresh: shared.isFresh(r.id),
              child: RecipeTile(recipe: r),
            ),
          ),
      ]..sort((a, b) => b.$1.compareTo(a.$1));
      lines = [
        if (_kind != SavedKind.places && recipes.error != null)
          _RecipesError(onRetry: recipes.load),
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

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        title: NotebookTitle(l.savedTitle),
        actions: [
          if (!widget.savedOnly)
            IconButton(
              key: const ValueKey('book-map'),
              tooltip: l.navMap,
              icon: const Icon(Icons.map_outlined),
              onPressed: () => context.push('/map'),
            ),
        ],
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
