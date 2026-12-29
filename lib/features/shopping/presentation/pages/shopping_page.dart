import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/catalogue_photo.dart';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/notebook.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../auth/presentation/auth_text.dart';
import '../../../family/presentation/family_controller.dart';
import '../../../recipes/presentation/widgets/line_pick.dart';
import '../../domain/shopping.dart';
import '../shopping_controller.dart';
import '../widgets/products_sheet.dart';

/// The shopping list page (opened from Home): a checklist filled from recipes ("add to list") or typed in.
class ShoppingPage extends StatefulWidget {
  const ShoppingPage({super.key});

  @override
  State<ShoppingPage> createState() => _ShoppingPageState();
}

class _ShoppingPageState extends State<ShoppingPage> {
  final _text = TextEditingController();
  Timer? _debounce;

  /// Row keys animating out (removed, or cleared as bought); the controller drops them once the animation ends.
  final _leaving = <String>{};
  int _asked = 0;

  /// Catalogue ingredient names for what is being typed (2+ characters).
  List<String> _suggestions = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _typed(String text) {
    _debounce?.cancel();
    final q = text.trim();
    if (q.length < 2) {
      if (_suggestions.isNotEmpty) setState(() => _suggestions = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final asked = ++_asked;
      final found = await context
          .read<ShoppingController>()
          .suggest(q)
          .catchError((_) => const <String>[]);
      if (!mounted || asked != _asked || _text.text.trim() != q) {
        return; // typed on meanwhile
      }
      setState(
        () => _suggestions = [
          for (final s in found)
            if (s.toLowerCase() != q.toLowerCase()) s,
        ].take(5).toList(),
      );
    });
  }

  Future<void> _addSuggestion(String name) async {
    _text.text = name;
    await _add();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // Every action reports its own failure: the list stays as it was.
  Future<void> _run(Future<void> Function() action) async {
    final l = AppLocalizations.of(context);
    try {
      await action();
    } catch (e) {
      _snack(errorText(l, e));
    }
  }

  /// The line shows at once and the field is ready for the next one (the keyboard stays up); a failed save puts the
  /// text back in the field.
  Future<void> _add() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    final shopping = context.read<ShoppingController>();
    _text.clear();
    _asked++; // a suggestion answer still on its way is for the old text
    setState(() => _suggestions = const []);
    await _run(() async {
      try {
        await shopping.addText(text);
      } catch (_) {
        if (mounted && _text.text.isEmpty) _text.text = text;
        rethrow;
      }
    });
  }

  void _toggle(ShoppingItem item) {
    HapticFeedback.selectionClick();
    _run(() => context.read<ShoppingController>().setDone(item.id, !item.done));
  }

  /// Animate the rows out first, then drop them (the animation is the wait, so it still feels instant).
  Future<void> _leave(
    Iterable<String> keys,
    Future<void> Function() action,
  ) async {
    setState(() => _leaving.addAll(keys));
    await Future<void>.delayed(_Appear.duration);
    await _run(action);
    if (mounted) setState(() => _leaving.removeAll(keys));
  }

  /// Off the list at once; the server hears it when the Undo message closes (an app closed before that keeps the
  /// line). Leaving the page does not stop it: the message and the controller outlive it.
  Future<void> _remove(ShoppingItem item) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final shopping = context.read<ShoppingController>();
    await _leave([shopping.keyOf(item)], () async => shopping.hide(item.id));
    messenger.hideCurrentSnackBar(); // the line removed before this one is settled now
    final closed = await messenger
        .showSnackBar(
          SnackBar(
            persist: false,
            content: Text(l.shoppingRemoved(item.text)),
            action: SnackBarAction(
              label: l.undo,
              onPressed: () => shopping.unhide(item.id),
            ),
          ),
        )
        .closed;
    if (closed == SnackBarClosedReason.action) return;
    try {
      await shopping.remove(item.id);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(l, e))));
    }
  }

  Future<void> _clearDone() async {
    final l = AppLocalizations.of(context);
    final shopping = context.read<ShoppingController>();
    final family = shopping.family;
    if (!await showBaseDialog(
      context,
      message: l.shoppingClearDoneConfirm,
      tone: DialogTone.danger,
      confirmLabel: l.shoppingClearDone,
    )) {
      return;
    }
    if (!mounted || family != shopping.family) return;
    await _leave(
      [
        for (final i in shopping.items)
          if (i.done) shopping.keyOf(i),
      ],
      () async {
        if (family == shopping.family) await shopping.clearDone();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final shopping = context.watch<ShoppingController>();
    final items = shopping.items;
    final bought = items.where((i) => i.done).length;
    final families = context.watch<FamilyController?>();
    // Family not readable (offline): its kept list is still offered.
    final inFamily =
        families != null &&
        (families.inFamily ||
            (families.error != null && shopping.hasSavedFamily));
    // Out of the family while on its list: back to the user's own.
    if (!inFamily && shopping.family) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => shopping.show(family: false),
      );
    }
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        title: NotebookTitle(l.shoppingTitle),
        actions: [
          if (shopping.anyDone && (!shopping.family || inFamily))
            IconButton(
              tooltip: l.shoppingClearDone,
              icon: const Icon(Icons.playlist_remove),
              onPressed: _clearDone,
            ),
        ],
      ),
      body: NotebookPage(
        child: RefreshIndicator(
          onRefresh: shopping.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (inFamily)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    notebookGutter + 4,
                    4,
                    12,
                    4,
                  ),
                  child: NotebookSegmented<bool>(
                    selected: shopping.family,
                    onChanged: (family) =>
                        _run(() => shopping.show(family: family)),
                    segments: [
                      NotebookSegment(value: false, label: l.shoppingMine),
                      NotebookSegment(value: true, label: l.shoppingFamily),
                    ],
                  ),
                ),
              if (items.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    notebookGutter + 4,
                    spaceS,
                    spaceM,
                    spaceS,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.shoppingProgress(bought, items.length),
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: nb.pandanDeep),
                      ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: bought / items.length,
                        color: nb.pandan,
                        backgroundColor: nb.line,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ],
                  ),
                ),
              NotebookRow(
                mark: Icon(Icons.add, size: 20, color: nb.inkSoft),
                trailing: IconButton(
                  tooltip: l.shoppingAdd,
                  icon: const Icon(Icons.check),
                  onPressed: _add,
                ),
                child: TextField(
                  controller: _text,
                  maxLength: 200,
                  textInputAction: TextInputAction.done,
                  onChanged: _typed,
                  onEditingComplete: _add, // instead of onSubmitted: keeps the keyboard up for the next line
                  decoration: InputDecoration(
                    hintText: l.shoppingAddHint,
                    border: InputBorder.none,
                    counterText: '',
                  ),
                ),
              ),
              // Tap a catalogue name to add it as written there (it then links to products).
              for (final name in _suggestions)
                NotebookRow(
                  mark: Icon(Icons.north_west, size: 16, color: nb.inkSoft),
                  onTap: () => _addSuggestion(name),
                  child: Text(name, style: TextStyle(color: nb.pandanDeep)),
                ),
              // With lines still showing, they are from before: say so, keep them.
              if (shopping.error != null || shopping.ticksWaiting)
                NotebookRow(
                  mark: Icon(Icons.cloud_off, size: 20, color: nb.margin),
                  onTap: shopping.load,
                  child: Text(
                    shopping.ticksWaiting
                        ? l.shoppingTicksWaiting
                        : items.isEmpty
                        ? l.shoppingLoadFailed
                        : l.shoppingRefreshFailed,
                  ),
                )
              else if (!shopping.loaded && items.isEmpty)
                const _LoadingRows()
              else if (items.isEmpty)
                NotebookRow(
                  minHeight: 110,
                  mark: Icon(Icons.shopping_basket_outlined, color: nb.inkSoft),
                  child: Text(l.shoppingEmpty),
                ),
              for (final (header, item) in shoppingSections(items))
                if (item == null)
                  _SectionHeader(
                    key: ValueKey('section-$header'),
                    text: header!.isEmpty ? l.shoppingOther : header,
                  )
                else
                  _Appear(
                    key: ValueKey(shopping.keyOf(item)),
                    visible: !_leaving.contains(shopping.keyOf(item)),
                    child: _ItemRow(
                      item: item,
                      saving: shopping.isLocal(item),
                      onToggle: () => _toggle(item),
                      onDelete: () => _remove(item),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The list's shape while it first loads: a tick box and a line of text per row.
class _LoadingRows extends StatelessWidget {
  const _LoadingRows();

  @override
  Widget build(BuildContext context) => Skeleton(
    child: Column(
      children: [
        for (final width in const [0.6, 0.45, 0.7, 0.5, 0.35])
          NotebookRow(
            mark: const SkeletonBox(width: 18, height: 18, radius: 4),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: width,
              child: const SkeletonBox(height: 14),
            ),
          ),
      ],
    ),
  );
}

/// A row that grows in when it first appears and shrinks away when [visible] turns false.
class _Appear extends StatefulWidget {
  const _Appear({super.key, required this.visible, required this.child});

  static const duration = Duration(milliseconds: 220);

  final bool visible;
  final Widget child;

  @override
  State<_Appear> createState() => _AppearState();
}

class _AppearState extends State<_Appear> with SingleTickerProviderStateMixin {
  // A row rebuilt while still leaving (a remove that failed and came back) starts hidden, then grows back in.
  late final _c = AnimationController(vsync: this, duration: _Appear.duration)
    ..animateTo(widget.visible ? 1 : 0);
  late final _curve = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  @override
  void didUpdateWidget(_Appear old) {
    super.didUpdateWidget(old);
    if (widget.visible != old.visible) {
      widget.visible ? _c.forward() : _c.reverse();
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizeTransition(
    sizeFactor: _curve,
    alignment: Alignment.topCenter,
    child: FadeTransition(opacity: _curve, child: widget.child),
  );
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.saving,
    required this.onToggle,
    required this.onDelete,
  });

  final ShoppingItem item;

  /// Just typed, not saved yet: shown faded, no tick or remove until it has an id.
  final bool saving;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  /// [line] with a small product photo before it; none = the line alone.
  static Widget _withPhoto(String? photo, Widget line) => photo == null
      ? line
      : Padding(
          padding: const EdgeInsets.only(top: spaceXs),
          child: Row(
            children: [
              CataloguePhoto(photo, size: 32),
              const SizedBox(width: spaceS),
              Expanded(child: line),
            ],
          ),
        );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    final small = text.bodySmall?.copyWith(color: nb.inkSoft);
    final products = item.products
        .take(1)
        .map(
          (p) => p.brand == null
              ? p.name
              : '${p.name} (${[p.brand, ?p.country].join(', ')})',
        )
        .join(', ');
    final row = NotebookRow(
      onTap: saving ? null : onToggle,
      mark: Checkbox(
        semanticLabel: item.text,
        value: item.done,
        onChanged: saving ? null : (_) => onToggle(),
        visualDensity: VisualDensity.standard,
      ),
      trailing: IconButton(
        tooltip: l.remove,
        icon: Icon(Icons.close, size: 20, color: nb.inkSoft),
        onPressed: saving ? null : onDelete,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The tick fades the text and strikes it through in place; the row moves down once the save lands.
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 180),
            style: DefaultTextStyle.of(context).style.copyWith(
              fontWeight: item.done ? FontWeight.normal : FontWeight.w600,
              color: item.done ? nb.inkSoft : null,
              decoration: item.done
                  ? TextDecoration.lineThrough
                  : TextDecoration.none,
            ),
            child: Text(item.text),
          ),
          if (item.recipes.isNotEmpty && !item.done)
            InkWell(
              // One recipe: open it. A summed line names them all.
              onTap: item.recipes.length == 1
                  ? () => context.push('/recipes/${item.recipes.single.id}')
                  : null,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: item.recipes.length == 1
                      ? kMinInteractiveDimension
                      : 0,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    l.shoppingFromRecipe(
                      item.recipes.map((r) => r.name).join(', '),
                    ),
                    style: small,
                  ),
                ),
              ),
            ),
          if ((products.isNotEmpty || item.pick != null) && !item.done)
            _withPhoto(
              // Match the photo to the displayed product.
              item.pick != null
                  ? item.pick!.photo
                  : item.products.firstOrNull?.photo,
              InkWell(
                onTap: item.ingredient == null
                    ? null
                    : () => showProductsSheet(context, item.ingredient!),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: item.ingredient == null
                        ? 0
                        : kMinInteractiveDimension,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: switch (item.pick) {
                              final p? => l.shoppingPicked(pickLabel(l, p)),
                              null => l.shoppingProducts(products),
                            },
                          ),
                          if (item.ingredient != null)
                            TextSpan(
                              text: '  ${l.shoppingSeeAllProducts}',
                              style: TextStyle(
                                color: nb.pandanDeep,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                      style: small,
                    ),
                  ),
                ),
              ),
            ),
          // Avoided (the recipe's pick) and the user's own brand for this ingredient, as on a recipe line.
          if (pickTags(
                context,
                item.pick,
                item.products.where((p) => p.mine).firstOrNull?.brand,
              )
              case final tags when tags.isNotEmpty && !item.done)
            Padding(
              padding: const EdgeInsets.only(top: spaceXs),
              child: Wrap(
                spacing: spaceXs,
                runSpacing: spaceXs,
                children: tags,
              ),
            ),
        ],
      ),
    );
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: saving ? 0.55 : 1,
      child: row,
    );
  }
}

/// To-buy lines grouped by catalogue section (A-Z, "Other" last; the catalogue's own "Lain" joins it), each group
/// after its header (`(header, null)`; '' = Other); bought lines last, unheaded. One section only: no headers.
List<(String?, ShoppingItem?)> shoppingSections(List<ShoppingItem> items) {
  final groups = <String, List<ShoppingItem>>{};
  for (final i in items.where((i) => !i.done)) {
    final c = i.category;
    (groups[c == null || c == 'Lain' ? '' : c] ??= []).add(i);
  }
  final names = groups.keys.toList()
    ..sort((a, b) => a.isEmpty ? 1 : (b.isEmpty ? -1 : a.compareTo(b)));
  return [
    for (final n in names) ...[
      if (names.length > 1) (n, null) as (String?, ShoppingItem?),
      for (final i in groups[n]!) (null, i),
    ],
    for (final i in items.where((i) => i.done)) (null, i),
  ];
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(notebookGutter + 4, 14, 12, 2),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: Notebook.of(context).pandanDeep),
    ),
  );
}
