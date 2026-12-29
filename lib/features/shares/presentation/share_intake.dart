import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/image_fit.dart';
import '../../../core/utils/log.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/caption_reader.dart';
import '../domain/share_repository.dart';

/// A screenshot from the gallery, small enough to send (a full-size file can pass the 5 MB cap). Tall on purpose: a long
/// capture squeezed into a square box would lose its text.
Future<XFile?> pickScreenshot() => ImagePicker().pickImage(
  source: ImageSource.gallery,
  maxWidth: 2000,
  maxHeight: 4000,
  imageQuality: photoQuality,
);

final _uuid = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');

/// Deletes the app's own copy of a shared photo. Anything outside the app's cache is the user's own file: never touched.
Future<void> deleteSharedCopy(String path) async {
  try {
    final cache = (await getTemporaryDirectory()).resolveSymbolicLinksSync();
    final name = path.split('/').last;
    final copies = [
      File(path),
      // image_picker keeps the full photo as <uuid>/<name> beside the scaled_<name> it returns.
      if (name.startsWith('scaled_'))
        for (final dir in Directory(cache).listSync().whereType<Directory>())
          if (_uuid.hasMatch(dir.path.split('/').last))
            File('${dir.path}/${name.substring('scaled_'.length)}'),
    ];
    for (final file in copies) {
      if (file.existsSync() &&
          file.resolveSymbolicLinksSync().startsWith('$cache/')) {
        file.deleteSync();
      }
    }
  } catch (e) {
    log('share: copy not deleted (${e.runtimeType})');
  }
}

enum IncomingKind { text, image, url, unsupported }

/// One item from the share sheet: text (often "look at this https://..."), an image file path, or a URL.
class Incoming {
  const Incoming.text(String this.value) : kind = IncomingKind.text;
  const Incoming.image(String this.value) : kind = IncomingKind.image;
  const Incoming.url(String this.value) : kind = IncomingKind.url;
  const Incoming.unsupported() : kind = IncomingKind.unsupported, value = null;

  final IncomingKind kind;
  final String? value;
}

/// Where shares come from (the OS share sheet in the app, a fake in tests).
abstract interface class IncomingShares {
  Future<List<Incoming>> initial();
  Stream<List<Incoming>> get stream;
  void reset();
}

sealed class ShareState {
  const ShareState();
}

class ShareIdle extends ShareState {
  const ShareIdle();
}

class ShareWaitingForLogin extends ShareState {
  const ShareWaitingForLogin();
}

class ShareSending extends ShareState {
  const ShareSending();
}

class ShareAccepted extends ShareState {
  const ShareAccepted(this.id);
  final String id;
}

class ShareFailed extends ShareState {
  const ShareFailed(this.code);
  final String code; // API error code, or no_link / unsupported
  bool get canRetry =>
      code == ApiException.network ||
      code == 'rate_limited' ||
      code == ApiException.unknown;
}

/// The first https link in shared text, without trailing punctuation.
String? firstLink(String text) {
  final m = RegExp(r'''https://[^\s<>"']+''').firstMatch(text);
  return m?.group(0)!.replaceFirst(RegExp(r'''[.,;:!?)\]]+$'''), '');
}

/// When a caption that could not be sent is sent again: the API waits about 2 minutes for it (3 tries a minute
/// apart), so these all land inside that.
const captionRetryAfter = [
  Duration(seconds: 5),
  Duration(seconds: 15),
  Duration(seconds: 30),
];

// Both entry points share one reader. Serialise only WebViews, never network backoff.
final _reads = Expando<Future<void>>();

/// Invalidate old work immediately. Clean up after its WebView is disposed and before any new one opens.
void bindShareSession(
  AuthController auth,
  CaptionReader reader, {
  required VoidCallback clearRecent,
  required Future<void> Function() clearBrowser,
}) {
  var account = auth.user?.id;
  auth.addListener(() {
    final next = auth.user?.id;
    final ended = account != null && account != next;
    account = next;
    if (!ended) return;
    clearRecent();
    _reads[reader] = (_reads[reader] ?? Future<void>.value()).then((_) async {
      try {
        await clearBrowser();
      } catch (_) {
        log('share: browser cleanup failed');
      }
    });
  });
}

/// Reads the post's caption on the phone (up to ~12 s) and sends it to share [id]. Nothing waits on it: a failure
/// only means the API reads the post without it (and says "couldn't read" if it can't either). No connection, or
/// the API busy or down: sent again after each of [retryAfter]; a refusal (4xx) is final. Never throws.
Future<void> sendPhoneCaption(
  CaptionReader captions,
  ShareRepository repo,
  String id,
  String url, {
  List<Duration> retryAfter = captionRetryAfter,
  bool Function()? active,
}) async {
  String? result;
  final read = (_reads[captions] ?? Future<void>.value()).then((_) async {
    if (active?.call() == false) return;
    try {
      result = await captions.read(url);
    } catch (_) {
      // A reader may also throw synchronously, before returning a Future.
    }
  });
  _reads[captions] = read;
  await read;
  final caption = result;
  log('share: caption read on the phone, ${caption?.length ?? 0} chars');
  if (caption == null || caption.trim().isEmpty) return;
  for (var i = 0; active?.call() != false; i++) {
    try {
      await repo.addCaption(id, caption.trim());
      return;
    } catch (e) {
      final err = ApiException.from(e);
      final passing =
          (err.status == null && err.code == ApiException.network) ||
          err.code == 'rate_limited' ||
          ((err.status ?? 0) >= 500 && err.status! < 600);
      log('share: caption not sent (try ${i + 1}), ${err.code}');
      if (!passing || i >= retryAfter.length) return;
      await Future<void>.delayed(retryAfter[i]);
    }
  }
}

/// Takes what the user shares into the app and sends it to the API once they are signed in.
class ShareIntake extends ChangeNotifier {
  ShareIntake(
    this._source,
    this._repo,
    this._auth,
    this._captions, [
    this._prefs,
  ]);

  final IncomingShares _source;
  final ShareRepository _repo;
  final AuthController _auth;
  final CaptionReader _captions;
  final SharedPreferences? _prefs; // null = not kept over a restart (tests)
  StreamSubscription<List<Incoming>>? _sub;

  /// Set by the app: open the share screen.
  VoidCallback? onShow;

  ShareState _state = const ShareIdle();
  ShareState get state => _state;

  /// Waiting to be sent. mine: added while signed in, so it goes when that sign-in ends; one made before sign-in stays.
  final List<({Incoming item, bool mine})> _queue = [];
  Incoming? _inFlight;
  Incoming? _last;

  /// Refused since the share screen was last closed: shown once the queue is empty, so a later success never hides one.
  final List<(Incoming, ShareFailed)> _failed = [];

  /// What is being sent (or waits for sign-in): the share screen names it.
  Incoming? get current =>
      (_sending || _queue.isEmpty ? _last : null) ?? _queue.firstOrNull?.item;
  bool _sending = false;
  bool _disposed = false;
  int _generation = 0;
  String? _account;

  static const _ownHosts = {'bukuresipi.com', 'www.bukuresipi.com'};

  /// Sites whose caption the API cannot read (see [phoneReadSite]): read on the phone first.
  static bool _readOnPhone(String url) =>
      phoneReadSite(Uri.tryParse(url)?.host ?? '') != null;

  static bool _isOwnLink(String url) =>
      _ownHosts.contains(Uri.tryParse(url)?.host.toLowerCase());

  Future<void> start() async {
    _load();
    _auth.addListener(_maybeSend);
    unawaited(_maybeSend());
    final initial = await _source.initial();
    if (_disposed) return;
    _fromPhone(initial);
    _sub = _source.stream.listen(_fromPhone);
  }

  static const _savedKey = 'waiting_shares';

  void _load() {
    final saved = _prefs?.getString(_savedKey);
    if (saved == null) return;
    try {
      for (final [kind as String, value as String, mine as bool]
          in jsonDecode(saved) as List) {
        final image = kind == IncomingKind.image.name;
        // The phone may have emptied the cache since.
        if (image && !File(value).existsSync()) continue;
        _queue.add((
          item: image ? Incoming.image(value) : Incoming.url(value),
          mine: mine,
        ));
      }
    } catch (_) {
      log('share: saved queue unreadable, dropped');
    }
    _fromApp = true; // once sent, stay in the app: nobody came from TikTok
  }

  void _save() {
    final waiting = [
      if (_inFlight case final item?) (item: item, mine: true),
      for (final (item, why) in _failed)
        if (why.canRetry) (item: item, mine: true),
      ..._queue,
    ];
    if (waiting.isEmpty) {
      _prefs?.remove(_savedKey);
    } else {
      _prefs?.setString(
        _savedKey,
        jsonEncode([
          for (final w in waiting) [w.item.kind.name, w.item.value, w.mine],
        ]),
      );
    }
  }

  void _deleteCopy(Incoming item) {
    if (item.kind != IncomingKind.image) return;
    // Two shares of one file name share one copy.
    if (_queue.any((w) => w.item.value == item.value)) return;
    unawaited(deleteSharedCopy(item.value!));
  }

  /// The sign-in ended: what it added goes with it, never to the next account.
  void _dropMine() {
    final gone = [
      for (final w in _queue)
        if (w.mine) w.item,
      for (final (item, _) in _failed) item,
    ];
    _queue.removeWhere((w) => w.mine);
    _failed.clear();
    _inFlight = null; // its copy goes once the send has let go of it
    _last = null;
    gone.forEach(_deleteCopy);
    _save();
    if (_state is! ShareIdle) _set(const ShareIdle());
  }

  void _set(ShareState s, {bool show = false}) {
    _state = s;
    notifyListeners();
    if (show) onShow?.call();
  }

  void _accept(List<Incoming> items) {
    if (items.isEmpty) return;
    _source.reset();
    // A new share (a screenshot instead of a refused link) replaces what a retry can't help.
    if (!_sending) _failed.removeWhere((f) => !f.$2.canRetry);
    var queued = false;
    // Not known yet = the phone holds a session: with none, the status is signedOut from the start.
    final mine = _auth.status != AuthStatus.signedOut;
    for (final item in items) {
      // Shared text and URLs can contain one-time auth tokens; log only the media kind.
      log('share in: ${item.kind.name}');
      switch (item.kind) {
        case IncomingKind.url:
          // Android reports our own App Links (email links) here: those are routes, not shares.
          final uri = Uri.tryParse(item.value!);
          if (uri == null || _ownHosts.contains(uri.host.toLowerCase())) {
            continue;
          }
          _queue.add((item: item, mine: mine));
          queued = true;
        case IncomingKind.text:
          final link = firstLink(item.value!);
          if (link == null) {
            log('share: no https link in shared text');
            _set(const ShareFailed('no_link'), show: true);
            continue;
          }
          if (_isOwnLink(link)) continue;
          log('share: external link received');
          _queue.add((item: Incoming.url(link), mine: mine));
          queued = true;
        case IncomingKind.image:
          _queue.add((item: item, mine: mine));
          queued = true;
        case IncomingKind.unsupported:
          _set(const ShareFailed('unsupported'), show: true);
      }
    }
    if (!queued) return;
    _save();
    onShow?.call();
    _maybeSend();
  }

  /// From inside the app (the "+" sheet): the same path as the phone's share sheet.
  void add(Incoming item) {
    _fromApp = true;
    _accept([item]);
  }

  void _fromPhone(List<Incoming> items) {
    if (items.isNotEmpty) _fromApp = false;
    _accept(items);
  }

  /// The last share came from the "+" sheet, not another app: when it is accepted, stay in the app.
  bool get fromApp => _fromApp;
  bool _fromApp = false;

  /// Send again everything a network error stopped.
  void retry() {
    if (_sending) return;
    _queue.insertAll(0, [
      for (final (item, why) in _failed)
        if (why.canRetry) (item: item, mine: true),
    ]);
    _failed.removeWhere((f) => f.$2.canRetry);
    _maybeSend();
  }

  void dismiss() {
    if (!_sending) _failed.clear();
    _save();
    _set(const ShareIdle());
  }

  Future<void> _maybeSend() async {
    if (_account != _auth.user?.id) {
      final left = _account != null;
      _account = _auth.user?.id;
      _generation++;
      if (left) _dropMine();
    } else if (_auth.status == AuthStatus.signedOut &&
        _queue.any((w) => w.mine)) {
      _dropMine(); // opened with the session already gone
    }
    if (_disposed || _queue.isEmpty) return;
    if (_auth.status != AuthStatus.signedIn) {
      if (_state is! ShareWaitingForLogin) _set(const ShareWaitingForLogin());
      return;
    }
    if (_sending) return;
    final generation = _generation;
    bool active() =>
        !_disposed &&
        generation == _generation &&
        _auth.status == AuthStatus.signedIn;
    _sending = true;
    // Sent as this account from here on, so it is this account's even if made before sign-in.
    final item = _queue.removeAt(0).item;
    _last = _inFlight = item;
    _set(const ShareSending());
    try {
      final String id;
      if (item.kind == IncomingKind.image) {
        id = await _repo.submitImage(item.value!, active: active);
      } else {
        // The link goes at once; the caption the phone reads follows (the API keeps the share "reading" for it).
        final sent = await _repo.submitLink(item.value!);
        id = sent.id;
        if (_readOnPhone(item.value!) && !sent.done) {
          unawaited(
            sendPhoneCaption(_captions, _repo, id, item.value!, active: active),
          );
        }
      }
      log('share: accepted, id $id');
      if (!active()) return;
      _set(ShareAccepted(id), show: true);
    } catch (e) {
      if (!active()) return;
      log('share: refused, ${ApiException.from(e).code}');
      _failed.add((item, ShareFailed(ApiException.from(e).code)));
    } finally {
      _sending = false;
      if (generation == _generation) {
        _inFlight = null;
        _save();
      } else {
        _deleteCopy(item);
      }
      // A second share may have arrived while this one was sending: send it too.
      if (_queue.isNotEmpty && _auth.status == AuthStatus.signedIn) {
        unawaited(_maybeSend());
      } else if (_failed.isNotEmpty && active()) {
        final (item, why) = _failed.firstWhere(
          (f) => f.$2.canRetry,
          orElse: () => _failed.last,
        );
        _last = item;
        _set(why, show: true);
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _auth.removeListener(_maybeSend);
    _sub?.cancel();
    super.dispose();
  }
}
