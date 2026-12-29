import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/utils/image_fit.dart';
import '../../../core/utils/image_type.dart';
import '../../../core/utils/log.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/disk_image_cache.dart';
import '../../../core/network/photo_cache.dart';
import '../domain/share.dart';
import '../domain/share_repository.dart';

class ShareRepositoryImpl implements ShareRepository {
  ShareRepositoryImpl(this._dio);

  final Dio _dio;

  /// What the API accepts (bukuresipi-hono shares/service.ts IMAGE_TYPES, MAX_IMAGE_BYTES).
  static const _types = {
    'jpg': 'jpeg',
    'jpeg': 'jpeg',
    'png': 'png',
    'webp': 'webp',
  };
  static const maxImageBytes = 5 * 1024 * 1024;

  @override
  Future<({String id, bool done})> submitLink(String url, {String? caption}) =>
      apiCall(() async {
        final body = {
          'url': url,
          if (caption != null && caption.trim().isNotEmpty)
            'caption': caption.trim().length > 4000
                ? caption.trim().substring(0, 4000)
                : caption.trim(),
        };
        final j = (await _dio.post<Map<String, dynamic>>(
          '/shares',
          data: body,
        )).data!;
        return (id: j['id'] as String, done: j['status'] == 'done');
      });

  @override
  Future<String> submitImage(String shared, {bool Function()? active}) async {
    // An image from another app's share sheet comes full size: shrunk like the app's own picks (the AI reads it).
    final path = await fitImage(shared);
    try {
      final subtype =
          await imageSubtype(path) ??
          _types[path.split('.').last.toLowerCase()];
      if (subtype == null) throw const ApiException('invalid_image');
      final file = File(path);
      if (await file.length() > maxImageBytes) {
        throw const ApiException('invalid_image');
      }
      return await apiCall(() async {
        final form = FormData.fromMap({
          'image': await MultipartFile.fromFile(
            path,
            contentType: DioMediaType('image', subtype),
          ),
        });
        if (active?.call() == false) {
          throw const ApiException(ApiException.sessionOver);
        }
        return (await _dio.post<Map<String, dynamic>>(
              '/shares',
              data: form,
            )).data!['id']
            as String;
      });
    } finally {
      // The shrunk copy is ours alone; the shared photo itself may be sent again.
      if (path != shared) {
        await File(path).delete().then<void>((_) {}, onError: (_) {});
      }
    }
  }

  @override
  Future<Share> get(String id) => apiCall(() async {
    final j = (await _dio.get<Map<String, dynamic>>('/shares/$id')).data!;
    try {
      return _share(j);
    } catch (e) {
      log('shares: cannot read $id: $e; row=${logJson(_withoutUrl(j))}');
      rethrow;
    }
  });

  @override
  Future<void> retry(String id) =>
      apiCall(() => _dio.post<void>('/shares/$id/retry'));

  @override
  Future<void> addCaption(String id, String caption) => apiCall(
    () => _dio.put<void>(
      '/shares/$id/caption',
      data: {
        'caption': caption.length > 4000 ? caption.substring(0, 4000) : caption,
      },
    ),
  );

  // A list scrolls rows out and back, and the detail page shows the same image: fetch each once per session.
  final _images = PhotoCache();
  @override
  Future<Uint8List?> image(String id, {bool small = false}) {
    final key = small ? '$id-s' : id;
    return _images.load(
      key,
      () => diskCached('share-$key', () => _fetchImage(id, small)),
    );
  }

  Future<Uint8List?> _fetchImage(String id, bool small) => apiCall(() async {
    // Through Dio, not Image.network: the request needs the token (and its refresh); R2 is private.
    final res = await _dio.get<List<int>>(
      '/shares/$id/image',
      queryParameters: {if (small) 'size': 'small'},
      options: Options(
        responseType: ResponseType.bytes,
        validateStatus: (s) => s == 200 || s == 404,
      ),
    );
    return res.statusCode == 200 ? Uint8List.fromList(res.data!) : null;
  });

  @override
  Future<void> dismiss(String id) =>
      apiCall(() => _dio.delete<void>('/shares/$id'));

  @override
  Future<List<Share>> recent() => apiCall(() async {
    final j = (await _dio.get<Map<String, dynamic>>('/shares')).data!;
    final rows = j['shares'] as List;
    final shares = <Share>[];
    for (final s in rows) {
      try {
        shares.add(_share(s as Map<String, dynamic>));
      } catch (e) {
        log('shares: skipped row: $e; row=${logJson(_withoutUrl(s))}');
      }
    }
    log('shares: ${shares.length}/${rows.length} recent rows loaded');
    return shares;
  });

  static Share _share(Map<String, dynamic> j) => Share(
    id: j['id'] as String,
    status: j['status'] as String,
    kind: j['kind'] as String,
    placeId: j['placeId'] as String?,
    recipeId: j['recipeId'] as String?,
    gaps: [...(j['gaps'] as List? ?? const []).cast<String>()],
    error: j['error'] as String?,
    platform: j['platform'] as String?,
    attempts: (j['attempts'] as num?)?.toInt() ?? 0,
    url: j['url'] as String?,
    canRetry: j['canRetry'] as bool? ?? true,
  );
}

/// A row for a debug log: the shared link stays out (it can carry a private post or a tracking query).
Object? _withoutUrl(Object? row) =>
    row is Map ? ({...row}..remove('url')) : row;
