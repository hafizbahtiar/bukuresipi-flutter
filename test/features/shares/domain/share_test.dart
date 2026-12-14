import 'package:bukuresipi_flutter/features/shares/domain/share.dart';
import 'package:flutter_test/flutter_test.dart';

Share at(
  int attempts, {
  String status = 'processing',
  String? error,
  String? url = 'https://example.com/resepi',
}) => Share(
  id: 's',
  status: status,
  kind: 'unknown',
  attempts: attempts,
  error: error,
  url: url,
);

void main() {
  test('no negative attempts, quota retries or hidden legacy retry', () {
    const url = 'https://www.instagram.com/p/a/';
    expect(at(3, status: 'pending').retrying, isFalse);
    expect(
      at(2, status: 'pending', error: 'unreadable', url: url).waitingForCaption,
      isTrue,
    );
    expect(at(0, url: url).visibleTry.attempt, 0);
    expect(at(2, error: 'quota', status: 'pending').retrying, isFalse);
    expect(at(6, status: 'failed').retrying, isFalse);
    expect(at(4, url: url).retrying, isFalse);
    expect(at(5, url: url).visibleTry, (attempt: 1, tries: 2));
    expect(at(6, url: url).visibleTry, (attempt: 2, tries: 2));
    const legacy = Share(
      id: 's',
      status: 'done',
      kind: 'recipe',
      gaps: ['recipe_import_not_built'],
    );
    expect(legacy.couldNotRead, isTrue);
    expect(legacy.nothingFound, isFalse);
  });
  test(
    'tries are counted per round of 3, so a retried share never shows "4 of 3"',
    () {
      expect(at(1).retrying, isFalse);
      expect(at(2).visibleTry, (attempt: 2, tries: 3));
      expect(at(2).retrying, isTrue);
      expect(at(4).retrying, isFalse); // a retry's first try
      expect(at(5).visibleTry, (attempt: 2, tries: 3));
      expect(at(6).visibleTry, (attempt: 3, tries: 3));
      expect(at(2, url: null).retrying, isTrue); // a screenshot
    },
  );

  test('a TikTok, Facebook, Threads or Instagram share waiting for the phone\'s caption is not "trying again"', () {
    const tiktok = 'https://www.tiktok.com/@a/video/1';
    // The usual path: try 1 waits for the caption, try 2 reads it.
    expect(at(2, url: tiktok).retrying, isFalse);
    expect(
      at(2, url: tiktok, status: 'pending', error: 'unreadable').retrying,
      isFalse,
    );
    // A real second try, after try 2 failed.
    expect(at(3, url: tiktok).visibleTry, (attempt: 2, tries: 2));
    expect(at(3, url: tiktok).retrying, isTrue);
    expect(
      at(
        3,
        url: 'https://www.instagram.com/reel/A/',
        status: 'pending',
        error: 'unreadable',
      ).retrying,
      isFalse,
    );
  });
}
