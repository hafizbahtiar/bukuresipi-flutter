import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/content_tabs.dart';
import '../../../../core/widgets/cover_app_bar.dart';
import '../../../../core/widgets/notebook.dart';
import '../../../../core/widgets/wide_page.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../family/presentation/family_controller.dart';
import '../../../home/presentation/add_sheet.dart';
import '../../../home/presentation/widgets/feed_empty.dart';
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
    show RecipePreview, recipePhotoTag, RecipeDetailPage;
import 'place_detail_page.dart' show PlacePhotoFlight, PlaceDetailPage;
import '../widgets/visibility_choice.dart';

enum PlacesFilter { all, mine, family }

enum SavedKind { all, recipes, places }

/// Been there (a confirmed receipt) / Want to try (none yet). Places only: recipes are hidden while it is set.
enum VisitFilter { all, been, toTry }

/// Keep the reading pane mounted across a fold, including its tabs and any edits.
class SavedBrowser extends StatefulWidget {
  const SavedBrowser({super.key});

  @override
  State<SavedBrowser> createState() => _SavedBrowserState();
}

class _SavedBrowserState extends State<SavedBrowser> {
  final _listKey = GlobalKey();
  final _nav = GlobalKey<NavigatorState>();
  Widget? _detail;

  void _select(Widget detail) {
    if (_detail?.key == detail.key) return;
    // A form or editor above the current detail owns the pane until it closes.
    if (_nav.currentState != null && !(_detailRoute?.isCurrent ?? true)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _detail = detail);
  }

  ModalRoute<dynamic>? _detailRoute;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final split =
        width >= 1200 &&
        !media.displayFeatures.any(
          (f) => f.bounds.width > 0 && f.bounds.height >= media.size.height,
        );
    final detail = _detail;
    final left = split && detail != null ? width * .38 : width;
    Widget pane(double w, Widget child) => MediaQuery(
      data: media.copyWith(size: Size(w, media.size.height)),
      child: WidePage(child: child),
    );
    return Stack(
      children: [
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: left,
          child: Offstage(
            offstage: detail != null && !split,
            child: pane(
              left,
              PlacesListPage(
                key: _listKey,
                savedOnly: true,
                onOpen: split ? _select : null,
              ),
            ),
          ),
        ),
        if (detail != null)
          Positioned(
            top: 0,
            bottom: 0,
            right: 0,
            left: split ? left : 0,
            child: pane(
              split ? width - left : width,
              HeroControllerScope.none(
                child: NavigatorPopHandler<Object?>(
                  onPopWithResult: (value) => _nav.currentState?.pop(value),
                  child: Navigator(
                    key: _nav,
                    pages: [
                      const MaterialPage<void>(child: SizedBox.shrink()),
                      MaterialPage<void>(
                        key: ValueKey(detail.key),
                        child: Builder(
                          builder: (context) {
                            if (_detail?.key == detail.key) {
                              _detailRoute = ModalRoute.of(context);
                            }
                            return detail;
                          },
                        ),
                      ),
                    ],
                    onDidRemovePage: (page) {
                      if (mounted && page.key == ValueKey(_detail?.key)) {
                        setState(() => _detail = null);
                      }
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A notebook of saved places and recipes, newest first. In a family it can also show members' places and recipes.
class PlacesListPage extends StatefulWidget {
  const PlacesListPage({
    super.key,
    this.locate = lastKnownPosition,
    this.savedOnly = false,
    this.onOpen,
  });

  /// Where the phone last was, for the nearby rows under All. Never asks for permission.
  final Future<({double lat, double lng})?> Function() locate;

  /// Simpanan omits nearby suggestions and its redundant map shortcut.
  final bool savedOnly;
  final ValueChanged<Widget>? onOpen;

  @override
  State<PlacesListPage> createState() => _PlacesListPageState();
}

class _PlacesListPageState extends State<PlacesListPage> {
  final _search = TextEditingController();
  PlacesFilter _filter = PlacesFilter.all;
  VisitFilter _visit = VisitFilter.all;
  SavedKind _kind = SavedKind.all;

  /// Two or more posts being read fold into one line until it is tapped.
  bool _readingOpen = false;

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

  void _clearFilters() {
    _filter = PlacesFilter.all;
    _visit = VisitFilter.all;
  }

  /// Whose saves (in a family) and Been there / Want to try, applied as they are tapped.
  void _openFilters({
    required bool inFamily,
    required bool visits,
    required int been,
    required int toTry,
  }) {
    final l = AppLocalizations.of(context);
    showBaseSheet<void>(
      context,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) {
          void pick(VoidCallback change) {
            setState(change);
            setSheet(() {});
          }

          final theme = Theme.of(sheet);
          final showVisits = visits && _kind != SavedKind.recipes;
          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(spaceM),
            children: [
              Text(l.bookFilter, style: theme.textTheme.titleMedium),
              if (inFamily) ...[
                const SizedBox(height: spaceM),
                Text(l.bookFilterWhose, style: theme.textTheme.bodyMedium),
                const SizedBox(height: spaceS),
                Wrap(
                  key: const ValueKey('book-filters'),
                  spacing: spaceS,
                  children: [
                    for (final (f, label) in [
                      (PlacesFilter.all, l.bookAll),
                      (PlacesFilter.mine, l.bookMine),
                      (PlacesFilter.family, l.bookFamily),
                    ])
                      ChoiceChip(
                        key: ValueKey('book-filter-${f.name}'),
                        label: Text(label),
                        selected: _filter == f,
                        onSelected: (_) => pick(() => _filter = f),
                      ),
                  ],
                ),
              ],
              if (showVisits) ...[
                const SizedBox(height: spaceM),
                Text(l.bookFilterVisits, style: theme.textTheme.bodyMedium),
                const SizedBox(height: spaceS),
                Wrap(
                  key: const ValueKey('saved-visit-filters'),
                  spacing: spaceS,
                  children: [
                    for (final (v, label, n) in [
                      (VisitFilter.been, l.bookBeen, been),
                      (VisitFilter.toTry, l.bookToTry, toTry),
                    ])
                      FilterChip(
                        key: ValueKey('book-visit-${v.name}'),
                        label: Text('$label · $n'),
                        selected: _visit == v,
                        onSelected: (on) =>
                            pick(() => _visit = on ? v : VisitFilter.all),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: spaceM),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const ValueKey('book-filter-clear'),
                  onPressed:
                      _filter == PlacesFilter.all && _visit == VisitFilter.all
                      ? null
                      : () => pick(_clearFilters),
                  child: Text(l.bookFilterClear),
                ),
              ),
            ],
          );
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
    final active =
        (filter != PlacesFilter.all ? 1 : 0) +
        (visit != VisitFilter.all ? 1 : 0);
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
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (q.isNotEmpty)
              IconButton(
                tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => setState(_search.clear),
              ),
            if (inFamily || (anyVisited && _kind != SavedKind.recipes))
              Padding(
                padding: const EdgeInsets.only(left: spaceXs),
                child: InputChip(
                  key: const ValueKey('saved-filter-more'),
                  avatar: const Icon(Icons.tune, size: 18),
                  tooltip: l.bookFilter,
                  labelPadding: active == 0 ? EdgeInsets.zero : null,
                  label: active == 0
                      ? const SizedBox.shrink()
                      : Text('$active'),
                  selected: active > 0,
                  showCheckmark: false,
                  onPressed: () => _openFilters(
                    inFamily: inFamily,
                    visits: anyVisited,
                    been: beenCount,
                    toTry: places.places.length - beenCount,
                  ),
                  onDeleted: active == 0 ? null : () => setState(_clearFilters),
                  deleteButtonTooltipMessage: l.bookFilterClear,
                ),
              ),
          ],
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
      Padding(
        padding: const EdgeInsets.only(left: notebookGutter + 2, right: spaceS),
        child: ContentTabs<SavedKind>(
          key: const ValueKey('saved-kind-filters'),
          keyPrefix: 'saved-filter',
          selected: _kind,
          items: [
            (SavedKind.all, l.savedFilterAll),
            (SavedKind.recipes, l.savedFilterRecipes),
            (SavedKind.places, l.savedFilterPlaces),
          ],
          onChanged: (kind) => setState(() {
            _kind = kind;
            if (kind == SavedKind.recipes) _visit = VisitFilter.all;
          }),
        ),
      ),
    ];
    final shared = context.watch<RecentShares>();
    // Shares the server is still reading, or could not read (last 24 h), above the saved places.
    final folded = shared.reading.length > 1 && !_readingOpen;
    final inbox = [
      if (folded)
        _ReadingSummary(
          count: shared.reading.length,
          onTap: () => setState(() => _readingOpen = true),
        )
      else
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
        for (final r in bookRecipes)
          RecipeTile(recipe: r, onOpen: widget.onOpen),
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
      lines = [
        const SizedBox(height: spaceM),
        FeedEmpty(
          key: const ValueKey('saved-empty'),
          icon: Icons.bookmark_border,
          title: l.feedEmptyTitle,
          body: widget.savedOnly ? l.savedEmpty : l.homeEmpty,
          primary: (
            Icons.ios_share_rounded,
            l.feedEmptyShare,
            () => showAddSheet(context),
          ),
          secondary: (
            Icons.map_outlined,
            l.feedEmptyMap,
            () => context.push('/map'),
          ),
        ),
      ];
    } else {
      // One list, newest first: a shop icon = a place, a book icon = a recipe.
      final items = <(DateTime, Widget)>[
        for (final p in list)
          (
            p.createdAt,
            FreshHighlight(
              key: ValueKey('place-${p.id}'),
              fresh: shared.isFresh(p.restaurant.id),
              child: PlaceTile(place: p, onOpen: widget.onOpen),
            ),
          ),
        for (final r in bookRecipes)
          (
            r.createdAt,
            FreshHighlight(
              key: ValueKey('recipe-${r.id}'),
              fresh: shared.isFresh(r.id),
              child: RecipeTile(recipe: r, onOpen: widget.onOpen),
            ),
          ),
      ]..sort((a, b) => b.$1.compareTo(a.$1));
      lines = [
        // The list from before stays; this says it may be old.
        if (_kind != SavedKind.recipes && places.error != null)
          NotebookRow(
            key: const ValueKey('saved-refresh-failed'),
            mark: Icon(Icons.cloud_off, size: 18, color: nb.margin),
            onTap: () {
              places.load();
              if (recipes.error != null) recipes.load();
            },
            child: Text(
              l.shoppingRefreshFailed,
              style: TextStyle(color: nb.inkSoft),
            ),
          )
        else if (_kind != SavedKind.places && recipes.error != null)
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
        title: NotebookTitle(l.savedTitle, highlight: true),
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
  const PlaceTile({super.key, required this.place, this.onOpen});
  final ValueChanged<Widget>? onOpen;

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
        color: pinned ? nb.pandan : nb.kunyitInk,
      ),
      onTap: onOpen != null
          ? () => onOpen!(
              PlaceDetailPage(key: ValueKey('place-${place.id}'), id: place.id),
            )
          : () => context.push(
              '/places/${place.id}',
              extra: placePhoto(place) == null
                  ? null
                  : const PlacePhotoFlight(),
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
  const RecipeTile({super.key, required this.recipe, this.onOpen});
  final ValueChanged<Widget>? onOpen;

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
      onTap: () {
        final preview = RecipePreview(
          name: recipe.name,
          cover: recipe.cover,
          shareId: recipe.shareId,
        );
        if (onOpen != null) {
          onOpen!(
            RecipeDetailPage(
              key: ValueKey('recipe-${recipe.id}'),
              id: recipe.id,
              preview: preview,
            ),
          );
        } else {
          context.push('/recipes/${recipe.id}', extra: preview);
        }
      },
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
/// Several posts still being read, as one line: how many, and a tap shows each one.
class _ReadingSummary extends StatelessWidget {
  const _ReadingSummary({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    return InkWell(
      key: const ValueKey('reading-summary'),
      onTap: onTap,
      child: NotebookRow(
        mark: Icon(Icons.auto_stories_outlined, size: 20, color: nb.pandan),
        trailing: Icon(Icons.expand_more, color: nb.inkSoft),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  l.shareReadingMany(count),
                  style: nb.hand.copyWith(fontSize: 22, color: nb.ink),
                ),
              ),
              Text(
                l.shareReadingShowEach,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: nb.inkSoft),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
