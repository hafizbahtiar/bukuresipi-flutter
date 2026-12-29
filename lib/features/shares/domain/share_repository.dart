import 'dart:typed_data';

import 'share.dart';

/// Sending shared posts to the API. Every method throws ApiException (core/network) on failure.
abstract interface class ShareRepository {
  /// Returns the share id; the API reads the post in the background (poll [get]). [caption]: what the phone read
  /// from the post, for sites the API cannot read itself.
  /// [done]: answered at once from an earlier read of the same post (nothing left to read).
  Future<({String id, bool done})> submitLink(String url, {String? caption});

  /// A screenshot or photo: JPG, PNG or WebP up to 5 MB.
  /// [active] false once the photo is ready (signed out meanwhile): not sent, it would go as the next account.
  Future<String> submitImage(String path, {bool Function()? active});

  Future<Share> get(String id);

  /// Reads a failed/unreadable share again (it goes back to pending).
  Future<void> retry(String id);

  /// The caption the phone read, sent after the link (PUT /shares/:id/caption): the API uses it when it cannot read
  /// the post itself. A share already read keeps its result.
  Future<void> addCaption(String id, String caption);

  /// Takes a failed/unreadable share off the list.
  Future<void> dismiss(String id);

  /// The share's screenshot, else its post thumbnail; null = none.
  Future<Uint8List?> image(String id, {bool small = false});

  /// The user's shares from the last 24 h, newest first.
  Future<List<Share>> recent();
}
