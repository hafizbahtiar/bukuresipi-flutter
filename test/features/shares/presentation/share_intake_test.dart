import 'dart:async';
import 'dart:io';

import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/features/auth/domain/user.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/shares/domain/caption_reader.dart';
import 'package:bukuresipi_flutter/features/shares/domain/share.dart';
import 'package:bukuresipi_flutter/features/shares/domain/share_repository.dart';
import 'package:bukuresipi_flutter/features/shares/presentation/share_intake.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../fakes.dart';

class FakeShares implements ShareRepository {
  final sent = <String>[];
  final captions = <String?>[];
  Object? error;
  Completer<void>? gate;

  /// Thrown once [gate] opens: a send that fails on the way.
  Object? lateError;

  /// The API answered from an earlier read of the post.
  bool reused = false;

  @override
  Future<({String id, bool done})> submitLink(
    String url, {
    String? caption,
  }) async {
    if (error != null) throw error!;
    await gate?.future;
    if (lateError != null) throw lateError!;
    sent.add('link:$url');
    captions.add(caption);
    return (id: 'share-1', done: reused);
  }

  @override
  Future<String> submitImage(String path, {bool Function()? active}) async {
    if (error != null) throw error!;
    await gate?.future;
    if (lateError != null) throw lateError!;
    sent.add('image:$path');
    return 'share-2';
  }

  @override
  Future<Share> get(String id) async => throw UnimplementedError();

  List<Share> recentList = [];
  int recentReads = 0;
  final retried = <String>[];
  final dismissed = <String>[];

  Object? retryError;

  @override
  Future<void> retry(String id) async {
    if (retryError != null) throw retryError!;
    retried.add(id);
  }

  /// (share id, caption) sent after the link.
  final added = <(String, String)>[];
  @override
  Future<void> addCaption(String id, String caption) async {
    captionCalls++;
    if (captionErrors.isNotEmpty) throw captionErrors.removeAt(0);
    added.add((id, caption));
  }

  /// Thrown by the next addCaption calls, one each, in order.
  final captionErrors = <Object>[];
  int captionCalls = 0;

  @override
  Future<void> dismiss(String id) async => dismissed.add(id);

  Uint8List? imageBytes;
  @override
  Future<Uint8List?> image(String id, {bool small = false}) async {
    if (!small && fullGate != null) await fullGate!.future;
    imagesAsked.add((id, small));
    return small ? imageBytes : fullBytes ?? imageBytes;
  }

  /// The full photo when it differs from the small copy ([imageBytes]); [fullGate] holds it back.
  Uint8List? fullBytes;
  Completer<void>? fullGate;
  final imagesAsked = <(String, bool)>[];

  @override
  Future<List<Share>> recent() async {
    recentReads++;
    return recentList;
  }
}

class FakeCaptions implements CaptionReader {
  String? caption;
  Completer<void>? gate;
  final asked = <String>[];

  @override
  Future<String?> read(String url) async {
    asked.add(url);
    await gate?.future;
    return caption;
  }
}

class ThrowingReader implements CaptionReader {
  @override
  Future<String?> read(String url) => throw StateError('unavailable');
}

class FakeIncoming implements IncomingShares {
  final controller = StreamController<List<Incoming>>.broadcast();
  List<Incoming> first = const [];

  @override
  Future<List<Incoming>> initial() async => first;
  @override
  Stream<List<Incoming>> get stream => controller.stream;
  @override
  void reset() {}
}

void main() {
  test('firstLink finds the https link inside shared text', () {
    expect(
      firstLink('Tengok ni! https://vt.tiktok.com/ZS123/ sedap'),
      'https://vt.tiktok.com/ZS123/',
    );
    expect(firstLink('https://youtu.be/abc.'), 'https://youtu.be/abc');
    expect(firstLink('no link here'), isNull);
    expect(firstLink('http://insecure.example.com'), isNull);
  });

  late FakeShares shares;
  late FakeIncoming incoming;
  late FakeCaptions captions;
  late _Accounts authRepo;
  late AuthController auth;
  late List<String> shown;

  Future<ShareIntake> start({bool signedIn = true}) async {
    shares = FakeShares();
    incoming = FakeIncoming();
    captions = FakeCaptions();
    authRepo = _Accounts()..session = signedIn;
    auth = AuthController(authRepo);
    await auth.restore();
    shown = [];
    final intake = ShareIntake(incoming, shares, auth, captions)
      ..onShow = () => shown.add('show');
    await intake.start();
    return intake;
  }

  Future<void> share(List<Incoming> items) async {
    incoming.controller.add(items);
    await Future<void>.delayed(Duration.zero);
  }

  test('signed in: a shared link is sent and its share id kept', () async {
    final intake = await start();
    await share([
      const Incoming.text('Cuba resipi ni https://www.instagram.com/p/xyz/'),
    ]);
    expect(shares.sent, ['link:https://www.instagram.com/p/xyz/']);
    expect(
      intake.state,
      isA<ShareAccepted>().having((s) => s.id, 'id', 'share-1'),
    );
    expect(shown, isNotEmpty);
  });

  test(
    'two shares arriving while the first is sending are both sent',
    () async {
      final intake = await start();
      final gate = Completer<void>();
      shares.gate = gate;
      await share([const Incoming.text('https://www.tiktok.com/@a/video/1')]);
      expect(shares.sent, isEmpty);
      await share([const Incoming.text('https://www.tiktok.com/@a/video/2')]);
      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(shares.sent, [
        'link:https://www.tiktok.com/@a/video/1',
        'link:https://www.tiktok.com/@a/video/2',
      ]);
      expect(intake.state, isA<ShareAccepted>());
    },
  );

  test('a share from the + sheet stays in the app; one from another app goes back to it', () async {
    final intake = await start();
    intake.add(const Incoming.text('https://www.instagram.com/p/xyz/'));
    await Future<void>.delayed(Duration.zero);
    expect(intake.state, isA<ShareAccepted>());
    expect(intake.fromApp, isTrue);
    await share([const Incoming.text('https://www.instagram.com/p/abc/')]);
    expect(intake.fromApp, isFalse);
  });

  test('a shared image is uploaded', () async {
    await start();
    await share([const Incoming.image('/tmp/shot.jpg')]);
    expect(shares.sent, ['image:/tmp/shot.jpg']);
  });

  test(
    'signed out: the share waits, then goes out right after sign in',
    () async {
      final intake = await start(signedIn: false);
      await share([const Incoming.text('https://www.tiktok.com/@a/video/1')]);
      expect(shares.sent, isEmpty);
      expect(intake.state, isA<ShareWaitingForLogin>());
      await auth.login('a@example.com', 'pw');
      await Future<void>.delayed(Duration.zero);
      expect(shares.sent, ['link:https://www.tiktok.com/@a/video/1']);
    },
  );

  test(
    'our own email links are not sent as shares in URL or text form',
    () async {
      final intake = await start();
      await share([
        const Incoming.url('https://BUKURESIPI.com/auth/reset?token=x'),
        const Incoming.text(
          'Verify your email: https://www.bukuresipi.com/auth/verify?token=y',
        ),
      ]);
      expect(shares.sent, isEmpty);
      expect(intake.state, isA<ShareIdle>());
      expect(shown, isEmpty);

      await share([
        const Incoming.text('Share this https://www.instagram.com/p/xyz/'),
      ]);
      expect(shares.sent, ['link:https://www.instagram.com/p/xyz/']);
      expect(intake.state, isA<ShareAccepted>());
      expect(shown, isNotEmpty);
    },
  );

  test('text without a link says so and sends nothing', () async {
    final intake = await start();
    await share([const Incoming.text('just words')]);
    expect(shares.sent, isEmpty);
    expect(
      intake.state,
      isA<ShareFailed>().having((s) => s.code, 'code', 'no_link'),
    );
  });

  test('the API refusing (daily limit) is shown, not thrown', () async {
    final intake = await start();
    shares.error = const ApiException('daily_limit', status: 429);
    await share([const Incoming.text('https://www.facebook.com/x/posts/1')]);
    expect(
      intake.state,
      isA<ShareFailed>().having((s) => s.code, 'code', 'daily_limit'),
    );
  });

  test('a TikTok link goes out at once; the caption the phone reads follows, without holding the share up', () async {
    final intake = await start();
    captions
      ..caption = 'Resepi ayam masak merah'
      ..gate = Completer<void>(); // the WebView is still loading the post
    await share([const Incoming.text('https://vt.tiktok.com/ZS1/')]);
    expect(shares.sent, ['link:https://vt.tiktok.com/ZS1/']);
    expect(shares.captions, [null]);
    expect(intake.state, isA<ShareAccepted>()); // not "Sending" for 12 s
    expect(shares.added, isEmpty);
    captions.gate!.complete();
    await Future<void>.delayed(Duration.zero);
    expect(shares.added, [('share-1', 'Resepi ayam masak merah')]);
  });

  test('Facebook and Threads links are read on the phone too (Meta refuses the server); not lookalike hosts', () async {
    await start();
    captions.caption = 'Ada gang Rawang sini ke. 📍 Ah Tender Fish N Chip';
    await share([
      const Incoming.text('https://www.facebook.com/share/r/1HVbEJjdmp/'),
    ]);
    await share([const Incoming.text('https://fb.watch/abc/')]);
    await share([const Incoming.text('https://www.threads.com/@a/post/1')]);
    expect(captions.asked, [
      'https://www.facebook.com/share/r/1HVbEJjdmp/',
      'https://fb.watch/abc/',
      'https://www.threads.com/@a/post/1',
    ]);
    expect(shares.added, hasLength(3));
    expect(phoneReadSite('notfacebook.com'), isNull);
    expect(phoneReadSite('m.facebook.com'), 'facebook');
    expect(phoneReadSite('www.instagram.com'), 'instagram');
    expect(phoneReadSite('notinstagram.com'), isNull);
  });

  test(
    'other links are sent as they are (no page load on the phone)',
    () async {
      await start();
      await share([const Incoming.text('https://www.youtube.com/watch?v=1')]);
      expect(captions.asked, isEmpty);
      expect(shares.captions, [null]);
    },
  );

  test(
    'a post the API already read (reused) is not loaded on the phone',
    () async {
      await start();
      shares.reused = true;
      captions.caption = 'Resepi ayam masak merah';
      await share([const Incoming.text('https://www.tiktok.com/@a/video/1')]);
      expect(captions.asked, isEmpty);
      expect(shares.added, isEmpty);
    },
  );

  test('captions are read one page at a time', () async {
    await start();
    captions
      ..caption = 'Ah Tender'
      ..gate = Completer<void>();
    await share([const Incoming.text('https://www.tiktok.com/@a/video/1')]);
    await share([const Incoming.text('https://www.tiktok.com/@a/video/2')]);
    await Future<void>.delayed(Duration.zero);
    expect(shares.sent, hasLength(2)); // both links went at once
    expect(captions.asked, [
      'https://www.tiktok.com/@a/video/1',
    ]); // the second page waits
    captions.gate!.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(captions.asked, hasLength(2));
    expect(shares.added, hasLength(2));
  });

  test(
    'a caption the phone could not read: the link is sent, nothing follows',
    () async {
      await start();
      await share([const Incoming.text('https://www.tiktok.com/@a/video/1')]);
      expect(shares.sent, ['link:https://www.tiktok.com/@a/video/1']);
      expect(shares.added, isEmpty);
    },
  );

  for (final logout in [true, false]) {
    test('a pending read stops on ${logout ? "logout" : "dispose"}', () async {
      final intake = await start();
      captions
        ..caption = 'Nasi lemak'
        ..gate = Completer<void>();
      await share([const Incoming.text('https://instagram.com/p/a/')]);
      expect(captions.asked, hasLength(1));
      if (logout) {
        await auth.logout();
      } else {
        intake.dispose();
      }
      captions.gate!.complete();
      await Future<void>.delayed(Duration.zero);
      expect(shares.captionCalls, 0);
    });
  }

  test('logout and direct account changes clear browser data after any active read', () async {
    final intake = await start();
    final events = <String>[];
    bindShareSession(
      auth,
      captions,
      clearRecent: () => events.add('recent'),
      clearBrowser: () async {
        events.add('browser');
      },
    );
    await auth.restore();
    expect(events, isEmpty);
    captions
      ..caption = 'private'
      ..gate = Completer<void>();
    await share([const Incoming.text('https://instagram.com/p/a/')]);
    authRepo.meResult = const User(
      id: 'second',
      email: 'b@example.org',
      name: null,
      role: 'user',
      lang: 'en',
      emailVerified: true,
    );
    await auth.restore();
    expect(events, ['recent']);
    captions.gate!.complete();
    await Future<void>.delayed(Duration.zero);
    expect(events, ['recent', 'browser']);
    expect(shares.captionCalls, 0);
    await auth.logout();
    await Future<void>.delayed(Duration.zero);
    expect(events, ['recent', 'browser', 'recent', 'browser']);
    intake.dispose();
  });

  group('signing out', () {
    const userB = User(
      id: 'u-b',
      email: 'b@example.org',
      name: null,
      role: 'user',
      lang: 'en',
      emailVerified: true,
    );
    const one = Incoming.url('https://a.com/1');
    const two = Incoming.url('https://a.com/2');

    Future<void> signInAsB() async {
      authRepo.next = userB;
      await auth.login('b@example.org', 'pw');
      expect(auth.user?.id, 'u-b');
      await pumpEventQueue();
    }

    for (final (how, end) in <(String, Future<void> Function())>[
      ('sign-out', () => auth.logout()),
      ('a session ended elsewhere', () => auth.sessionEnded()),
      ('a deleted account', () => auth.deleteAccount('a@example.com', 'pw')),
    ]) {
      test(
        '$how: a waiting link and photo are never sent as the next account',
        () async {
          final intake = await start();
          shares.gate = Completer();
          await share([one, two, const Incoming.image('/tmp/shot.jpg')]);
          await end();
          final (state, item) = (intake.state, intake.current);
          await signInAsB();
          shares.gate!.complete();
          await pumpEventQueue();
          expect(shares.sent, ['link:https://a.com/1']); // A's own request
          expect(state, isA<ShareIdle>());
          expect(item, isNull);
          expect(intake.state, isA<ShareIdle>());
        },
      );
    }

    /// The app opens on a share while the session is still being checked (no saved user).
    Future<(ShareIntake, AuthController, _SlowMe, Future<void>)> open() async {
      await start(signedIn: false);
      final repo = _SlowMe()..session = true;
      final slow = AuthController(repo);
      final launch = slow.restore();
      incoming.first = [one];
      final intake = ShareIntake(incoming, shares, slow, captions);
      await intake.start();
      return (intake, slow, repo, launch);
    }

    test(
      'opened with the session already gone: its share is dropped',
      () async {
        final (intake, slow, repo, launch) = await open();
        repo
          ..session = false
          ..answer.completeError(
            const ApiException('unauthorized', status: 401),
          );
        await launch;
        expect(slow.status, AuthStatus.signedOut);
        final state = intake.state;
        await slow.login('b@example.org', 'pw');
        await pumpEventQueue();
        expect(shares.sent, isEmpty);
        expect(state, isA<ShareIdle>());
      },
    );

    test(
      'opened signed in: its share is sent once the profile is known',
      () async {
        final (intake, _, repo, launch) = await open();
        repo.answer.complete(testUser);
        await launch;
        await pumpEventQueue();
        expect(shares.sent, ['link:https://a.com/1']);
        expect(intake.state, isA<ShareAccepted>());
      },
    );

    test('a share made before sign-in stays through a sign-out', () async {
      final intake = await start(signedIn: false);
      await share([one, two]);
      shares.gate = Completer();
      await auth.login('a@example.com', 'pw'); // one is on its way, two waits
      await share([const Incoming.url('https://a.com/3')]); // A's own
      await auth.logout();
      final (state, item) = (intake.state, intake.current);
      shares.gate!.complete();
      await pumpEventQueue();
      shares.sent.clear();
      await signInAsB();
      expect(shares.sent, ['link:https://a.com/2']);
      expect(state, isA<ShareWaitingForLogin>());
      expect(item?.value, 'https://a.com/2');
    });

    for (final early in [true, false]) {
      test(
        'a send that fails ${early ? 'before' : 'after'} the sign-out is not '
        'sent again by the next account',
        () async {
          final intake = await start();
          shares
            ..gate = Completer()
            ..lateError = const ApiException(ApiException.network);
          await share([one]);
          if (early) {
            shares.gate!.complete();
            await pumpEventQueue();
            expect(intake.state, isA<ShareFailed>());
          }
          await auth.logout();
          if (!early) shares.gate!.complete();
          await pumpEventQueue();
          shares
            ..gate = null
            ..lateError = null;
          await signInAsB();
          intake.retry();
          await pumpEventQueue();
          expect(shares.sent, isEmpty);
          expect(intake.current, isNull);
        },
      );
    }

    group('the app closed and opened again', () {
      late SharedPreferences prefs;
      late File photo;
      setUp(() async {
        SharedPreferences.setMockInitialValues({});
        prefs = await SharedPreferences.getInstance();
        final dir = Directory.systemTemp.createTempSync('restart');
        addTearDown(() => dir.deleteSync(recursive: true));
        photo = File('${dir.path}/shot.jpg')..createSync();
      });

      /// A new run of the app on the same phone. [as] null = no session.
      Future<ShareIntake> open(User? as) async {
        shares = FakeShares();
        incoming = FakeIncoming();
        captions = FakeCaptions();
        authRepo = _Accounts()
          ..session = as != null
          ..cached = as
          ..meResult = as;
        auth = AuthController(authRepo);
        await auth.restore();
        final intake = ShareIntake(incoming, shares, auth, captions, prefs);
        addTearDown(intake.dispose);
        return intake;
      }

      test(
        'signed in: what waited (on its way, queued, offline) is sent, once',
        () async {
          var intake = await open(testUser);
          await intake.start();
          shares.error = const ApiException(ApiException.network);
          await share([one]); // offline
          shares
            ..error = null
            ..gate = Completer();
          await share([
            two,
            Incoming.image(photo.path),
          ]); // killed while sending

          intake = await open(testUser);
          await intake.start();
          await pumpEventQueue();
          expect(
            shares.sent,
            unorderedEquals([
              'link:https://a.com/1',
              'link:https://a.com/2',
              'image:${photo.path}',
            ]),
          );
          expect(intake.fromApp, isTrue); // the app does not close itself after

          await (await open(testUser)).start();
          await pumpEventQueue();
          expect(shares.sent, isEmpty);
        },
      );

      test('the session is gone: A\'s are dropped, one made before sign-in is '
          'sent', () async {
        var intake = await open(null);
        await intake.start();
        await share([one, two]);
        shares.gate = Completer();
        await auth.login('a@example.com', 'pw');
        await share([const Incoming.url('https://a.com/3')]);

        intake = await open(null);
        await intake.start();
        expect(intake.state, isA<ShareWaitingForLogin>());
        await signInAsB();
        expect(shares.sent, ['link:https://a.com/2']);
      });

      test('signed out: nothing of it is left on the phone', () async {
        final intake = await open(testUser);
        await intake.start();
        shares.gate = Completer();
        await share([one, two]);
        expect(prefs.getKeys(), isNotEmpty);
        await auth.logout();
        await pumpEventQueue();
        expect(prefs.getKeys(), isEmpty);
      });

      test('a saved queue that cannot be read is ignored', () async {
        await prefs.setString('waiting_shares', '[["url"]]');
        final intake = await open(testUser);
        await intake.start();
        await share([one]);
        expect(shares.sent, ['link:https://a.com/1']);
      });
    });

    test('offline while signed in: the share is kept for Try again', () async {
      final intake = await start();
      shares.error = const ApiException(ApiException.network);
      await share([one]);
      await auth.refreshUser(); // the same person, a fresh profile
      shares.error = null;
      intake.retry();
      await pumpEventQueue();
      expect(shares.sent, ['link:https://a.com/1']);
    });

    test("the app's copies of dropped photos go; the user's own photo and one "
        'shared before sign-in stay', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final phone = Directory.systemTemp.createTempSync('phone');
      addTearDown(() => phone.deleteSync(recursive: true));
      final cache = Directory('${phone.path}/cache')..createSync();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => cache.path,
          );
      File photo(String name) =>
          File('${phone.path}/$name')..createSync(recursive: true);
      final sending = photo('cache/sending.jpg');
      final waiting = photo('cache/waiting.jpg');
      final picked = photo('cache/scaled_picked.jpg');
      // image_picker's full copy of the one above.
      final full = photo(
        'cache/0b8b1f5e-6d0e-4a55-9d39-0a1b2c3d4e5f/picked.jpg',
      );
      final original = photo('DCIM/original.jpg');
      final before = photo('cache/before.jpg');

      await start(signedIn: false);
      shares.gate = Completer();
      await share([
        const Incoming.url('https://a.com/0'),
        Incoming.image(before.path),
      ]);
      await auth.login('a@example.com', 'pw');
      await share([
        for (final f in [waiting, picked, original]) Incoming.image(f.path),
      ]);
      await auth.logout();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(
        [waiting, picked, full, original, before].map((f) => f.existsSync()),
        [false, false, false, true, true],
      );

      // One on its way at sign-out.
      shares.gate!.complete();
      await pumpEventQueue();
      shares.gate = Completer();
      await auth.login('a@example.com', 'pw');
      expect(before.existsSync(), isTrue); // being sent
      await share([Incoming.image(sending.path)]);
      await auth.logout();
      shares.gate!.complete();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect([before, sending].map((f) => f.existsSync()), [false, false]);
    });
  });

  group('sendPhoneCaption', () {
    const now = [Duration.zero, Duration.zero, Duration.zero];
    const url = 'https://www.tiktok.com/@a/video/1';

    test('a synchronous WebView error is best effort', () async {
      final repo = FakeShares();
      await sendPhoneCaption(ThrowingReader(), repo, 's', url);
      expect(repo.captionCalls, 0);
    });

    testWidgets('backoff releases the reader and cancellation stops retries', (
      t,
    ) async {
      final reader = FakeCaptions()..caption = 'Nasi';
      final repo = FakeShares()
        ..captionErrors.add(const ApiException('rate_limited', status: 429));
      var active = true;
      final first = sendPhoneCaption(
        reader,
        repo,
        'a',
        url,
        active: () => active,
      );
      await t.pump();
      final next = sendPhoneCaption(reader, repo, 'b', url);
      await t.pump();
      await next;
      expect(repo.added, [('b', 'Nasi')]);
      active = false;
      await t.pump(const Duration(seconds: 5));
      await first;
      expect(repo.captionCalls, 2);
    });

    testWidgets('429 and 5xx wait 5, 15 and 30 seconds, then stop', (t) async {
      final repo = FakeShares()
        ..captionErrors.addAll([
          const ApiException('rate_limited', status: 429),
          const ApiException('busy', status: 503),
          const ApiException(ApiException.network),
        ]);
      final done = sendPhoneCaption(
        FakeCaptions()..caption = 'Nasi',
        repo,
        'a',
        url,
      );
      await t.pump();
      var calls = 1;
      for (final seconds in [5, 15, 30]) {
        await t.pump(Duration(seconds: seconds - 1));
        expect(repo.captionCalls, calls);
        await t.pump(const Duration(seconds: 1));
        expect(repo.captionCalls, ++calls);
      }
      await done;
      expect(repo.added, [('a', 'Nasi')]);
    });

    test(
      'no connection or the API down: the caption is sent again until it lands',
      () async {
        final repo = FakeShares()
          ..captionErrors.addAll([
            const ApiException(ApiException.network),
            const ApiException('internal', status: 500),
          ]);
        final captions = FakeCaptions()..caption = 'Nasi lemak';
        await sendPhoneCaption(captions, repo, 's1', url, retryAfter: now);
        expect(repo.captionCalls, 3);
        expect(repo.added, [('s1', 'Nasi lemak')]);
      },
    );

    test('a refusal is not sent again; a connection that never comes back stops after the last wait', () async {
      final captions = FakeCaptions()..caption = 'Nasi lemak';
      final refused = FakeShares()
        ..captionErrors.add(const ApiException('not_found', status: 404));
      await sendPhoneCaption(captions, refused, 's1', url, retryAfter: now);
      expect(refused.captionCalls, 1);

      final offline = FakeShares()
        ..captionErrors.addAll(
          List.filled(10, const ApiException(ApiException.network)),
        );
      await sendPhoneCaption(captions, offline, 's1', url, retryAfter: now);
      expect(offline.captionCalls, 4); // the first send + one per wait
      expect(offline.added, isEmpty);
    });
  });

  test('two shared together, the first refused: said at the end, Try again sends that one', () async {
    final intake = await start();
    shares.error = const ApiException(ApiException.network);
    intake.addListener(() {
      if (intake.current?.value == 'https://b.com/2') shares.error = null;
    });
    await share([
      const Incoming.url('https://a.com/1'),
      const Incoming.url('https://b.com/2'),
    ]);
    expect(shares.sent, ['link:https://b.com/2']);
    expect(intake.state, isA<ShareFailed>());
    expect(intake.current?.value, 'https://a.com/1');
    intake.retry();
    await Future<void>.delayed(Duration.zero);
    expect(shares.sent, ['link:https://b.com/2', 'link:https://a.com/1']);
    expect(intake.state, isA<ShareAccepted>());
  });

  test('a screenshot sent instead of a refused link ends accepted', () async {
    final intake = await start();
    shares.error = const ApiException('story_link', status: 422);
    await share([const Incoming.text('https://www.instagram.com/stories/a/1')]);
    expect(intake.state, isA<ShareFailed>());
    shares.error = null;
    intake.add(const Incoming.image('/tmp/shot.jpg'));
    await Future<void>.delayed(Duration.zero);
    expect(intake.state, isA<ShareAccepted>());
  });
}

class _Accounts extends FakeAuthRepository {
  /// Who the next sign-in is.
  User next = testUser;
  @override
  Future<User> login(String email, String password) async {
    await super.login(email, password);
    return next;
  }
}

class _SlowMe extends FakeAuthRepository {
  final answer = Completer<User>();
  @override
  Future<User> me() => answer.future;
}
