import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/base.dart';
import 'owner_place_group_page.dart';
import '../../../../core/widgets/cover_app_bar.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/notebook.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../auth/presentation/auth_text.dart';
import '../../../shares/presentation/widgets/share_image.dart' show SharePhoto;
import '../../domain/owner.dart';
import '../../domain/owner_repository.dart';
import 'owner_place_photo_flight.dart'
    show OwnerPlacePhotoFlight, ownerPlacePhotoTag;

/// Owner > Places: one restaurant per row (50 a page), searchable and filtered; a row opens its branches.
class OwnerPlaceListPage extends StatefulWidget {
  const OwnerPlaceListPage({super.key});

  @override
  State<OwnerPlaceListPage> createState() => _OwnerPlaceListPageState();
}

class _OwnerPlaceListPageState extends State<OwnerPlaceListPage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  OwnerPlaceGroup? _selected;
  void _closePanel() => setState(() => _selected = null);

  var _filter = OwnerPlaceFilter.all;
  List<OwnerPlaceGroup>? _places;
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
    final media = MediaQuery.of(context);
    final available = media.size.width - media.padding.horizontal;
    final split = available >= 1040;
    final selected = _selected;
    final list = Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        title: NotebookTitle(l.ownerPlaces),
        leading: selected == null ? null : BackButton(onPressed: _closePanel),
      ),
      body: NotebookPage(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: navRoom(context)),
            children: [
              NotebookRow(
                mark: Icon(
                  Icons.search,
                  size: 20,
                  color: Notebook.of(context).inkSoft,
                ),
                trailing: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .deleteButtonTooltip,
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _debounce?.cancel();
                          _search.clear();
                          _restart();
                        },
                      ),
                child: TextField(
                  key: const ValueKey('owner-places-search'),
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: l.ownerPlacesSearch,
                    border: InputBorder.none,
                  ),
                  onChanged: (_) {
                    setState(() {});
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
              SingleChildScrollView(
                key: const ValueKey('owner-place-filters'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(
                  notebookGutter + 4,
                  4,
                  12,
                  8,
                ),
                child: Row(
                  spacing: 8,
                  children: [
                    for (final e in names.entries)
                      ChoiceChip(
                        key: ValueKey('owner-place-filter-${e.key.name}'),
                        label: Text(e.value),
                        selected: _filter == e.key,
                        onSelected: (_) {
                          if (_filter == e.key) return;
                          setState(() => _filter = e.key);
                          _restart();
                        },
                      ),
                  ],
                ),
              ),
              if (places == null)
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(48),
                    child: Center(child: CircularProgressIndicator.adaptive()),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _error == null
                              ? l.ownerLoadFailed
                              : errorText(l, _error!),
                          textAlign: TextAlign.center,
                        ),
                        TextButton(onPressed: _load, child: Text(l.tryAgain)),
                      ],
                    ),
                  )
              else if (places.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(spaceL + spaceS),
                  child: Text(l.ownerPlacesEmpty, textAlign: TextAlign.center),
                )
              else ...[
                for (final place in places)
                  _PlaceTile(
                    place: place,
                    selected: selected?.placeId == place.placeId,
                    select: !split
                        ? null
                        : () {
                            FocusManager.instance.primaryFocus?.unfocus();
                            setState(() => _selected = place);
                          },
                  ),
                if (_loadingMore)
                  const Padding(
                    padding: EdgeInsets.all(spaceM),
                    child: Center(child: CircularProgressIndicator.adaptive()),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
    // Keep both subtrees mounted when a tablet folds with a detail open.
    final showList = selected == null || split;
    final side = (available * .4).clamp(400.0, 520.0);
    Widget pane(double width, Widget child) {
      final content = width.clamp(0.0, readableWidth);
      return SizedBox(
        width: width,
        child: ColoredBox(
          color: Notebook.of(context).mist,
          child: Center(
            child: SizedBox(
              width: content,
              child: MediaQuery(
                data: media
                    .removePadding(removeLeft: true, removeRight: true)
                    .copyWith(size: Size(content, media.size.height)),
                child: child,
              ),
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: selected == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && selected != null) _closePanel();
      },
      child: SafeArea(
        top: false,
        bottom: false,
        child: Row(
          children: [
            Offstage(
              offstage: !showList,
              child: HeroMode(
                enabled: selected == null,
                child: pane(selected != null && split ? side : available, list),
              ),
            ),
            if (selected != null) ...[
              SizedBox(
                width: split ? 1 : 0,
                child: split ? const VerticalDivider(width: 1) : null,
              ),
              pane(
                split ? available - side - 1 : available,
                OwnerPlaceGroupPage(
                  key: ValueKey(selected.placeId),
                  placeId: selected.placeId,
                  initialCover: selected.cover,
                  initialName: selected.name,
                  closePanel: _closePanel,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlaceTile extends StatelessWidget {
  const _PlaceTile({required this.place, required this.selected, this.select});
  final bool selected;
  final VoidCallback? select;

  final OwnerPlaceGroup place;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final p = place;
    final location = p.locationSummary?.replaceAll(RegExp(r',\s*'), ', ');
    final tags = [
      if (p.openReports > 0)
        TileTag(l.ownerReviewReportCount(p.openReports), tone: TagTone.danger)
      else if (p.hiddenHandPinBranches > 0)
        TileTag(l.ownerPlaceHiddenHandPin, tone: TagTone.warn)
      else if (p.hiddenBranches > 0)
        TileTag(l.ownerPlaceHiddenTextOnly, tone: TagTone.warn)
      else if (p.closedBranches > 0)
        TileTag(l.ownerPlaceClosed)
      else if (p.noPinBranches > 0)
        TileTag(l.ownerPlacesFilterNoPin),
    ];
    return NotebookRow(
      mark: Icon(
        selected ? Icons.storefront : Icons.storefront_outlined,
        size: 20,
        color: p.noPinBranches < p.branchCount ? nb.pandan : nb.kunyitInk,
      ),
      trailing: p.cover == null
          ? null
          : Hero(
              tag: ownerPlacePhotoTag(p.placeId),
              createRectTween: CoverAppBar.flight,
              flightShuttleBuilder: CoverAppBar.pageShuttle,
              child: SharePhoto.place(p.placeId, p.cover!),
            ),
      onTap:
          select ??
          () => context.push(
            '/owner/places/group/${p.placeId}',
            extra: p.cover == null
                ? null
                : OwnerPlacePhotoFlight(name: p.name, cover: p.cover!),
          ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            p.name,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: selected ? nb.pandanDeep : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              [l.branchesShowAll(p.branchCount), ?location].join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: nb.inkSoft),
            ),
          ),
          if (tags.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: spaceXs),
              child: Wrap(
                spacing: spaceXs,
                runSpacing: spaceXs,
                children: [for (final tag in tags) TagChip(tag)],
              ),
            ),
        ],
      ),
    );
  }
}
