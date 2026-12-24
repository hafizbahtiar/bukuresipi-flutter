import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/load_view.dart';
import '../../../../core/widgets/notebook.dart';
import '../../../../core/widgets/wide_page.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../auth/presentation/auth_text.dart';
import '../../../recipes/domain/recipe.dart';
import '../../../recipes/presentation/widgets/line_pick_sheet.dart';
import '../../domain/owner.dart';
import '../../domain/owner_repository.dart';
import '../widgets/catalogue_edit_sheet.dart';

/// Owner > Catalogue: products, brands and makers, searched, added, edited, deleted; Suggested = brands recipe
/// authors asked for (spec 2026-11-26-recipe-line-picks-design.md), added or linked here. Server design:
/// bukuresipi-hono docs/superpowers/specs/2026-11-26-brands-design.md; keeping docs/plans in step: docs/catalogue.md.
class OwnerCataloguePage extends StatefulWidget {
  const OwnerCataloguePage({super.key});

  @override
  State<OwnerCataloguePage> createState() => _OwnerCataloguePageState();
}

class _OwnerCataloguePageState extends State<OwnerCataloguePage> {
  final _search = TextEditingController();
  final _queries = <CatalogueKind?, String>{};
  final _pages = <CatalogueKind?, (List<Object>, int?)>{};

  void _select(CatalogueKind? kind) {
    if (_kind == kind) return;
    _debounce?.cancel();
    _queries[_kind] = _search.text;
    if (!_loading && _error == null) _pages[_kind] = (_rows, _next);
    ++_asked;
    final saved = _pages[kind];
    setState(() {
      _kind = kind;
      _search.text = _queries[kind] ?? '';
      _rows = saved?.$1 ?? const [];
      _next = saved?.$2;
      _more = false;
      _error = null;
      _loading = saved == null;
    });
    if (saved == null) _load();
  }

  CatalogueKind? _kind = CatalogueKind
      .products; // null = Suggested (opened from the Products tab's row)
  int _waiting = 0; // open suggestions
  List<Object> _rows = const [];
  int? _next;
  List<String> _countries = const [];
  List<String> _units = const [];
  Object? _error;
  bool _loading = true;
  bool _more = false;
  Timer? _debounce;
  int _asked = 0;

  OwnerRepository get _repo => context.read<OwnerRepository>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<(List<Object>, int?)> _page(int offset) async {
    final q = _search.text;
    final request = _asked;
    switch (_kind) {
      case null:
        final open = await _repo.catalogueSuggestions();
        if (request == _asked) _waiting = open.length;
        return (open, null);
      case CatalogueKind.makers:
        final p = await _repo.makers(query: q, offset: offset);
        return (p.items, p.next);
      case CatalogueKind.brands:
        final (p, countries) = await _repo.brands(query: q, offset: offset);
        if (request == _asked) _countries = countries;
        return (p.items, p.next);
      case CatalogueKind.products:
        if (offset == 0) {
          // shortcut: a second call per Products load; a count field on /products if this list grows slow
          final waiting = (await _repo.catalogueSuggestions()).length;
          if (!mounted || request != _asked) return (const <Object>[], null);
          _waiting = waiting;
        }
        final (p, units) = await _repo.products(query: q, offset: offset);
        if (request == _asked) _units = units;
        return (p.items, p.next);
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    _debounce?.cancel();
    _pages.remove(_kind);
    _more = false;
    final mine = ++_asked;
    setState(() => _loading = true);
    try {
      final (rows, next) = await _page(0);
      if (mounted && mine == _asked) {
        setState(() {
          _rows = rows;
          _next = next;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted && mine == _asked) setState(() => _error = e);
    } finally {
      if (mounted && mine == _asked) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    final l = AppLocalizations.of(context);
    final mine = _asked;
    setState(() => _more = true);
    try {
      final (rows, next) = await _page(_next!);
      if (mounted && mine == _asked) {
        setState(() {
          _rows = [..._rows, ...rows];
          _next = next;
        });
      }
    } catch (e) {
      if (mounted && mine == _asked) _snack(errorText(l, e));
    } finally {
      if (mounted && mine == _asked) setState(() => _more = false);
    }
  }

  void _searchChanged(String _) {
    _debounce?.cancel();
    ++_asked;
    _pages.remove(_kind);
    setState(() {
      _rows = const [];
      _next = null;
      _error = null;
      _loading = true;
    });
    _debounce = Timer(const Duration(milliseconds: 300), _load);
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _edit([Object? row]) async {
    final l = AppLocalizations.of(context);
    final done = await showBaseSheet<String>(
      context,
      floating: false,
      draggable: false,
      builder: (_) => CatalogueEditSheet(
        kind: _kind!,
        row: row,
        countries: _countries,
        units: _units,
      ),
    );
    if (done == null || !mounted) return;
    _pages.clear();
    _snack(done == 'deleted' ? l.catalogueDeleted : l.catalogueSaved);
    _load();
  }

  Future<void> _suggestionActions(CatalogueSuggestion s) {
    final l = AppLocalizations.of(context);
    return showActionSheet(
      context,
      actions: [
        MenuAction(
          icon: Icons.sell_outlined,
          label: l.catalogueAddAsBrand,
          onTap: () => _addFor(s, CatalogueKind.brands),
        ),
        MenuAction(
          icon: Icons.inventory_2_outlined,
          label: l.catalogueAddAsProduct,
          onTap: () => _addFor(s, CatalogueKind.products),
        ),
        MenuAction(
          icon: Icons.link,
          label: l.catalogueLinkExisting,
          onTap: () async {
            final r = await showLinePickSheet(
              context,
              ingredient: s.ingredient,
              line: s.sample,
            );
            if (r case Picked(:final pick)) await _resolve(s, pick.ref);
          },
        ),
        MenuAction(
          icon: Icons.close,
          label: l.catalogueDismiss,
          danger: true,
          onTap: () async {
            try {
              await _repo.dismissSuggestion(s.name);
              _load();
            } catch (e) {
              if (mounted) _snack(errorText(l, e));
            }
          },
        ),
      ],
    );
  }

  /// The form prefilled with the suggested name; once saved, the new row is found by its name and linked.
  Future<void> _addFor(CatalogueSuggestion s, CatalogueKind kind) async {
    final l = AppLocalizations.of(context);
    String? saved;
    final done = await showBaseSheet<String>(
      context,
      floating: false,
      draggable: false,
      builder: (_) => CatalogueEditSheet(
        kind: kind,
        initialName: s.name,
        initialIngredient: s.ingredient,
        countries: _countries,
        units: _units,
        onSaved: (name) => saved = name,
      ),
    );
    final name = saved?.toLowerCase();
    if (done != 'saved' || name == null || !mounted) return;
    _pages.clear();
    try {
      final id = kind == CatalogueKind.brands
          ? (await _repo.brands(query: name)).$1.items
                .where((b) => b.name.toLowerCase() == name)
                .firstOrNull
                ?.id
          : (await _repo.products(query: name)).$1.items
                .where((p) => p.name.toLowerCase() == name)
                .firstOrNull
                ?.id;
      if (id == null) return await _load();
      await _resolve(s, (
        kind: kind == CatalogueKind.brands ? 'brand' : 'product',
        id: id,
      ));
    } catch (e) {
      if (mounted) _snack(errorText(l, e));
    }
  }

  Future<void> _resolve(CatalogueSuggestion s, PickRef target) async {
    final l = AppLocalizations.of(context);
    try {
      final linked = await _repo.resolveSuggestion(s.name, target);
      _pages.clear();
      if (mounted) _snack(l.catalogueLinked(linked));
    } catch (e) {
      if (mounted) _snack(errorText(l, e));
    }
    if (mounted) _load();
  }

  Future<void> _copyRows() async {
    final l = AppLocalizations.of(context);
    try {
      final rows = await _repo.catalogueRows();
      if (!mounted) return;
      await showBaseSheet<void>(context, builder: (_) => _RowsSheet(rows));
    } catch (e) {
      if (mounted) _snack(errorText(l, e));
    }
  }

  ({String title, String subtitle}) _describe(Object row) {
    final l = AppLocalizations.of(context);
    String join(List<String?> parts) =>
        parts.whereType<String>().where((s) => s.isNotEmpty).join(' · ');
    return switch (row) {
      CatalogueMaker m => (
        title: m.name,
        subtitle: l.catalogueBrandCount(m.brands),
      ),
      CatalogueBrand b => (
        title: b.name,
        subtitle: join([
          b.maker,
          b.country,
          l.catalogueProductCount(b.products),
        ]),
      ),
      CatalogueProduct p => (
        title: p.name,
        subtitle: join([
          p.brand,
          p.ingredient,
          if (p.size != null)
            '${p.size! % 1 == 0 ? p.size!.toInt() : p.size} ${p.unit ?? ''}'
                .trim(),
        ]),
      ),
      final CatalogueSuggestion s => (
        title: s.name,
        subtitle: join([s.ingredient, l.catalogueSuggestedRecipes(s.recipes)]),
      ),
      _ => (title: '$row', subtitle: ''),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    // Back from the suggestions list goes to Products (where its row is), not out of the page.
    return PopScope(
      canPop: _kind != null,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        _select(CatalogueKind.products);
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 76,
          title: NotebookTitle(l.ownerCatalogue),
          actions: [
            if (_kind != null)
              IconButton(
                key: const ValueKey('catalogue-add'),
                tooltip: l.catalogueAdd,
                icon: const Icon(Icons.add),
                onPressed: () => _edit(),
              ),
            IconButton(
              key: const ValueKey('catalogue-more'),
              tooltip: MaterialLocalizations.of(context).showMenuTooltip,
              icon: const Icon(Icons.more_vert),
              onPressed: () => showActionSheet(
                context,
                actions: [
                  MenuAction(
                    icon: Icons.content_copy,
                    label: l.ownerCopyRows,
                    onTap: _copyRows,
                  ),
                ],
              ),
            ),
          ],
        ),
        body: WidePage(
          child: NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        spaceM,
                        spaceS,
                        spaceM,
                        0,
                      ),
                      child: NotebookSegmented<CatalogueKind?>(
                        segments: [
                          NotebookSegment(
                            value: CatalogueKind.products,
                            label: l.catalogueProducts,
                          ),
                          NotebookSegment(
                            value: CatalogueKind.brands,
                            label: l.catalogueBrands,
                          ),
                          NotebookSegment(
                            value: CatalogueKind.makers,
                            label: l.catalogueMakers,
                          ),
                        ],
                        selected: _kind,
                        onChanged: _select,
                      ),
                    ),
                    if (_kind != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          spaceM,
                          spaceM,
                          spaceM,
                          0,
                        ),
                        child: TextField(
                          key: const ValueKey('catalogue-search'),
                          controller: _search,
                          decoration: InputDecoration(
                            labelText: l.catalogueSearch,
                            prefixIcon: const Icon(Icons.search),
                          ),
                          onChanged: _searchChanged,
                        ),
                      ),
                    if (_kind == CatalogueKind.products && _waiting > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: spaceM),
                        child: BaseTile(
                          key: const ValueKey('catalogue-suggested'),
                          title: l.catalogueSuggestedWaiting(_waiting),
                          dense: true,
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _select(null),
                        ),
                      ),
                    if (_kind == null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          spaceM,
                          spaceM,
                          spaceM,
                          0,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            l.catalogueSuggested,
                            style: text.titleMedium,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            // Keep the inner viewport scrollable even when the keyboard covers the results.
            body: RefreshIndicator(
              onRefresh: _load,
              child: _rows.isEmpty
                  ? ListView(
                      children: [
                        if (_loading || _error != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: spaceL,
                            ),
                            child: LoadView(
                              loading: _loading,
                              error: _error,
                              onReload: _load,
                              child: null,
                            ),
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.all(spaceL),
                            child: Text(
                              _kind == null
                                  ? l.catalogueSuggestedEmpty
                                  : l.catalogueEmpty,
                              textAlign: TextAlign.center,
                              style: text.bodyMedium?.copyWith(
                                color: nb.inkSoft,
                              ),
                            ),
                          ),
                      ],
                    )
                  : ListView.builder(
                      key: PageStorageKey((_kind, _search.text)),
                      padding: const EdgeInsets.only(
                        top: spaceM,
                        bottom: spaceL,
                      ),
                      itemCount: _rows.length + (_next == null ? 0 : 1),
                      itemBuilder: (context, i) {
                        if (i == _rows.length) {
                          return Center(
                            child: TextButton(
                              key: const ValueKey('catalogue-load-more'),
                              onPressed: _more ? null : _loadMore,
                              child: Text(l.loadMore),
                            ),
                          );
                        }
                        final row = _rows[i];
                        final d = _describe(row);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: spaceXs),
                          child: BaseTile(
                            key: ValueKey('catalogue-row-${d.title}'),
                            title: d.title,
                            subtitle: d.subtitle,
                            dense: true,
                            onTap: () => switch (row) {
                              final CatalogueSuggestion s => _suggestionActions(
                                s,
                              ),
                              _ => _edit(row),
                            },
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The added and changed rows, to paste into docs/plans/ (the seed for new and test databases).
class _RowsSheet extends StatelessWidget {
  const _RowsSheet(this.rows);

  final ({String makers, String brands, String products}) rows;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    final blocks = [
      ('manufacturer.md', rows.makers),
      ('brand.md', rows.brands),
      ('product.md', rows.products),
    ].where((b) => b.$2.isNotEmpty).toList();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(spaceM),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l.ownerCopyRows, style: text.titleMedium),
          const SizedBox(height: spaceXs),
          Text(
            blocks.isEmpty ? l.ownerCopyRowsNone : l.catalogueRowsHint,
            style: text.bodySmall?.copyWith(color: nb.inkSoft),
          ),
          const SizedBox(height: spaceS),
          for (final (file, block) in blocks) ...[
            Row(
              children: [
                Expanded(child: Text(file, style: text.titleSmall)),
                IconButton(
                  tooltip: l.ownerCopyRows,
                  icon: const Icon(Icons.content_copy),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: block));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(l.ownerCopied)));
                    }
                  },
                ),
              ],
            ),
            SelectableText(
              block,
              style: text.bodySmall?.copyWith(fontFamily: 'monospace'),
            ),
            const SizedBox(height: spaceM),
          ],
        ],
      ),
    );
  }
}
