import 'dart:async';

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/ads/ads.dart';
import '../../../../core/constants/image_constant.dart';
import '../../../../core/network/update_gate.dart';
import '../../../../core/widgets/system_pages.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/cover_app_bar.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/content_tabs.dart';
import '../../../../core/widgets/notebook.dart';
import '../../../../core/widgets/saved_button.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../places/domain/market.dart';
import '../../../places/domain/nearby_branch.dart';
import '../../../places/domain/nearby_math.dart';
import '../../../places/domain/rating.dart';
import '../../../shares/presentation/widgets/share_image.dart';
import '../../../recipes/presentation/pages/pantry_page.dart';
import '../add_sheet.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../notifications/presentation/widgets/inbox_bell.dart';
import '../widgets/feed_ad.dart';
import '../widgets/feed_card.dart';
import '../widgets/feed_empty.dart';
import '../../../places/presentation/location.dart';
import '../../../places/presentation/pages/place_detail_page.dart'
    show PlacePhotoFlight;
import '../../../places/presentation/place_photo_tag.dart';
import '../../../places/presentation/places_controller.dart';
import '../../../places/presentation/widgets/markets_card.dart';
import '../../../places/presentation/widgets/nearby_sheet.dart';
import '../../../recipes/domain/recipe.dart';
import '../../../recipes/presentation/pages/recipe_detail_page.dart';
import '../../../recipes/presentation/recipes_controller.dart';
import '../../../places/presentation/widgets/visibility_choice.dart';

enum FeedKind { all, recipes, restaurants }

/// Where the phone is; null = location refused or unavailable. [ask] false: never shows the permission dialog.
typedef Locate = Future<({double lat, double lng})?> Function({
  required bool ask,
});

Future<({double lat, double lng})?> _phone({required bool ask}) async {
  final p = await currentPosition(
    timeLimit: const Duration(seconds: 10),
    ask: ask,
  );
  return p == null ? null : (lat: p.latitude, lng: p.longitude);
}

/// The Home tab: one grid of cards, like a marketplace. Recipes (community, then catalogue dishes) load a page at a
/// time as you scroll; every 4th card is a restaurant near the phone (GET /places/nearby, nearest first) with a
/// "Near me" tag and its distance. One search box with suggestions; filters for kind, "says halal" and cuisine.
/// Restaurants are filtered on the phone (the nearby list is at most 100), recipes on the server.
class FeedPage extends StatefulWidget {
  const FeedPage({
    super.key,
    this.locate = _phone,
    this.toTop,
    this.openMap,
    this.now = DateTime.now,
  });

  /// Changes when Home's tab is tapped again: back to the top.
  final ValueListenable<int>? toTop;

  /// The Home shell's Map tab. Standalone previews can still use the /map route.
  final VoidCallback? openMap;

  final Locate locate;

  /// The clock; tests move it.
  final DateTime Function() now;

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  static const _nearbyKm = 5.0; // as the map
  static const _every = 4; // a restaurant in every 4th slot
  static const _gap = spaceS; // between cards, both ways

  final _search = SearchController();
  final _scroll = ScrollController();
  String _query = '';
  FeedKind _kind = FeedKind.all;
  bool _halal = false;
  String? _cuisine;

  /// Ad slots whose ad did not load: left out until a refresh.
  final _deadAds = <int>{};

  bool? _located; // null = asking
  List<NearbyBranch> _nearby = const [];
  List<Market> _markets = const [];

  // Recipes: community pages first, then catalogue pages.
  List<Recipe> _community = const [];
  List<Dish> _dishes = const [];
  String? _cursor;
  bool _inDishes = false;
  bool _done = false;
  bool _busy = false;
  bool _failed = false; // the first page
  bool _nextFailed = false; // a page after it: said at the end of the cards
  bool _nearbyFailed = false;
  int _generation = 0;

  /// After a restart (refresh, new search) the cards on screen are the old ones: they stay until the new first
  /// page replaces them, so a refresh never blanks the grid.
  bool _stale = false;

  /// The restaurants left over after the last recipe are on screen. Not [_done]: a refresh fetches again, and they
  /// stay until its cards replace the old ones.
  bool _rest = false;

  /// Where and when the restaurant cards were asked for.
  ({double lat, double lng})? _at;
  DateTime? _askedAt;
  late final AppLifecycleListener _life;

  /// The nearby request is out: restaurants are coming, so "nothing here" would be early.
  bool _nearbyBusy = false;

  late final _edited = context.read<RecipesController>().edited;
  late final _removed = context.read<RecipesController>().removed;
  late final _placesChanged = context.read<PlacesController>().changes;

  @override
  void initState() {
    super.initState();
    widget.toTop?.addListener(_toTop);
    _life = AppLifecycleListener(onResume: _followPhone);
    Ads.ready.addListener(_adsReady);
    _edited.addListener(_patch);
    _removed.addListener(_drop);
    // A place edited, pinned, saved or rated anywhere: the restaurant cards fetch theirs again (kept on screen meanwhile).
    _placesChanged.addListener(_loadNearby);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  /// A recipe or dish edited from its page: its card takes the new name and photo, in place (no reload, no jump).
  void _patch() {
    final d = _edited.value;
    if (d == null || !mounted) return;
    setState(() {
      _community = [for (final r in _community) r.id == d.id ? r.edited(d) : r];
      _dishes = [for (final x in _dishes) x.id == d.id ? x.edited(d) : x];
    });
  }

  void _drop() {
    final id = _removed.value;
    if (id == null || !mounted) return;
    setState(() {
      _community = [
        for (final r in _community)
          if (r.id != id) r,
      ];
      _dishes = [
        for (final x in _dishes)
          if (x.id != id) x,
      ];
    });
  }

  @override
  void dispose() {
    _life.dispose();
    Ads.ready.removeListener(_adsReady);
    _edited.removeListener(_patch);
    _removed.removeListener(_drop);
    _placesChanged.removeListener(_loadNearby);
    _search.dispose();
    widget.toTop?.removeListener(_toTop);
    _scroll.dispose();
    super.dispose();
  }

  void _adsReady() => setState(() {});

  void _toTop() {
    if (!_scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) return _scroll.jumpTo(0);
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _refresh() {
    setState(_deadAds.clear);
    return Future.wait([_loadNearby(), _restart()]);
  }

  /// The "location is off" row: only this tap asks for permission (at first open the notification dialog already does).
  /// Still nothing = why, with the phone's settings when they are the way out.
  Future<void> _askLocation() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _located = null);
    await _loadNearby(ask: true);
    if (mounted && _located == false) await showLocationIssue(messenger, l);
  }

  /// Back in the app somewhere else: the "Near me" cards follow. Quiet, at most every 2 minutes, and only a move of
  /// half a kilometre asks the server again.
  Future<void> _followPhone() async {
    final asked = _askedAt;
    if (asked == null ||
        widget.now().difference(asked) < const Duration(minutes: 2)) {
      return;
    }
    _askedAt = widget.now();
    final here = await widget.locate(ask: false);
    if (!mounted || here == null) return; // no fix now: the cards stay
    final at = _at;
    if (at != null && distanceKm(at.lat, at.lng, here.lat, here.lng) < .5) {
      return;
    }
    await _loadNearbyAt(here);
  }

  Future<void> _loadNearby({bool ask = false}) async {
    _askedAt = widget.now();
    final here = await widget.locate(ask: ask);
    if (!mounted) return;
    if (here == null) return setState(() => _located = false);
    await _loadNearbyAt(here);
  }

  Future<void> _loadNearbyAt(({double lat, double lng}) here) async {
    unawaited(_loadMarkets(here));
    setState(() {
      _located = true;
      _nearbyBusy = true;
      _nearbyFailed = false;
    });
    try {
      final rows = await context.read<PlacesController>().nearby(
        here.lat,
        here.lng,
        _nearbyKm,
      );
      if (mounted) {
        _at = here;
        setState(
          () =>
              _nearby = [...rows]
                ..sort((a, b) => a.distanceM.compareTo(b.distanceM)),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _nearbyFailed = true);
    } finally {
      if (mounted) setState(() => _nearbyBusy = false);
    }
  }

  /// Pasar within 10 km, for the Home card. A failure just shows no card.
  Future<void> _loadMarkets(({double lat, double lng}) here) async {
    try {
      final rows = await context.read<PlacesController>().markets(
        here.lat,
        here.lng,
        10,
      );
      if (mounted) setState(() => _markets = rows);
    } catch (_) {}
  }

  /// From the first page, for the current query.
  Future<void> _restart() {
    _generation++;
    setState(() {
      _stale = true;
      _cursor = null;
      _inDishes = false;
      _done = false;
      _busy = false;
      _failed = false;
      _nextFailed = false;
    });
    return _more();
  }

  /// The next page: community until its last, then the catalogue.
  Future<void> _more() async {
    if (_busy || _done) return;
    final recipes = context.read<RecipesController>();
    final generation = _generation;
    setState(() => _busy = true);
    try {
      final q = _query.isEmpty ? null : _query;
      if (!_inDishes) {
        final page = await recipes.community(query: q, cursor: _cursor);
        if (generation != _generation || !mounted) return;
        // The whole feed was on screen and the catalogue is next: its first page comes in with this one, so the cards
        // after the recipes don't drop out in between.
        ({List<Dish> dishes, String? next})? first;
        var failed = false;
        if (_rest && page.next == null) {
          try {
            first = await recipes.dishes(query: q);
          } catch (_) {
            failed = true;
          }
          if (generation != _generation || !mounted) return;
        }
        setState(() {
          if (_stale) _dishes = first?.dishes ?? const [];
          _community = [if (!_stale) ..._community, ...page.recipes];
          _stale = false;
          _cursor = page.next ?? first?.next;
          _inDishes = page.next == null;
          _done = first != null && first.next == null;
          _rest = _done || failed;
          _nextFailed = failed;
        });
      } else {
        final page = await recipes.dishes(query: q, cursor: _cursor);
        if (generation != _generation || !mounted) return;
        setState(() {
          _dishes = [..._dishes, ...page.dishes];
          _cursor = page.next;
          _rest = _done = page.next == null;
        });
      }
    } catch (_) {
      if (generation == _generation && mounted) {
        setState(() {
          _cursor == null && !_inDishes ? _failed = true : _nextFailed = true;
          _stale = false; // the old cards stay; the failure note says why they did not change
        });
      }
      return;
    } finally {
      if (generation == _generation && mounted) setState(() => _busy = false);
    }
    _fill();
  }

  /// A short page leaves the screen unfilled, so no scroll asks for more: ask now.
  void _fill() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _scroll.hasClients) _nearEnd(_scroll.position);
  });

  /// Near the end of the cards: the next recipes. Not under Restaurants, which shows none (every page would be
  /// fetched, unseen), and not after a failure: a tap tries again.
  void _nearEnd(ScrollMetrics m) {
    if (_kind != FeedKind.restaurants &&
        !_failed &&
        !_nextFailed &&
        m.extentAfter < 800) {
      _more();
    }
  }

  void _submit(String text) {
    if (_search.isOpen) _search.closeView(text);
    if (text.trim() == _query) return;
    setState(() => _query = text.trim());
    _restart();
  }

  bool _matches(NearbyBranch p, String q) =>
      p.name.toLowerCase().contains(q) ||
      (p.label?.toLowerCase().contains(q) ?? false);

  List<NearbyBranch> get _restaurants {
    final q = _query.toLowerCase();
    return [
      for (final p in _nearby)
        if ((q.isEmpty || _matches(p, q)) &&
            (!_halal || p.halalClaim == 'says_halal' || p.jakimHalal) &&
            (_cuisine == null || p.cuisine?.trim() == _cuisine))
          p,
    ];
  }

  void _open(NearbyBranch place) {
    if (place.saved && place.savedPlaceId != null) {
      context.push(
        '/places/${place.savedPlaceId}',
        extra: place.cover == null ? null : const PlacePhotoFlight(),
      );
      return;
    }
    final places = context.read<PlacesController>();
    showBaseSheet<void>(
      context,
      builder: (_) => NearbySheet(
        place: place,
        onEdited: _loadNearby,
        onSave: () async {
          await saveAsMine(
            context,
            (a) => places.saveBranch(place.branchId, anonymous: a),
          );
          await _loadNearby();
        },
      ),
    );
  }

  /// Suggestions as you type: nearby restaurants (on the phone), then recipes and dishes (one small server page
  /// each, after a pause in typing), then "Search 'text'".
  Future<Iterable<Widget>> _suggest(
    BuildContext context,
    SearchController c,
  ) async {
    final l = AppLocalizations.of(context);
    final text = c.text.trim();
    final q = text.toLowerCase();
    final recipes = context.read<RecipesController>();
    final tiles = <Widget>[
      if (q.isNotEmpty)
        for (final p in _nearby.where((p) => _matches(p, q)).take(3))
          ListTile(
            leading: const Icon(Icons.storefront),
            title: Text(p.name),
            subtitle: Text(distanceText(p.distanceM)),
            onTap: () {
              c.closeView(c.text);
              _open(p);
            },
          ),
    ];
    if (text.length >= 2) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (c.text.trim() != text) {
        return tiles; // typed on: the newer call answers
      }
      try {
        final (community, dishes) = await (
          recipes.community(query: text, limit: 5),
          recipes.dishes(query: text, limit: 5),
        ).wait;
        for (final (id, name, icon) in [
          for (final r in community.recipes) (r.id, r.name, Icons.menu_book),
          for (final d in dishes.dishes) (d.id, d.name, Icons.restaurant_menu),
        ]) {
          tiles.add(
            ListTile(
              leading: Icon(icon),
              title: Text(name),
              onTap: () {
                c.closeView(c.text);
                if (mounted) this.context.push('/recipes/$id');
              },
            ),
          );
        }
      } catch (_) {} // suggestions are a help; the search itself still works
    }
    if (text.isNotEmpty) {
      tiles.add(
        ListTile(
          key: const ValueKey('feed-search-for'),
          leading: const Icon(Icons.search),
          title: Text(l.feedSearchFor(text)),
          onTap: () => _submit(text),
        ),
      );
    }
    return tiles;
  }

  bool get _filtered => _kind != FeedKind.all || _halal || _cuisine != null;

  /// Nothing to show: why, and the one thing to do about it. A search that found nothing, filters that hide
  /// everything, or (nothing at all yet) how the feed fills up.
  Widget _empty(BuildContext context, AppLocalizations l) {
    if (_query.isNotEmpty) {
      return FeedEmpty(
        key: const ValueKey('feed-empty-search'),
        icon: Icons.search_off_rounded,
        title: l.feedEmptySearchTitle(_query),
        body: l.feedEmptySearchBody,
        primary: (
          Icons.close_rounded,
          l.feedClearSearch,
          () {
            _search.clear();
            _submit('');
          },
        ),
      );
    }
    if (_filtered) {
      return FeedEmpty(
        key: const ValueKey('feed-empty-filters'),
        icon: Icons.filter_alt_off_outlined,
        title: l.feedEmptyFilterTitle,
        body: l.feedEmptyFilterBody,
        primary: (
          Icons.filter_alt_off_outlined,
          l.feedClearFilters,
          () => setState(() {
            _kind = FeedKind.all;
            _halal = false;
            _cuisine = null;
            _fill();
          }),
        ),
      );
    }
    return FeedEmpty(
      key: const ValueKey('feed-empty'),
      drawing: ImageConstant.recipePlaceholder,
      title: l.feedEmptyTitle,
      body: l.feedEmptyBody,
      primary: (
        Icons.ios_share_rounded,
        l.feedEmptyShare,
        () => showAddSheet(context),
      ),
      secondary: (
        Icons.map_outlined,
        l.feedEmptyMap,
        widget.openMap ?? () => context.push('/map'),
      ),
    );
  }

  /// Says halal and one cuisine (or any). The sheet stays open, so both can be set; the feed behind follows.
  void _pickCuisine(List<String> cuisines) {
    final l = AppLocalizations.of(context);
    showBaseSheet<void>(
      context,
      builder: (_) => StatefulBuilder(
        builder: (sheet, setSheet) {
          void pick(VoidCallback change) {
            setState(change);
            setSheet(() {});
          }

          Widget option(String? c, String label) => ListTile(
            key: ValueKey('feed-cuisine-${c ?? 'any'}'),
            title: Text(label),
            selected: _cuisine == c,
            trailing: _cuisine == c ? const Icon(Icons.check) : null,
            onTap: () => pick(() => _cuisine = c),
          );
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(spaceM, 0, spaceM, spaceS),
                  child: Text(
                    l.bookFilter,
                    style: Theme.of(sheet).textTheme.titleMedium,
                  ),
                ),
                CheckboxListTile(
                  key: const ValueKey('feed-halal'),
                  title: Text(l.feedSaysHalal),
                  value: _halal,
                  onChanged: (on) => pick(() => _halal = on ?? false),
                ),
                // Always there, off when nothing is set: the rows below never jump under the finger.
                TextButton(
                  onPressed: _halal || _cuisine != null
                      ? () => pick(() {
                          _halal = false;
                          _cuisine = null;
                        })
                      : null,
                  child: Text(l.bookFilterClear),
                ),
                if (cuisines.isNotEmpty || _cuisine != null) ...[
                  Padding(
                    padding: const EdgeInsets.all(spaceM),
                    child: Text(l.feedCuisine),
                  ),
                  option(null, l.feedAnyCuisine),
                ],
                for (final c in cuisines) option(c, c),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final compact =
        width < 360 || MediaQuery.textScalerOf(context).scale(14) > 21;
    final columns = compact ? 1 : _columns(width);
    final cardHeight = FeedCard.heightFor(
      (width - 32 - _gap * (columns - 1)) / columns,
      MediaQuery.textScalerOf(context),
    );
    final cuisines = {
      for (final p in _nearby)
        if (p.cuisine?.trim() case final c? when c.isNotEmpty) c,
    }.toList()..sort();
    final filterCount = (_halal ? 1 : 0) + (_cuisine != null ? 1 : 0);
    final showRestaurants = _kind != FeedKind.recipes;
    final showRecipes = _kind != FeedKind.restaurants;

    // One flight per place: two branches of a saved place near you would share its photo's Hero tag (an assert).
    final flies = <String, String>{
      for (final p in _nearby.reversed) // nearest last: it wins
        if (p.saved && p.savedPlaceId != null) p.savedPlaceId!: p.branchId,
    };

    Widget place(NearbyBranch p) => FeedCard(
      key: ValueKey('feed-place-${p.branchId}'),
      kind: l.feedKindRestaurant,
      title: p.name,
      subtitle: p.cuisine?.trim() ?? p.label,
      facts: [
        if (p.rating case RatingSummary(:final average?, :final count)
            when count > 0)
          FeedFact(
            Icons.star_rounded,
            '${average.toStringAsFixed(1)} ($count)',
            strong: true,
          ),
        // This outlet in JAKIM's directory, not expired: the only "certified" we show (places/jakim.ts).
        if (p.jakimHalal)
          FeedFact(Icons.verified_outlined, l.feedJakimHalal, strong: true)
        // A quoted claim from the post, never "certified": the words stay "Says halal".
        else if (p.halalClaim == 'says_halal')
          FeedFact(Icons.format_quote_rounded, l.feedSaysHalal, strong: true),
      ],
      tag: '${l.feedNearMe} · ${distanceText(p.distanceM)}',
      tagIcon: Icons.near_me,
      icon: Icons.storefront_outlined,
      photo: switch (p.cover) {
        final cover? => (ph) {
          final photo = ShareFill(id: cover, placeId: p.placeId, fallback: ph);
          // A saved place opens its page: the photo flies into the header there. Not saved = a sheet, no flight.
          return switch (p.savedPlaceId) {
            final id? when p.saved && flies[id] == p.branchId => Hero(
              tag: placePhotoTag(id),
              createRectTween: CoverAppBar.flight,
              flightShuttleBuilder: CoverAppBar.cardShuttle,
              child: photo,
            ),
            _ => photo,
          };
        },
        null => null,
      },
      onTap: () => _open(p),
    );
    final spotlight = !_filtered && _query.isEmpty;
    Widget recipe(Recipe r) {
      final featured =
          spotlight &&
          identical(r, _community.firstOrNull) &&
          (r.cover != null || r.shareId != null);
      return FeedCard(
        featured: featured,
        key: ValueKey('feed-recipe-${r.id}'),
        kind: l.feedKindRecipe,
        title: r.name,
        subtitle: switch (r.owner) {
          RecipeOwner(:final name?, isMe: false) => l.recipeBy(name),
          _ => null,
        },
        facts: [
          if (r.ingredientCount > 0)
            FeedFact(
              Icons.format_list_bulleted,
              l.recipeIngredientCount(r.ingredientCount),
            ),
          if (featured && r.stepCount > 0)
            FeedFact(Icons.list_alt, l.recipeStepCount(r.stepCount)),
        ],
        icon: Icons.menu_book_outlined,
        drawing: ImageConstant.recipePlaceholder,
        photo: _heroPhoto(r.id, cover: r.cover, shareId: r.shareId),
        onTap: () => context.push(
          '/recipes/${r.id}',
          extra: RecipePreview(
            name: r.name,
            cover: r.cover,
            shareId: r.shareId,
          ),
        ),
      );
    }

    Widget dish(Dish d) => FeedCard(
      featured:
          spotlight &&
          _community.isEmpty &&
          identical(d, _dishes.firstOrNull) &&
          d.cover != null,
      key: ValueKey('feed-dish-${d.id}'),
      kind: l.feedKindDish,
      title: d.name,
      subtitle: d.category,
      facts: [
        if (d.ingredientCount > 0)
          FeedFact(
            Icons.format_list_bulleted,
            l.recipeIngredientCount(d.ingredientCount),
          ),
      ],
      icon: Icons.restaurant_menu,
      drawing: ImageConstant.recipePlaceholder,
      photo: _heroPhoto(d.id, cover: d.cover),
      onTap: () => context.push(
        '/recipes/${d.id}',
        extra: RecipePreview(name: d.name, cover: d.cover),
      ),
    );

    final restaurants = showRestaurants ? _restaurants : const <NearbyBranch>[];
    // Filters and a search narrow the feed: the card would not be what was asked for.
    final pasar =
        showRestaurants && _query.isEmpty && !_halal && _cuisine == null
        ? marketsOnToday(_markets, malaysiaNow()).take(3).toList()
        : const <({Market market, MarketToday today})>[];
    final stream = showRecipes
        ? [..._community.map(recipe), ..._dishes.map(dish)]
        : const <Widget>[];
    final cards = <Widget>[];
    var next = 0;
    for (final card in stream) {
      if (cards.length % _every == _every - 1 && next < restaurants.length) {
        cards.add(place(restaurants[next++]));
      }
      cards.add(card);
    }
    // Recipes all shown (or not wanted): the rest of the restaurants follow.
    if (_rest || !showRecipes) {
      cards.addAll(restaurants.skip(next).map(place));
    }
    // Ads among the cards. Not for the owner in release (their use is not ad traffic); debug builds show the owner
    // the test ads, so the card can be checked.
    final ads =
        Ads.ready.value &&
        !(kReleaseMode &&
            (context.read<AuthController?>()?.user?.isOwner ?? false));
    final shown = ads
        ? withAds<Widget>(
            cards,
            (slot) => FeedAd(
              key: ValueKey('feed-ad-$slot'),
              onFailed: () => setState(() => _deadAds.add(slot)),
            ),
            skip: _deadAds,
          )
        : cards;
    // Still coming: a recipe page out, or more pages to fetch while the grid is empty (they chain on their own),
    // restaurants being asked for, or location not answered yet. Until then, no empty state.
    final failed =
        _failed ||
        _nearbyFailed ||
        (showRecipes && _nextFailed && cards.isEmpty);
    final loading =
        (showRecipes && (_busy || (cards.isEmpty && !_done && !failed))) ||
        (showRestaurants && _nearbyBusy) ||
        _located == null;

    // First load: cards' shapes in their place; more pages: the spinner below.
    final tiles = cards.isEmpty && loading && !failed
        ? [
            for (var i = 0; i < columns * 3; i++)
              FeedCardSkeleton(
                key: ValueKey('feed-skeleton-$i'),
                wide: (i ~/ columns + i).isEven,
              ),
          ]
        : shown;
    final featured =
        tiles.firstOrNull is FeedCard && (tiles.first as FeedCard).featured;
    // Reserve at least two columns for the lead photo on a wide screen.
    final beside = featured && columns >= 3
        ? math.min(tiles.length - 1, columns ~/ 2)
        : 0;
    final firstCount = featured ? 1 + beside : columns;
    // A fixed height for the card's width, so every row lines up whatever the text.
    Widget grid(List<Widget> children) => SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: compact
          ? SliverList.list(
              children: [
                for (final (index, child) in children.indexed) ...[
                  if (index > 0) const SizedBox(height: _gap),
                  if (child is FeedCard)
                    child
                  else
                    SizedBox(height: cardHeight, child: child),
                ],
              ],
            )
          : SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: _gap,
                crossAxisSpacing: _gap,
                mainAxisExtent: cardHeight,
              ),
              delegate: SliverChildListDelegate(children),
            ),
    );

    Widget note(String label, {VoidCallback? onTap, IconData? icon}) =>
        SliverToBoxAdapter(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: icon == null ? null : Icon(icon, color: nb.margin),
            title: Text(label, style: TextStyle(color: nb.inkSoft)),
            onTap: onTap,
          ),
        );

    return Scaffold(
      backgroundColor: nb.paper,
      appBar: AppBar(
        toolbarHeight: 76,
        backgroundColor: nb.paper,
        title: NotebookTitle(l.navHome, highlight: true),
        actions: [
          // A narrow phone: the icon alone, so the title keeps its room beside the bell, basket and bookmark.
          if (context.watch<UpdateGate>().available)
            if (width < 400)
              IconButton(
                key: const ValueKey('update-chip'),
                tooltip: l.updateAvailable,
                color: nb.pandan,
                icon: const Icon(Icons.system_update_alt),
                onPressed: () => updateApp(context),
              )
            else
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: ActionChip(
                  key: const ValueKey('update-chip'),
                  avatar: const Icon(Icons.system_update_alt, size: 18),
                  label: Text(l.updateAvailable),
                  onPressed: () => updateApp(context),
                ),
              ),
          const InboxBell(),
          IconButton(
            key: const ValueKey('feed-shopping'),
            tooltip: l.shoppingTitle,
            icon: const Icon(Icons.shopping_basket_outlined),
            onPressed: () => context.push('/shopping'),
          ),
          const SavedButton(key: ValueKey('feed-saved')),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            _nearEnd(n.metrics);
            return false;
          },
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Semantics(
                    button: true,
                    child: SearchAnchor(
                      searchController: _search,
                      viewHintText: l.feedSearchHint,
                      viewOnSubmitted: _submit,
                      suggestionsBuilder: _suggest,
                      // SearchAnchor handles the tap. Only its open view needs an editable field.
                      builder: (context, c) => Material(
                        key: const ValueKey('feed-search'),
                        color: nb.ink.withValues(alpha: 0.035),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(spaceM),
                          side: BorderSide(color: nb.edge),
                        ),
                        child: InkWell(
                          // SearchAnchor exposes the action. Keep keyboard activation and focus feedback here.
                          excludeFromSemantics: true,
                          onTap: c.openView,
                          borderRadius: BorderRadius.circular(spaceM),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: kToolbarHeight,
                            ),
                            child: Row(
                              children: [
                                const SizedBox(
                                  width: kMinInteractiveDimension,
                                  child: Icon(Icons.search),
                                ),
                                Expanded(
                                  child: Text(
                                    _query.isEmpty ? l.feedSearchHint : _query,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodyLarge
                                        ?.copyWith(
                                          color: _query.isEmpty
                                              ? nb.inkSoft
                                              : nb.ink,
                                        ),
                                  ),
                                ),
                                if (showRestaurants)
                                  IconButton(
                                    key: const ValueKey('feed-cuisine'),
                                    tooltip: l.bookFilter,
                                    icon: Badge.count(
                                      count: filterCount,
                                      isLabelVisible: filterCount > 0,
                                      child: const Icon(Icons.tune),
                                    ),
                                    onPressed: () => _pickCuisine(cuisines),
                                  ),
                                if (_query.isNotEmpty)
                                  IconButton(
                                    tooltip: MaterialLocalizations.of(context)
                                        .deleteButtonTooltip,
                                    icon: const Icon(Icons.close),
                                    onPressed: () {
                                      c.clear();
                                      _submit('');
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(spaceS, 0, spaceM, spaceS),
                  child: ContentTabs<FeedKind>(
                    keyPrefix: 'feed-kind',
                    selected: _kind,
                    items: [
                      (FeedKind.all, l.feedAll),
                      (FeedKind.recipes, l.navRecipes),
                      (FeedKind.restaurants, l.feedRestaurants),
                    ],
                    onChanged: (kind) {
                      setState(() => _kind = kind);
                      _fill();
                    },
                  ),
                ),
              ),
              if (failed)
                note(
                  l.recipesLoadFailed2,
                  onTap: _refresh,
                  icon: Icons.cloud_off,
                ),
              if (showRestaurants && _located == false)
                note(
                  l.feedLocationOff,
                  onTap: _askLocation,
                  icon: Icons.location_off_outlined,
                ),
              if (cards.isEmpty && !loading && !failed)
                SliverToBoxAdapter(child: _empty(context, l)),
              // The first row of photos straight under the search; Pasar and What can I cook? after it.
              if (featured)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: spaceM),
                    child: beside == 0
                        ? tiles.first
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: _gap,
                            children: [
                              Expanded(child: tiles.first),
                              for (final tile in tiles.skip(1).take(beside))
                                SizedBox(
                                  width:
                                      (width -
                                          2 * spaceM -
                                          _gap * (columns - 1)) /
                                      columns,
                                  height: cardHeight,
                                  child: tile,
                                ),
                            ],
                          ),
                  ),
                )
              else
                grid(tiles.take(firstCount).toList()),
              if (pasar.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, _gap, 16, 0),
                    child: MarketsCard(
                      items: pasar,
                      onTap: (m) => context.push(
                        '/map?lat=${m.lat}&lng=${m.lng}&market=${m.branchId}',
                      ),
                    ),
                  ),
                ),
              // "What can I cook?" says what it is, not just a kitchen icon: a card among the recipes.
              if (showRecipes)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, _gap, 16, 0),
                    child: _PantryCard(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const PantryPage()),
                      ),
                    ),
                  ),
                ),
              if (tiles.length > firstCount)
                SliverPadding(
                  padding: const EdgeInsets.only(top: _gap),
                  sliver: grid(tiles.skip(firstCount).toList()),
                ),
              if (showRecipes && _nextFailed && cards.isNotEmpty)
                note(
                  l.recipesLoadFailed2,
                  onTap: () {
                    setState(() => _nextFailed = false);
                    _more();
                  },
                  icon: Icons.cloud_off,
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(bottom: navRoom(context) - 24),
                  child: loading && cards.isNotEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(
                            child: CircularProgressIndicator.adaptive(),
                          ),
                        )
                      : const SizedBox(height: 24),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Home's way into "What can I cook?": the kitchen icon, the name, one line on what it does, a chevron.
class _PantryCard extends StatelessWidget {
  const _PantryCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    return Material(
      key: const ValueKey('feed-pantry'),
      color: nb.mist,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: nb.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: nb.paper,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.kitchen_outlined, color: nb.pandanDeep),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.pantryTitle,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l.pantryPromo,
                      style: text.bodySmall?.copyWith(color: nb.inkSoft),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: nb.inkSoft),
            ],
          ),
        ),
      ),
    );
  }
}

/// Columns for a width: 2 on a phone, one more per ~220 dp after that.
int _columns(double width) =>
    math.max(2, (width - 2 * spaceM) ~/ feedCardMinWidth);

/// A recipe card's photo, tagged to fly into its page's header (CoverAppBar); null = no photo (the drawing shows).
Widget Function(Widget)? _heroPhoto(
  String id, {
  String? cover,
  String? shareId,
}) {
  if (cover == null && shareId == null) return null;
  return (placeholder) => Hero(
    tag: recipePhotoTag(id),
    createRectTween: CoverAppBar.flight,
    flightShuttleBuilder: CoverAppBar.cardShuttle,
    child: recipePhoto(
      id,
      cover: cover,
      shareId: shareId,
      fallback: placeholder,
    )!,
  );
}
