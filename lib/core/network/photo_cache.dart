import 'dart:typed_data';

import 'package:flutter/widgets.dart';

/// Compressed bytes only. Keep active requests separate so eviction cannot
/// duplicate a download and a late result cannot undo a trim.
class PhotoCache {
  PhotoCache({this.maxBytes = 12 * 1024 * 1024, this.maxEntries = 80}) {
    _caches.removeWhere((ref) => ref.target == null);
    _caches.add(WeakReference(this));
  }

  final int maxBytes;
  final int maxEntries;
  static final _caches = <WeakReference<PhotoCache>>[];
  final _ready = <String, Uint8List?>{};
  final _pending = <String, Future<Uint8List?>>{};
  int _bytes = 0;
  int _generation = 0;

  static void trimAll() {
    for (final ref in _caches) {
      ref.target?.clear();
    }
  }

  void clear() {
    _generation++;
    _ready.clear();
    _pending.clear();
    _bytes = 0;
  }

  bool containsKey(String key) => _ready.containsKey(key);

  Uint8List? operator [](String key) {
    if (!containsKey(key)) return null;
    return _ready[key] = _ready.remove(key);
  }

  void _remove(String key) {
    _bytes -= _ready.remove(key)?.buffer.lengthInBytes ?? 0;
  }

  // A view can retain the entire backing buffer.
  Future<Uint8List?> remember(
    String key,
    Future<Uint8List?> source, {
    bool cacheMissing = true,
  }) async {
    final generation = _generation;
    final data = await source;
    if (generation != _generation || (data == null && !cacheMissing)) {
      return data;
    }
    _remove(key);
    final size = data?.buffer.lengthInBytes ?? 0;
    if (size > maxBytes) return data;
    _ready[key] = data;
    _bytes += size;
    while (_bytes > maxBytes || _ready.length > maxEntries) {
      _remove(_ready.keys.first);
    }
    return data;
  }

  Future<Uint8List?> load(String key, Future<Uint8List?> Function() fetch) {
    if (containsKey(key)) return Future.value(this[key]);
    final generation = _generation;
    return _pending.putIfAbsent(
      key,
      () => remember(key, Future.sync(fetch)).whenComplete(() {
        if (generation == _generation) _pending.remove(key);
      }),
    );
  }
}

/// Installed once by main. Live image listeners and on-disk photos survive a trim.
class PhotoMemoryObserver extends WidgetsBindingObserver {
  String? _account;

  void accountChanged(String? next) {
    if (_account != null && next != _account) _trim();
    _account = next;
  }

  void _trim() {
    PhotoCache.trimAll();
    PaintingBinding.instance.imageCache.clear();
  }

  @override
  void didHaveMemoryPressure() => _trim();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _trim();
    }
  }
}
