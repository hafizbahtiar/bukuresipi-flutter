import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/log.dart';
import '../domain/caption_reader.dart';
import '../domain/share.dart';
import '../domain/share_repository.dart';
import 'share_intake.dart' show sendPhoneCaption;

/// Shares from the last day, for the book: the ones still being read, and the ones that could not be read. While any
/// is being read it looks again every [every]; when one finishes, [onFinished] reloads the book.
class RecentShares extends ChangeNotifier {
  RecentShares(
    this._repo, {
    required this.onFinished,
    this.every = const Duration(seconds: 5),
    this.captions,
  });

  final ShareRepository _repo;
  final Future<void> Function() onFinished;
  final Duration every;

  /// Reads a post's caption on the phone again on [retry]; null = never (tests).
  final CaptionReader? captions;
  final _retrying = <String>{};

  /// Removed in this session: a poll that started before the removal may still carry them.
  final _dismissed = <String>{};
  List<Share> _shares = const [];
  Timer? _next;
  int _generation = 0;
  String _logged = '';
  int _polls = 0;

  List<Share> get reading => [
    for (final s in _shares)
      if (!s.isFinished) s,
  ];

  /// Could not be read, or read with nothing in it: the book says why.
  List<Share> get failed => [
    for (final s in _shares)
      if (s.couldNotRead || s.nothingFound) s,
  ];

  /// Recipe / restaurant ids that just finished reading: the book highlights them as they arrive.
  final Set<String> _fresh = {};
  Timer? _unfresh;
  bool isFresh(String id) => _fresh.contains(id);

  Future<void> load() async {
    _next?.cancel();
    final wasReading = {for (final s in reading) s.id};
    final generation = _generation;
    try {
      final shares = await _repo.recent();
      if (generation != _generation) {
        return; // signed out meanwhile: no data, no next poll
      }
      _shares = [
        for (final s in shares)
          if (!_dismissed.contains(s.id)) s,
      ];
      // `flutter run` console: each share's state, once per change (polling repeats the same list).
      final now = [
        for (final s in _shares)
          'share ${s.id}: ${s.status}, kind ${s.kind}, ${s.reason.isEmpty ? 'ok' : s.reason}',
      ].join('\n');
      if (now != _logged) log(_logged = now);
    } catch (_) {
      // Offline for a moment: the next load tries again.
    }
    if (generation != _generation) return;
    notifyListeners();
    final finished = [
      for (final s in _shares)
        if (s.isFinished && wasReading.contains(s.id)) s,
    ];
    if (finished.isNotEmpty) {
      _fresh.addAll([
        for (final s in finished) ?s.placeId,
        for (final s in finished) ?s.recipeId,
      ]);
      _unfresh?.cancel();
      _unfresh = Timer(const Duration(seconds: 6), _fresh.clear);
      await onFinished();
      if (generation != _generation) return;
    }
    // A read takes seconds. One still going after two minutes (waiting on a meter, the phone offline) is asked 6x less.
    if (reading.any((s) => !wasReading.contains(s.id))) _polls = 0;
    if (reading.isNotEmpty) {
      _next = Timer(_polls++ < 24 ? every : every * 6, load);
    } else {
      _polls = 0;
    }
  }

  /// Throws ApiException; the row shows it.
  /// TikTok, Facebook, Threads and Instagram: the API waits for the caption the phone reads, so read it again here (as a new
  /// share does): without it the retry only waits and fails again.
  Future<void> retry(String id) async {
    if (!_retrying.add(id)) return;
    final generation = _generation;
    bool active() => generation == _generation;
    try {
      final url = _shares.where((s) => s.id == id).firstOrNull?.url;
      await _repo.retry(id);
      if (!active()) return;
      final captions = this.captions;
      if (captions != null &&
          url != null &&
          phoneReadSite(Uri.tryParse(url)?.host ?? '') != null) {
        unawaited(sendPhoneCaption(captions, _repo, id, url, active: active));
      }
      await load();
    } finally {
      _retrying.remove(id);
    }
  }

  /// Throws ApiException; the row shows it.
  Future<void> dismiss(String id) async {
    final generation = _generation;
    try {
      await _repo.dismiss(id);
    } on ApiException catch (e) {
      // The worker may have claimed a pending share while confirmation was open.
      if (e.status != 404 && e.code != 'not_found') rethrow;
      if (generation == _generation) await load();
      return;
    }
    if (generation != _generation) return;
    _dismissed.add(id);
    _shares = _shares.where((s) => s.id != id).toList();
    notifyListeners();
  }

  void clear() {
    _generation++;
    _next?.cancel();
    _fresh.clear();
    _dismissed.clear();
    _shares = const [];
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    _next?.cancel();
    _unfresh?.cancel();
    super.dispose();
  }
}
