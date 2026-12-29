import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/disk_image_cache.dart';
import '../../../core/network/photo_cache.dart';
import '../../../core/storage/token_store.dart';
import '../domain/auth_repository.dart';
import '../domain/user.dart';
import 'auth_api.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._api, this._tokens, this._prefs);

  final AuthApi _api;
  final TokenStore _tokens;
  final SharedPreferences _prefs;
  static const _userKey = 'user';

  @override
  bool get hasSession => _tokens.current != null;

  @override
  User? get cachedUser {
    final raw = _prefs.getString(_userKey);
    if (raw == null) return null;
    try {
      return userFromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // Saved by an older app or damaged: drop it, launch confirms the user with the API instead of hanging on splash.
      unawaited(_prefs.remove(_userKey));
      return null;
    }
  }

  Future<User> _signedIn(Map<String, dynamic> body) async {
    await _tokens.save(Tokens.fromJson(body));
    return _remember(body['user'] as Map<String, dynamic>);
  }

  Future<User> _remember(Map<String, dynamic> json) async {
    // An answer that arrives after sign-out must not put the account back on the phone.
    if (hasSession) await _prefs.setString(_userKey, jsonEncode(json));
    return userFromJson(json);
  }

  @override
  Future<User> me() => apiCall(
    () async => _remember((await _api.me())['user'] as Map<String, dynamic>),
  );

  @override
  Future<User> setName(String name) => apiCall(
    () async =>
        _remember((await _api.setName(name))['user'] as Map<String, dynamic>),
  );

  @override
  Future<User> setKcalTarget(int? kcal) => apiCall(
    () async => _remember(
      (await _api.patchMe({'kcalTarget': kcal}))['user']
          as Map<String, dynamic>,
    ),
  );

  @override
  Future<User> setLocalFirst(bool on) => apiCall(
    () async => _remember(
      (await _api.patchMe({'localFirst': on}))['user'] as Map<String, dynamic>,
    ),
  );

  @override
  Future<User> setFoodBudget(int? sen) => apiCall(
    () async => _remember(
      (await _api.patchMe({'foodBudgetSen': sen}))['user']
          as Map<String, dynamic>,
    ),
  );

  @override
  Future<User> setAvatar(String path) => apiCall(
    () async =>
        _remember((await _api.setAvatar(path))['user'] as Map<String, dynamic>),
  );

  @override
  Future<User> removeAvatar() => apiCall(
    () async =>
        _remember((await _api.removeAvatar())['user'] as Map<String, dynamic>),
  );

  // Keyed by user + avatar id: a new upload is a new key, so nothing stale is shown.
  final _avatars = PhotoCache(maxBytes: 4 * 1024 * 1024, maxEntries: 40);

  @override
  Future<Uint8List?> avatar(String userId, String avatar) {
    return _avatars.load(
      '$userId/$avatar',
      () => _cachedAvatar(userId, avatar),
    );
  }

  /// The avatar id is a uuid; '-' is a safe file name character.
  Future<Uint8List?> _cachedAvatar(String userId, String avatar) =>
      diskCached('avatar-$avatar', () => apiCall(() => _api.avatar(userId)));

  @override
  Future<User> login(String email, String password) =>
      apiCall(() async => _signedIn(await _api.login(email.trim(), password)));

  @override
  Future<User> register({
    required String email,
    required String password,
    String? name,
    required String lang,
  }) => apiCall(
    () async => _signedIn(
      await _api.register({
        'email': email.trim(),
        'password': password,
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        'lang': lang,
      }),
    ),
  );

  @override
  Future<void> logout() async {
    final refresh = _tokens.current?.refresh;
    try {
      if (refresh != null) await _api.logout(refresh);
    } catch (_) {
      // Offline or already ended: signing out on this device still happens.
    }
    await clearLocal();
  }

  @override
  Future<void> clearLocal() async {
    await _tokens.clear();
    await _prefs.remove(_userKey);
    // Photos saved on disk (shares, covers, avatars) are this account's: the next one on the phone starts clean.
    unawaited(clearDiskCache().then((_) {}, onError: (Object _) {}));
  }

  @override
  Future<void> verifyEmail(String token) =>
      apiCall(() => _api.verifyEmail(token));

  @override
  Future<void> resendVerification() => apiCall(_api.resendVerification);

  @override
  Future<void> forgotPassword(String email) =>
      apiCall(() => _api.forgotPassword(email.trim()));

  @override
  Future<void> resetPassword(String token, String password) =>
      apiCall(() => _api.resetPassword(token, password));

  @override
  Future<void> changePassword(String current, String next) => apiCall(
    () async => _tokens.save(
      Tokens.fromJson(
        await _api.changePassword(current, next),
        session: _tokens.current?.session, // the same sign-in goes on
      ),
    ),
  );

  @override
  Future<void> changeEmail(String email, String password) =>
      apiCall(() => _api.changeEmail(email, password));

  @override
  Future<User> loginWithGoogle(String idToken, String lang) =>
      apiCall(() async => _signedIn(await _api.google(idToken, lang)));

  @override
  Future<Map<String, dynamic>> passkeyLoginOptions() =>
      apiCall(_api.passkeyLoginOptions);

  @override
  Future<User> loginWithPasskey(Map<String, dynamic> response) =>
      apiCall(() async => _signedIn(await _api.passkeyLogin(response)));

  @override
  Future<User> linkGoogle(String idToken) => apiCall(
    () async => _remember(
      (await _api.linkGoogle(idToken))['user'] as Map<String, dynamic>,
    ),
  );

  @override
  Future<User> unlinkGoogle() => apiCall(
    () async =>
        _remember((await _api.unlinkGoogle())['user'] as Map<String, dynamic>),
  );

  @override
  Future<void> deleteAccountWithGoogle(String idToken) async {
    await apiCall(() => _api.deleteAccountWithGoogle(idToken));
    await clearLocal();
  }

  @override
  Future<void> deleteAccount(String email, String password) async {
    await apiCall(() => _api.deleteAccount(email, password));
    await clearLocal();
  }
}

User userFromJson(Map<String, dynamic> j) => User(
  id: j['id'] as String,
  email: j['email'] as String,
  name: j['name'] as String?,
  role: j['role'] as String,
  lang: j['lang'] as String,
  emailVerified: j['emailVerified'] as bool,
  hasPassword:
      j['hasPassword'] as bool? ??
      true, // a cached user from before Google sign-in
  google: j['google'] as bool? ?? false,
  avatar: j['avatar'] as String?,
  kcalTarget: j['kcalTarget'] as int?,
  foodBudgetSen: j['foodBudgetSen'] as int?,
  localFirst: j['localFirst'] as bool? ?? false, // a cached user from before
);
