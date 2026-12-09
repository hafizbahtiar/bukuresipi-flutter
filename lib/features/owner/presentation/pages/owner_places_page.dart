import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/load_view.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/notebook.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../auth/presentation/auth_text.dart';
import '../../../shares/presentation/widgets/share_image.dart';
import '../../domain/owner.dart';
import '../../domain/owner_repository.dart';

/// Owner > Places: every branch (50 a page), searchable and filtered; a row opens the branch.
class OwnerPlaceListPage extends StatefulWidget {
  const OwnerPlaceListPage({super.key});

  @override
  State<OwnerPlaceListPage> createState() => _OwnerPlaceListPageState();
}

class _OwnerPlaceListPageState extends State<OwnerPlaceListPage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  var _filter = OwnerPlaceFilter.all;
  List<OwnerPlace>? _places;
  String? _next;
  Object? _error;
  bool _loading = true;
  bool _loadingMore = false;

  /// Bumped on every reload from page 1, so a slow older answer is dropped.
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String? get _q => _search.text.trim().isEmpty ? null : _search.text.trim();

  Future<void> _load() async {
    final gen = ++_gen;
    setState(() {
      _loading = true;
      _loadingMore = false;
    });
    try {
      final page = await context.read<OwnerRepository>().places(
        q: _q,
        filter: _filter,
      );
      if (mounted && gen == _gen) {
        setState(() {
          _places = page.places;
          _next = page.next;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted && gen == _gen) {
        setState(() {
          _places = null;
          _error = e;
        });
      }
    } finally {
      if (mounted && gen == _gen) setState(() => _loading = false);
    }
  }

  /// A new search or filter starts over from page 1.
  void _restart() {
    setState(() => _places = null);
    _load();
  }

  void _onScroll() {
    if (_scroll.position.extentAfter < 400) _loadMore();
  }

  Future<void> _loadMore() async {
    final cursor = _next;
    if (cursor == null || _loadingMore || _loading) return;
    final gen = _gen;
    setState(() => _loadingMore = true);
    try {
      final page = await context.read<OwnerRepository>().places(
        q: _q,
        filter: _filter,
        cursor: cursor,
      );
      if (mounted && gen == _gen) {
        setState(() {
          _places = [...?_places, ...page.places];
          _next = page.next;
        });
      }
    } catch (e) {
      if (mounted && gen == _gen) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorText(AppLocalizations.of(context), e))),
        );
      }
    } finally {
      if (mounted && gen == _gen) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final places = _places;
    final names = {
      OwnerPlaceFilter.all: l.ownerPlacesFilterAll,
      OwnerPlaceFilter.hidden: l.ownerPlacesFilterHidden,
      OwnerPlaceFilter.handPin: l.ownerPlacesFilterHandPin,
      OwnerPlaceFilter.reported: l.ownerPlacesFilterReported,
      OwnerPlaceFilter.noPin: l.ownerPlacesFilterNoPin,
      OwnerPlaceFilter.closed: l.ownerPlacesFilterClosed,
    };
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        title: NotebookTitle(l.ownerPlaces),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(
            kMinInteractiveDimension * 2 + spaceM,
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(spaceM, 0, spaceM, spaceS),
                child: TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: l.ownerPlacesSearch,
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (_) {
                    _debounce?.cancel();
                    _debounce = Timer(
                      const Duration(milliseconds: 400),
                      _restart,
                    );
                  },
                  onSubmitted: (_) {
                    _debounce?.cancel();
                    _restart();
                  },
                ),
              ),
              SizedBox(
                width: double.infinity,
                height: kMinInteractiveDimension,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: spaceM),
                  child: Row(
                    children: [
                      for (final e in names.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: spaceS),
                          child: ChoiceChip(
                            label: Text(e.value),
                            selected: _filter == e.key,
                            onSelected: (_) {
                              if (_filter == e.key) return;
                              _filter = e.key;
                              _restart();
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: LoadView(
        loading: _loading,
        error: _error,
        onReload: _load,
        child: places == null
            ? null
            : places.isEmpty
            ? ListView(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(spaceL + spaceS),
                    child: Text(
                      l.ownerPlacesEmpty,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              )
            : ListView.builder(
                controller: _scroll,
                // Vertical only: each BaseTile keeps its own spaceM from the edges, in line with the search field.
                padding: const EdgeInsets.symmetric(vertical: spaceS),
                itemCount: places.length + (_loadingMore ? 1 : 0),
                itemBuilder: (_, i) => i == places.length
                    ? const Padding(
                        padding: EdgeInsets.all(spaceM),
                        child: Center(
                          child: CircularProgressIndicator.adaptive(),
                        ),
                      )
                    : _PlaceTile(place: places[i]),
              ),
      ),
    );
  }
}

class _PlaceTile extends StatelessWidget {
  const _PlaceTile({required this.place});

  final OwnerPlace place;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = place;
    return BaseTile(
      title: [p.name, if (p.label?.isNotEmpty ?? false) p.label].join(' · '),
      subtitle: [?p.city, ?p.state].join(', '),
      leading: PlaceThumb(placeId: p.placeId, cover: p.cover),
      muted: p.closed,
      tags: [
        if (p.hidden case final h?)
          TileTag(
            h == OwnerPlaceHidden.handPin
                ? l.ownerPlaceHiddenHandPin
                : l.ownerPlaceHiddenTextOnly,
            tone: TagTone.warn,
          ),
        if (p.closed) TileTag(l.ownerPlaceClosed),
        if (p.openReports > 0)
          TileTag(
            l.ownerReviewReportCount(p.openReports),
            tone: TagTone.danger,
          ),
        if (p.saves > 0) TileTag(l.ownerPlaceSaves(p.saves)),
      ],
      onTap: () => context.push('/owner/places/${p.branchId}'),
    );
  }
}

/// A place's cover as a small square at a row's start; no cover = a shop sign, so every row lines up.
class PlaceThumb extends StatelessWidget {
  const PlaceThumb({super.key, required this.placeId, required this.cover});

  final String placeId;
  final String? cover;

  static const size = 56.0;

  @override
  Widget build(BuildContext context) {
    final nb = Notebook.of(context);
    final none = ColoredBox(
      color: nb.mist,
      child: Icon(Icons.storefront_outlined, color: nb.inkSoft),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(spaceS),
      child: SizedBox.square(
        dimension: size,
        child: switch (cover) {
          final c? => ShareFill(
            key: ValueKey('owner-place-thumb-$c'),
            id: c,
            placeId: placeId,
            fallback: none,
            cacheWidth: 200, // 56 dp at up to ~3.5x
          ),
          null => none,
        },
      ),
    );
  }
}
