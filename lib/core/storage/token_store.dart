import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Tokens {
  const Tokens({required this.access, required this.refresh, this._session});

  final String access;
  final String refresh;
  final String? _session;

  /// Which sign-in these belong to: the refresh token it began with, handed on each time the tokens are renewed. A
  /// new sign-in, the same person's too, is another session. Never leaves the memory.
  String get session => _session ?? refresh;

  /// [session]: these renew that one; null = a new sign-in.
  factory Tokens.fromJson(Map<String, dynamic> json, {String? session}) =>
      Tokens(
        access: json['accessToken'] as String,
        refresh: json['refreshToken'] as String,
        session: session,
      );
}

/// The signed-in session's tokens. Kept in memory after [load] so a request never waits on the keystore.
abstract interface class TokenStore {
  Tokens? get current;
  Future<void> load();
  Future<void> save(Tokens tokens);
  Future<void> clear();
}

/// Keychain (iOS) / Keystore-backed encrypted storage (Android).
class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  Tokens? _current;
  static const _access = 'access_token';
  static const _refresh = 'refresh_token';

  @override
  Tokens? get current => _current;

  @override
  Future<void> load() async {
    try {
      final access = await _storage.read(key: _access);
      final refresh = await _storage.read(key: _refresh);
      _current = access != null && refresh != null
          ? Tokens(access: access, refresh: refresh)
          : null;
    } catch (_) {
      // Keystore cannot decrypt (data restored without its key): sign in again instead of failing every launch.
      await clear().catchError((_) {});
    }
  }

  @override
  Future<void> save(Tokens tokens) async {
    _current = tokens;
    // Refresh first: killed between the two writes, an old access token just renews itself, while an old refresh
    // token is refused 60 s after a rotation (a sign-out).
    await _storage.write(key: _refresh, value: tokens.refresh);
    await _storage.write(key: _access, value: tokens.access);
  }

  @override
  Future<void> clear() async {
    _current = null;
    await _storage.delete(key: _access);
    await _storage.delete(key: _refresh);
  }
}

/// For tests and previews.
class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this._current]);

  Tokens? _current;

  @override
  Tokens? get current => _current;
  @override
  Future<void> load() async {}
  @override
  Future<void> save(Tokens tokens) async => _current = tokens;
  @override
  Future<void> clear() async => _current = null;
}
