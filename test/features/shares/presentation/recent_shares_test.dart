import 'dart:async';

import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/features/shares/domain/share.dart';
import 'package:bukuresipi_flutter/features/shares/presentation/recent_shares.dart';
import 'package:flutter_test/flutter_test.dart';

import 'share_intake_test.dart' show FakeCaptions, FakeShares;

Share s(String id, String status, {List<String> gaps = const []}) => Share(
  id: id,
  status: status,
  kind: 'restaurant',
  gaps: gaps,
  placeId: status == 'done' ? 'r-$id' : null,
);

/// Each poll waits for the test to answer it; a removal can wait or fail.
class GatedShares extends FakeShares {
  final polls = <Completer<List<Share>>>[];
  Completer<void>? dismissGate;
  Object? dismissError;

  @override
  Future<List<Share>> recent() {
    recentReads++;
    return (polls..add(Completer<List<Share>>())).last.future;
  }

  @override
  Future<void> dismiss(String id) async {
    await dismissGate?.future;
    if (dismissError != null) throw dismissError!;
    dismissed.add(id);
  }
}

void main() {
  for (final clear in [true, false]) {
    test(
      'two quick retries coalesce and a late read stops on ${clear ? "clear" : "dispose"}',
      () async {
        final repo = FakeShares()
          ..recentList = [
            const Share(
              id: 'a',
              status: 'failed',
              kind: 'unknown',
              url: 'https://instagram.com/p/a/',
            ),
          ];
        final reader = FakeCaptions()
          ..gate = Completer<void>()
          ..caption = 'Nasi';
        final recent = RecentShares(
          repo,
          onFinished: () async {},
          captions: reader,
        );
        await recent.load();
        await Future.wait([recent.retry('a'), recent.retry('a')]);
        expect(repo.retried, ['a']);
        expect(reader.asked, hasLength(1));
        if (clear) {
          recent.clear();
        } else {
          recent.dispose();
        }
        reader.gate!.complete();
        await Future<void>.delayed(Duration.zero);
        expect(repo.added, isEmpty);
      },
    );
  }

  test('shares still being read and failed ones are listed; a share that finishes reloads the book', () async {
    final repo = FakeShares()
      ..recentList = [s('a', 'processing'), s('b', 'failed'), s('c', 'done')];
    var reloads = 0;
    final recent = RecentShares(
      repo,
      onFinished: () async => reloads++,
      every: const Duration(hours: 1),
    );
    await recent.load();
    expect(recent.reading.map((x) => x.id), ['a']);
    expect(recent.failed.map((x) => x.id), ['b']);
    expect(reloads, 0);

    repo.recentList = [s('a', 'done'), s('b', 'failed'), s('c', 'done')];
    await recent.load();
    expect(recent.reading, isEmpty);
    expect(reloads, 1);
    recent.dispose();
  });

  testWidgets(
    'a share still reading after two minutes is asked 6x less; a new share goes back to quick',
    (t) async {
      final repo = FakeShares()..recentList = [s('a', 'pending')];
      final recent = RecentShares(
        repo,
        onFinished: () async {},
        every: const Duration(seconds: 5),
      );
      await recent.load();
      for (var i = 0; i < 24; i++) {
        await t.pump(const Duration(seconds: 5));
      }
      final quick = repo.recentReads;
      await t.pump(const Duration(seconds: 25));
      expect(repo.recentReads, quick);
      await t.pump(const Duration(seconds: 5));
      expect(repo.recentReads, quick + 1);

      repo.recentList = [s('a', 'pending'), s('b', 'pending')];
      await recent.load();
      final fresh = repo.recentReads;
      await t.pump(const Duration(seconds: 5));
      expect(repo.recentReads, fresh + 1);
      recent.dispose();
    },
  );

  test('a failed share can be retried and dismissed', () async {
    final repo = FakeShares()..recentList = [s('a', 'failed')];
    final recent = RecentShares(repo, onFinished: () async {});
    await recent.load();
    expect(recent.failed.map((x) => x.id), ['a']);

    await recent.retry('a');
    expect(repo.retried, ['a']);
    expect(repo.recentReads, 2);

    await recent.dismiss('a');
    expect(repo.dismissed, ['a']);
    expect(recent.failed, isEmpty);
    recent.dispose();
  });

  test('retrying a TikTok, Facebook or Threads share reads its caption on the phone again and sends it', () async {
    const tiktok = 'https://www.tiktok.com/@makan/video/1';
    const web = 'https://example.com/resepi';
    final repo = FakeShares()
      ..recentList = [
        Share(id: 'a', status: 'failed', kind: 'unknown', url: tiktok),
        Share(id: 'b', status: 'failed', kind: 'unknown', url: web),
        const Share(id: 'c', status: 'failed', kind: 'unknown'),
      ];
    final captions = FakeCaptions()..caption = '  Nasi lemak Kg Baru  ';
    final recent = RecentShares(
      repo,
      onFinished: () async {},
      captions: captions,
    );
    await recent.load();

    await recent.retry('a');
    await recent.retry('b'); // the API reads other sites itself
    await recent.retry('c'); // a screenshot has no link
    await pumpEventQueue();
    expect(repo.retried, ['a', 'b', 'c']);
    expect(captions.asked, [tiktok]);
    expect(repo.added, [('a', 'Nasi lemak Kg Baru')]);
    recent.dispose();
  });

  test('a refused retry reads no caption', () async {
    final repo = FakeShares()
      ..recentList = [
        Share(
          id: 'a',
          status: 'failed',
          kind: 'unknown',
          url: 'https://www.facebook.com/share/r/x',
        ),
      ]
      ..retryError = Exception('not_found');
    final captions = FakeCaptions()..caption = 'x';
    final recent = RecentShares(
      repo,
      onFinished: () async {},
      captions: captions,
    );
    await recent.load();
    await expectLater(recent.retry('a'), throwsException);
    await pumpEventQueue();
    expect(captions.asked, isEmpty);
    recent.dispose();
  });

  test('a post the API could not read counts as failed', () async {
    final repo = FakeShares()
      ..recentList = [
        s('a', 'done', gaps: ['unreadable']),
      ];
    final recent = RecentShares(repo, onFinished: () async {});
    await recent.load();
    expect(recent.failed.map((x) => x.id), ['a']);
    recent.dispose();
  });

  test('a finished share marks its restaurant as fresh (the book highlights it); a post with nothing in it is listed', () async {
    final repo = FakeShares()..recentList = [s('a', 'processing')];
    final recent = RecentShares(
      repo,
      onFinished: () async {},
      every: const Duration(hours: 1),
    );
    await recent.load();
    expect(recent.isFresh('r-a'), isFalse);
    repo.recentList = [
      s('a', 'done'),
      const Share(id: 'z', status: 'done', kind: 'other'),
    ];
    await recent.load();
    expect(recent.isFresh('r-a'), isTrue);
    expect(recent.failed.map((x) => x.id), ['z']);
    expect(recent.failed.single.nothingFound, isTrue);
    recent.dispose();
  });

  group('a removed share', () {
    late GatedShares repo;
    late RecentShares recent;
    List<String> ids() => [
      for (final x in recent.reading) '${x.id}:${x.status}',
    ];

    /// Shows [shares] through one answered poll.
    Future<void> answer(List<Share> shares) async {
      final load = recent.load();
      repo.polls.last.complete(shares);
      await load;
    }

    setUp(() async {
      repo = GatedShares();
      recent = RecentShares(
        repo,
        onFinished: () async {},
        every: const Duration(hours: 1),
      );
      await answer([s('a', 'pending'), s('b', 'pending')]);
    });
    tearDown(() => recent.dispose());

    test('stays gone when a poll from before the removal lands after it; other rows still update', () async {
      final stale = recent.load();
      await recent.dismiss('a');
      expect(ids(), ['b:pending']);
      repo.polls.last.complete([s('a', 'pending'), s('b', 'processing')]);
      await stale;
      expect(ids(), ['b:processing']);
    });

    test('stays gone through several overlapping stale polls', () async {
      final first = recent.load();
      final firstPoll = repo.polls.last;
      final second = recent.load();
      await recent.dismiss('a');
      repo.polls.last.complete([s('a', 'pending'), s('b', 'pending')]);
      firstPoll.complete([s('a', 'pending'), s('b', 'pending')]);
      await Future.wait([first, second]);
      expect(ids(), ['b:pending']);
    });

    test('is still listed when the removal failed', () async {
      repo.dismissError = const ApiException('server_error', status: 500);
      await expectLater(recent.dismiss('a'), throwsA(isA<ApiException>()));
      await answer([s('a', 'pending'), s('b', 'pending')]);
      expect(ids(), ['a:pending', 'b:pending']);
    });

    test('claimed meanwhile (404): reloaded quietly and shown as processing, not hidden', () async {
      repo.dismissError = const ApiException('not_found', status: 404);
      final removal = recent.dismiss('a');
      await pumpEventQueue();
      repo.polls.last.complete([s('a', 'processing'), s('b', 'pending')]);
      await removal;
      expect(ids(), ['a:processing', 'b:pending']);
      expect(repo.dismissed, isEmpty);
    });

    test('is forgotten on sign-out (clear)', () async {
      await recent.dismiss('a');
      recent.clear();
      await answer([s('a', 'pending')]);
      expect(ids(), ['a:pending']);
    });

    test('an old account\'s removal finishing after the switch changes nothing for the new one', () async {
      repo.dismissGate = Completer<void>();
      final removal = recent.dismiss('a');
      recent.clear();
      await answer([s('a', 'pending'), s('c', 'pending')]);
      repo.dismissGate!.complete();
      await removal;
      expect(ids(), ['a:pending', 'c:pending']);
      await answer([s('a', 'pending'), s('c', 'pending')]);
      expect(ids(), ['a:pending', 'c:pending']);
    });
  });
}
