import 'package:dio/dio.dart';

import '../utils/log.dart';
import '../storage/token_store.dart';
import 'api_exception.dart';

/// How long a request that waits on the AI may take: the server gives the AI 120 s, and a few calls ask it twice.
const aiWait = Duration(minutes: 3);

/// The one Dio for the API (`<baseUrl>/api/v1`). Every request carries `X-App-Version` (the API answers 426 when the
/// app is too old) and, unless `extra: {'auth': false}`, the access token. A 401 on an authenticated request
/// refreshes the session once (shared by concurrent requests: refresh tokens rotate, so a second refresh with the
/// same token would fail) and retries. A rejected refresh ends the session.
///
/// A request belongs to the session it was first sent in ([Tokens.session]). Once that is over its answer, good or bad,
/// is dropped (`session_over`) and it is never sent again: the phone may be signed in to another account by then.
class ApiClient {
  ApiClient({
    required String baseUrl,
    required this.tokens,
    required String appVersion,
    HttpClientAdapter? adapter,
  }) {
    final options = BaseOptions(
      baseUrl: '$baseUrl/api/v1',
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'X-App-Version': appVersion},
      contentType: Headers.jsonContentType,
    );
    dio = Dio(options);
    _bare = Dio(options);
    if (adapter != null) {
      dio.httpClientAdapter = adapter;
      _bare.httpClientAdapter = adapter;
    }
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: _onRequest,
        onError: _onError,
        onResponse: (r, h) {
          log('<- ${r.statusCode} ${r.requestOptions.path}');
          _over(r.requestOptions)
              ? h.reject(_sessionOver(r.requestOptions))
              : h.next(r);
        },
      ),
    );
  }

  final TokenStore tokens;
  late final Dio dio;
  late final Dio _bare; // no interceptors: the refresh call itself

  /// Set by the app: the session ended (refresh rejected). Tokens are already cleared.
  void Function()? onSessionEnded;

  /// Set by the app: the API refused this app version (426).
  void Function()? onUpdateRequired;

  /// Requests that must not carry the token (login, register, ...).
  static final public = Options(extra: {'auth': false});

  Future<_Refresh>? _refreshing;

  bool _over(RequestOptions options) {
    final session = options.extra['session'];
    return session != null && session != tokens.current?.session;
  }

  static DioException _sessionOver(RequestOptions options) => DioException(
    requestOptions: options,
    error: const ApiException(ApiException.sessionOver),
  );

  void _onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    log('-> ${options.method} ${options.path}');
    if (_over(options)) return handler.reject(_sessionOver(options)); // a retry
    final current = tokens.current;
    if (options.extra['auth'] != false && current != null) {
      options.headers['Authorization'] = 'Bearer ${current.access}';
      options.extra['session'] = current.session;
    }
    handler.next(options);
  }

  Future<void> _onError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    final res = error.response;
    log(
      '<- ${res?.statusCode ?? error.type.name} ${error.requestOptions.path} ${res?.data is Map ? (res!.data as Map)['error'] : ''}',
    );
    final options = error.requestOptions;
    if (res?.statusCode == 426) onUpdateRequired?.call();
    if (_over(options)) return handler.next(_sessionOver(options));
    final sent = options.headers['Authorization'];
    if (res?.statusCode != 401 ||
        sent == null ||
        options.extra['retried'] == true) {
      return handler.next(error);
    }

    // Another request may have refreshed already: then just retry with the new token.
    final current = tokens.current;
    if (current != null && sent != 'Bearer ${current.access}') {
      return _retry(options, handler, error);
    }
    if (current == null) return handler.next(error);

    final outcome = await (_refreshing ??= _refresh(current.refresh)
        .whenComplete(() => _refreshing = null));
    if (_over(options)) return handler.next(_sessionOver(options));
    if (outcome == _Refresh.ok) return _retry(options, handler, error);
    // A password change may have renewed the tokens meanwhile: then the refused one is not the phone's any more.
    if (outcome == _Refresh.rejected &&
        tokens.current?.refresh == current.refresh) {
      await tokens.clear();
      onSessionEnded?.call();
    }
    handler.next(error);
  }

  Future<_Refresh> _refresh(String refreshToken) async {
    try {
      final res = await _bare.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      // The user signed out (or in to another account) while this was on its way: their tokens stay as they are.
      final current = tokens.current;
      if (current?.refresh != refreshToken) return _Refresh.failed;
      await tokens.save(Tokens.fromJson(res.data!, session: current!.session));
      return _Refresh.ok;
    } on DioException catch (e) {
      // 401 = session gone (expired, logged out elsewhere, password changed). Anything else: keep the session.
      return e.response?.statusCode == 401
          ? _Refresh.rejected
          : _Refresh.failed;
    }
  }

  Future<void> _retry(
    RequestOptions options,
    ErrorInterceptorHandler handler,
    DioException original,
  ) async {
    options.extra['retried'] = true;
    // A FormData can be sent only once (Dio finalizes it): an upload retried after the refresh needs a fresh copy.
    final data = options.data;
    if (data is FormData) options.data = data.clone();
    try {
      handler.resolve(await dio.fetch(options));
    } on DioException catch (e) {
      handler.next(e);
    } catch (_) {
      handler.next(original);
    }
  }
}

enum _Refresh { ok, rejected, failed }
