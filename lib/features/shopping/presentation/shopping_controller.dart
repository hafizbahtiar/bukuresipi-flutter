import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../domain/shopping.dart';
import '../domain/shopping_repository.dart';

/// The shopping checklist for the Shopping tab and the recipe page's "add to list". Actions throw ApiException.
class ShoppingController extends ChangeNotifier {
  ShoppingController(this._repo) : _ticks = {..._repo.savedTicks};

  final ShoppingRepository _repo;

  /// Ticks the server has not confirmed, by line id; also kept on the phone, so closing the app loses none.
  final Map<String, bool> _ticks;
  bool _ticksFailed = false;
  Future<void>? _sending;
  Timer? _retry;

  /// Raised on sign-out only (a list switch raises [_generation] too): an old account's tick must not be kept.
  int _session = 0;

  /// Ticks that could not be sent: kept, and tried again every [_retryEvery] and at each load.
  bool get ticksWaiting => _ticksFailed && _ticks.isNotEmpty;
  static const _retryEvery = Duration(seconds: 30);

  /// Offered when the family cannot be read (offline): its list is still on this phone.
  bool get hasSavedFamily => _repo.hasSavedFamily;
  void forgetFamily() => _repo.forget(familyOnly: true);
  bool _family = false;

  /// Which list the add-recipe action used last; null = not asked yet (the recipe page asks once).
  // shortcut: remembered for the session only; keep it in SharedPreferences if people ask every launch.
  bool? lastRecipeList;
  List<ShoppingItem> _items = const [];

  /// The Shopping tab shows the family list (only offered in a family).
  bool get family => _family;

  /// Switch the tab's list; the other one loads.
  Future<void> show({required bool family}) async {
    if (family == _family) return;
    _family = family;
    _generation++; // the other list's answer must not land here
    _pending = 0;
    _running = null; // the other list's run must not hold this one's load
    _again = false;
    _loading = false;
    _items = const [];
    _loaded = false;
    _error = null; // the other list's
    notifyListeners();
    await load();
  }

  bool _loading = false;
  bool _loaded = false;
  int _generation = 0;
  String? _error;

  List<ShoppingItem> get items => _hidden.isEmpty
      ? _items
      : [
          for (final i in _items)
            if (!_hidden.contains(i.id)) i,
        ];
  bool get loading => _loading;
  bool get loaded => _loaded;

  /// ApiException code of the last failed load.
  String? get error => _error;
  bool get anyDone => items.any((i) => i.done);

  void clear() {
    _generation++; // a load still in flight belongs to the previous user: drop its answer
    _session++;
    _retry?.cancel();
    _sending = null;
    _ticks.clear();
    _ticksFailed = false;
    _repo.forget();
    _pending = 0;
    _running = null;
    _again = false;
    _loading = false;
    _loaded = false;
    _items = const [];
    _hidden.clear();
    _error = null;
    _family = false;
    lastRecipeList = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    _session++;
    _retry?.cancel();
    super.dispose();
  }

  Future<void>? _running;
  bool _again = false;

  /// A load asked for while one runs (a family push, a resume) joins it and runs once more after it: that answer
  /// may be from before the change.
  Future<void> load() {
    if (_running case final running?) {
      _again = true;
      return running;
    }
    late final Future<void> run;
    run = _running = () async {
      try {
        do {
          _again = false;
          await _loadOnce();
        } while (_again && identical(_running, run));
      } finally {
        if (identical(_running, run)) _running = null;
      }
    }();
    return run;
  }

  Future<void> _loadOnce() async {
    final generation = _generation;
    _loading = true;
    // The list kept on the phone shows at once; the server's replaces it.
    if (!_loaded && _items.isEmpty) {
      _items = _withTicks(_repo.saved(family: _family) ?? const []);
    }
    notifyListeners();
    try {
      await _sendTicks();
      if (generation != _generation) return;
      final items = await _repo.list(family: _family);
      if (generation != _generation) return;
      if (_pending == 0) {
        _items = _withTicks(
          items,
        ); // else a save is still landing: its sync brings the list
      }
      _error = null;
    } on ApiException catch (e) {
      if (generation != _generation) return;
      _error = e.code;
    } finally {
      if (generation == _generation) {
        _loading = false;
        _loaded = true;
        notifyListeners();
      }
    }
  }

  // Changes show at once (optimistic) and are saved behind; a failed save puts that one change back and throws.
  // While saves are in flight nothing reloads; when the last one lands, one quiet reload brings the server's sums
  // and order (to buy first). So rows never jump under a finger ticking several lines.
  int _pending = 0;
  int _localIds = 0;
  final _aliases = <String, String>{};

  /// A stable key for a row: an added line keeps the key it had before the server gave it an id (no re-animation).
  String keyOf(ShoppingItem item) => _aliases[item.id] ?? item.id;

  /// A line typed here that the server has not saved yet: it cannot be ticked or removed until then.
  bool isLocal(ShoppingItem item) => item.id.startsWith('local-');

  Future<T> _save<T>(
    Future<T> Function() call, {
    required void Function() undo,
  }) async {
    final generation = _generation;
    _pending++;
    try {
      return await call();
    } catch (_) {
      if (generation == _generation) {
        undo();
        notifyListeners();
      }
      rethrow;
    } finally {
      if (generation == _generation && --_pending == 0) unawaited(_sync());
    }
  }

  Future<void> _sync() async {
    final generation = _generation;
    try {
      await _sendTicks();
      if (generation != _generation || _pending > 0) return;
      final items = await _repo.list(family: _family);
      if (generation != _generation || _pending > 0) {
        return; // a newer change will sync again
      }
      _items = _withTicks(items);
      _error = null;
      notifyListeners();
    } on ApiException {
      // Kept as shown; the next pull-to-refresh or reload fixes it.
    }
  }

  static ShoppingItem _ticked(ShoppingItem i, bool done) => ShoppingItem(
    id: i.id,
    text: i.text,
    done: done,
    ingredient: i.ingredient,
    category: i.category,
    recipes: i.recipes,
    products: i.products,
    pick: i.pick,
  );

  List<ShoppingItem> _withTicks(List<ShoppingItem> items) => [
    for (final i in items)
      switch (_ticks[i.id]) {
        final done? => _ticked(i, done),
        null => i,
      },
  ];

  /// The server said no to this line (gone, not theirs); anything else (no connection, busy, down) may pass.
  static bool _refused(ApiException e) =>
      const {400, 403, 404}.contains(e.status);

  void _dropTick(String id, bool done) {
    // Changed since: the newer one is still to send.
    if (_ticks[id] != done) return;
    _ticks.remove(id);
    _repo.saveTicks(_ticks);
  }

  /// Sends the ticks not confirmed yet, one after the other. No connection = throws (nothing else would get
  /// through); a tick the server cannot take now waits; a refused one is dropped.
  Future<void> _sendTicks() {
    if (_sending case final sending?) return sending;
    // A tick being saved sends itself; its sync comes back here.
    if (_ticks.isEmpty || _pending > 0) return Future.value();
    final session = _session;
    return _sending = () async {
      try {
        while (_ticks.isNotEmpty) {
          final MapEntry(key: id, value: done) = _ticks.entries.first;
          try {
            await _repo.setDone(id, done);
          } on ApiException catch (e) {
            if (session != _session) return;
            if (!_refused(e)) {
              _ticksFailed = true;
              _retry?.cancel();
              _retry = Timer(_retryEvery, load);
              if (e.code == ApiException.network) rethrow;
              return;
            }
          }
          if (session != _session) return;
          _dropTick(id, done);
        }
        _ticksFailed = false;
        _retry?.cancel();
      } finally {
        if (session == _session) {
          _sending = null;
          notifyListeners();
        }
      }
    }();
  }

  void _replace(String id, ShoppingItem Function(ShoppingItem) change) {
    _items = [for (final i in _items) i.id == id ? change(i) : i];
  }

  Future<void> addText(String text) async {
    final local = ShoppingItem(
      id: 'local-${_localIds++}',
      text: text,
      done: false,
    );
    // After the last line still to buy (a just-ticked line stays in place until the sync moves it).
    final at = _items.lastIndexWhere((i) => !i.done) + 1;
    _items = [..._items.take(at), local, ..._items.skip(at)];
    notifyListeners();
    final saved = await _save(
      () => _repo.addText(text, family: _family),
      undo: () => _items = _items.where((i) => i.id != local.id).toList(),
    );
    if (saved.isEmpty || !_items.any((i) => i.id == local.id)) return;
    _aliases[saved.first.id] = local.id;
    _items = [
      for (final i in _items)
        if (i.id == local.id) ...saved else i,
    ];
    notifyListeners();
  }

  /// How many lines were added (0 = all already on the list). [family] = to the family list. [have] = what the
  /// kitchen has (What can I cook?), left out; [staples] = salt, sugar, oil and water too.
  Future<int> addRecipe(
    String recipeId, {
    bool family = false,
    bool skipOptional = false,
    List<String> have = const [],
    bool staples = false,
    int? servings,
  }) async {
    final added = await _repo.addRecipe(
      recipeId,
      family: family,
      skipOptional: skipOptional,
      have: have,
      staples: staples,
      servings: servings,
    );
    lastRecipeList = family;
    if (family == _family) await load();
    return added.length;
  }

  /// Throws ApiException; the field shows nothing then.
  Future<List<String>> suggest(String query) => _repo.suggest(query);

  /// Shows at once. Not sent (no connection, server down) = kept on the phone and sent later; only a refused one
  /// is put back and throws.
  Future<void> setDone(String id, bool done) async {
    final session = _session;
    _replace(id, (i) => _ticked(i, done));
    _ticks[id] = done;
    _repo.saveTicks(
      _ticks,
    ); // before sending: the app may be closed while it waits
    notifyListeners();
    // Ticks already queued or going out keep their order: this one goes with them.
    if (_sending != null || ticksWaiting) return unawaited(_sync());
    await _save(() async {
      try {
        await _repo.setDone(id, done);
      } on ApiException catch (e) {
        if (session != _session) return;
        if (_refused(e)) {
          _dropTick(id, done);
          rethrow;
        }
        _ticksFailed = true;
        notifyListeners();
        return;
      }
      if (session == _session) _dropTick(id, done);
    }, undo: () => _replace(id, (i) => _ticked(i, !done)));
  }

  /// Removed on screen while Undo is offered: kept out of [items], also from a reload, until [remove] or [unhide].
  final _hidden = <String>{};

  void hide(String id) {
    _hidden.add(id);
    notifyListeners();
  }

  void unhide(String id) {
    if (_hidden.remove(id)) notifyListeners();
  }

  Future<void> remove(String id) async {
    final hidden = _hidden.remove(id);
    final index = _items.indexWhere((i) => i.id == id);
    if (index < 0) {
      if (!hidden) return;
      // Hidden, then the other list was opened (still to delete) or it was cleared as bought (already gone).
      try {
        await _repo.delete(id);
      } on ApiException catch (e) {
        if (e.status != 404) rethrow;
      }
      return;
    }
    final item = _items[index];
    _items = [..._items]..removeAt(index);
    notifyListeners();
    await _save(
      () => _repo.delete(id),
      undo: () =>
          _items = [..._items]..insert(index.clamp(0, _items.length), item),
    );
  }

  /// Throws ApiException.
  Future<List<ShoppingProduct>> products(String ingredient) =>
      _repo.products(ingredient);

  /// Throws ApiException.
  Future<BrandChoices> brandChoices() => _repo.brandChoices();

  /// A brand choice ([change]), then the list again: its hints follow the user's choices. Throws ApiException.
  Future<void> changeBrands(
    Future<void> Function(ShoppingRepository r) change,
  ) async {
    await change(_repo);
    await load();
  }

  Future<void> clearDone() async {
    // The server clears what it knows as bought: waiting ticks go first.
    if (ticksWaiting) {
      final session = _session;
      await _sendTicks();
      if (session != _session) {
        return; // signed out: not the next account's list
      }
      if (ticksWaiting) throw const ApiException(ApiException.network);
    }
    final done = _items.where((i) => i.done).toList();
    _items = _items.where((i) => !i.done).toList();
    notifyListeners();
    await _save(
      () => _repo.clearDone(family: _family),
      undo: () => _items = [..._items, ...done],
    );
  }
}
