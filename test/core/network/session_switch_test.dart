import 'dart:async';
import 'dart:convert';

import 'package:bukuresipi_flutter/core/network/api_client.dart';
import 'package:bukuresipi_flutter/core/storage/token_store.dart';
import 'package:bukuresipi_flutter/features/auth/data/auth_api.dart';
import 'package:bukuresipi_flutter/features/auth/data/auth_repository_impl.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/family/data/family_repository_impl.dart';
import 'package:bukuresipi_flutter/features/family/presentation/family_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes.dart';

/// Account A signs out and B signs in on the same phone while the server still works on A's request. The real
/// sign-in and network code, a fake server.
void main() {
  final userA = {...userJson, 'id': 'u-a', 'name': 'Aina'};
  final userB = {...userJson, 'id': 'u-b', 'name': 'Badrul'};
  const familyA = {
    'family': {
      'id': 'f-a',
      'name': 'Keluarga Aina',
      'role': 'owner',
      'members': <Object?>[],
    },
  };

  late MemoryTokenStore tokens;
  late SharedPreferences prefs;
  late FakeAdapter server;
  late ApiClient api;
  late AuthController auth;

  /// The answer to [slow] waits for this.
  late Completer<(int, Object?)> held;
  late String slow;

  Future<void> start({bool saved = true}) async {
    SharedPreferences.setMockInitialValues({
      if (saved) 'user': jsonEncode(userA),
    });
    prefs = await SharedPreferences.getInstance();
    tokens = MemoryTokenStore(const Tokens(access: 'a-1', refresh: 'a-r1'));
    held = Completer();
    server = FakeAdapter((o) {
      if (o.path == '/auth/login') {
        return (
          200,
          {'user': userB, 'accessToken': 'b-1', 'refreshToken': 'b-r1'},
        );
      }
      if (o.path == slow && !held.isCompleted) return held.future;
      if (o.path == '/auth/refresh') {
        return (200, {'accessToken': 'a-2', 'refreshToken': 'a-r2'});
      }
      return switch (o.headers['Authorization']) {
        'Bearer a-1' => (401, {'error': 'unauthorized'}),
        'Bearer a-2' => (200, {'user': userA}),
        'Bearer b-1' => (200, {'user': userB}),
        _ => (200, <String, Object?>{}),
      };
    });
    api = ApiClient(
      baseUrl: 'https://api.test',
      tokens: tokens,
      appVersion: '1.0.0',
      adapter: server,
    );
    auth = AuthController(AuthRepositoryImpl(AuthApi(api.dio), tokens, prefs));
    api.onSessionEnded = auth.sessionEnded;
  }

  Future<void> switchToB() async {
    await pumpEventQueue(); // A's request is with the server
    await auth.logout();
    await auth.login('b@example.com', 'password');
  }

  void expectB() {
    expect((auth.status, auth.user?.id), (AuthStatus.signedIn, 'u-b'));
    expect(jsonDecode(prefs.getString('user')!)['id'], 'u-b');
    expect(tokens.current?.refresh, 'b-r1');
  }

  test("A's late profile neither shows nor is saved over B's", () async {
    slow = '/auth/me';
    await start();
    final launch = auth.restore();
    await switchToB();
    held.complete((200, {'user': userA}));
    await launch;
    await pumpEventQueue();
    expectB();
  });

  for (final (name, path, answer) in [
    ('server error', '/auth/me', (500, {'error': 'internal'})),
    ('401', '/auth/me', (401, {'error': 'unauthorized'})),
    ('refused refresh', '/auth/refresh', (401, {'error': 'unauthorized'})),
  ]) {
    test("A's late failure ($name) leaves B signed in", () async {
      slow = path;
      await start(saved: false);
      final launch = auth.restore();
      await switchToB();
      held.complete(answer);
      await launch;
      await pumpEventQueue();
      expectB();
    });
  }

  test("A's write that got a 401 is not sent again as B", () async {
    slow = '/shopping';
    await start();
    final write = api.dio.post<Object?>('/shopping', data: {'text': 'Gula'});
    final failed = expectLater(write, throwsA(isA<DioException>()));
    await switchToB();
    held.complete((401, {'error': 'unauthorized'}));
    await failed;
    expect(
      server.requests
          .where((r) => r.path == '/shopping')
          .map((r) => r.headers['Authorization']),
      ['Bearer a-1'],
    );
    expectB();
  });

  test("A's late new password does not replace B's session", () async {
    slow = '/auth/change-password';
    await start();
    final change = auth.changePassword('old', 'new password');
    final failed = expectLater(change, throwsA(anything));
    await switchToB();
    held.complete((200, {'accessToken': 'a-9', 'refreshToken': 'a-r9'}));
    await failed;
    expectB();
  });

  test("A's late new family is not shown to B", () async {
    slow = '/family';
    await start();
    final family = FamilyController(FamilyRepositoryImpl(api.dio));
    final failed = expectLater(family.create('x'), throwsA(anything));
    await switchToB();
    family.clear(); // as bindSignOut does
    held.complete((201, familyA));
    await failed;
    expect(family.family, isNull);
  });

  test('one session: refreshed tokens and a new password keep it, so a slow '
      'answer still counts', () async {
    slow = '/family';
    await start();
    final family = FamilyController(FamilyRepositoryImpl(api.dio));
    final loading = family.load();
    await pumpEventQueue();
    await auth.restore(); // a-1 is refused, refreshed and sent again
    expect((tokens.current!.access, auth.user!.id), ('a-2', 'u-a'));
    held.complete((200, familyA));
    await loading;
    expect((family.family?.name, family.error), ('Keluarga Aina', null));

    slow = '/auth/me';
    held = Completer();
    final profile = auth.refreshUser();
    await pumpEventQueue();
    await tokens.save(
      Tokens.fromJson(const {
        'accessToken': 'a-3',
        'refreshToken': 'a-r3',
      }, session: tokens.current!.session),
    );
    held.complete((
      200,
      {
        'user': {...userA, 'name': 'Aina Baru'},
      },
    ));
    await profile;
    expect(auth.user!.name, 'Aina Baru');
  });

  test('opened offline: the saved user stays signed in', () async {
    slow = '/auth/me';
    await start();
    final launch = auth.restore();
    await pumpEventQueue();
    held.completeError(
      DioException.connectionError(
        requestOptions: RequestOptions(path: '/auth/me'),
        reason: 'offline',
      ),
    );
    await launch;
    expect((auth.status, auth.user?.id), (AuthStatus.signedIn, 'u-a'));
    expect(tokens.current?.refresh, 'a-r1');
  });
}
