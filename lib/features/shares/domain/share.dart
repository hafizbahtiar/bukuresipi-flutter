import 'caption_reader.dart';

/// A post the user shared, as the API reads it. [status]: pending | processing | done | failed.
/// [kind]: unknown | restaurant | recipe | other.
class Share {
  const Share({
    required this.id,
    required this.status,
    required this.kind,
    this.placeId,
    this.recipeId,
    this.gaps = const [],
    this.error,
    this.platform,
    this.attempts = 0,
    this.url,
    this.canRetry = true,
  });

  final String id;
  final String status;
  final String kind;
  final String? placeId;
  final String? recipeId;
  final List<String> gaps;
  final String? error;

  /// tiktok | instagram | facebook | youtube | google_maps | web; null = a screenshot.
  final String? platform;

  /// Read attempts so far (the server tries up to 3 times).
  final int attempts;

  /// The shared link; null = a screenshot. A retry reads its caption on the phone again (see [phoneReadSite]).
  final String? url;

  /// The API would take a retry (failed or unreadable, runs left). An older API sends none: true, as before.
  final bool canRetry;

  /// Tries the API makes in a round; a retry starts another (bukuresipi-hono pipeline.ts MAX_ATTEMPTS).
  static const triesPerRound = 3;

  /// TikTok, Facebook, Threads, Instagram: the round's first try only waits for the caption the phone reads.
  bool get _waitsForPhone =>
      url != null && phoneReadSite(Uri.tryParse(url!)?.host ?? '') != null;

  /// The try the user sees, counted in this round, not since the share was made (a retry would show "4 of 3"); a
  /// phone-read share's wait for its caption is not counted. [tries]: how many there are in the round.
  ({int attempt, int tries}) get visibleTry {
    final round = attempts == 0 ? 0 : (attempts - 1) % triesPerRound + 1;
    final waits = _waitsForPhone ? 1 : 0;
    return (
      attempt: (round - waits).clamp(0, triesPerRound),
      tries: triesPerRound - waits,
    );
  }

  bool get waitingForCaption =>
      _waitsForPhone && status == 'pending' && error == 'unreadable';

  // A pending row still carries the previous attempt number until the next claim.
  bool get retrying =>
      status == 'processing' && error != 'quota' && visibleTry.attempt > 1;

  bool get isFinished => status == 'done' || status == 'failed';

  /// Finished without anything read from it (the book says so, with a hint to share a screenshot).
  /// Why it stopped: the server's error code, else its gaps ("unreadable").
  String get reason => error ?? gaps.join(', ');

  bool get couldNotRead =>
      status == 'failed' ||
      (status == 'done' &&
          (gaps.contains('unreadable') ||
              gaps.contains('recipe_import_not_built')));

  /// Read fine, but the post holds neither a recipe nor a place to eat.
  bool get nothingFound =>
      status == 'done' && placeId == null && recipeId == null && !couldNotRead;
}
