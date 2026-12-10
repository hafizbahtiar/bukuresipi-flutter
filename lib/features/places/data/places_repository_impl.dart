import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/utils/log.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/disk_image_cache.dart';
import '../../../core/network/db_time.dart';
import '../domain/market.dart';
import '../domain/nearby_branch.dart';
import '../domain/place.dart';
import '../domain/places_repository.dart';
import '../domain/rating.dart';
import '../domain/report.dart';
import '../domain/restaurant_json.dart';
import '../domain/review.dart';
import '../domain/saver.dart';

class PlacesRepositoryImpl implements PlacesRepository {
  PlacesRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<List<Place>> list() => apiCall(() async {
    final data = (await _dio.get<Map<String, dynamic>>('/places')).data!;
    final rows = data['places'] as List;
    final places = <Place>[];
    for (final j in rows) {
      try {
        places.add(placeFromJson(j as Map<String, dynamic>));
      } catch (e) {
        log('places: skipped row: $e; row=${logJson(j)}');
      }
    }
    log('places: ${places.length}/${rows.length} rows loaded');
    return places..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  });

  @override
  Future<void> updateNote(String id, String? note) => apiCall(() async {
    final trimmed = note?.trim();
    await _dio.patch<void>(
      '/places/$id',
      data: {'note': trimmed == null || trimmed.isEmpty ? null : trimmed},
    );
  });

  @override
  Future<void> setVisibility(String id, SaveVisibility v, {bool? anonymous}) =>
      apiCall(
        () => _dio.patch<void>(
          '/places/$id',
          data: {'visibility': v.wire, 'anonymous': ?anonymous},
        ),
      );

  @override
  Future<SaversPage> savedBy(String placeId, {String? cursor}) =>
      apiCall(() async {
        final j = (await _dio.get<Map<String, dynamic>>(
          '/places/$placeId/saved-by',
          queryParameters: {'cursor': ?cursor},
        )).data!;
        return SaversPage(
          count: (j['count'] as num).toInt(),
          next: j['next'] as String?,
          savers: [
            for (final s in (j['savers'] as List).cast<Map<String, dynamic>>())
              Saver(
                saveId: s['saveId'] as String,
                userId: s['userId'] as String?,
                name: s['name'] as String,
                avatar: s['avatar'] as String?,
                note: s['note'] as String?,
                anonymous: s['anonymous'] as bool? ?? false,
                mine: s['mine'] as bool? ?? false,
              ),
          ],
        );
      });

  @override
  Future<void> reportNote(String saveId, ReviewReason reason) => apiCall(
    () => _dio.post<void>(
      '/places/saves/$saveId/report',
      data: {'reason': reason.wire},
    ),
  );

  @override
  Future<void> setBranch(String id, String branchId) => apiCall(
    () => _dio.patch<void>('/places/$id', data: {'branchId': branchId}),
  );

  @override
  Future<void> setPin(String branchId, double lat, double lng) => apiCall(
    () => _dio.put<void>(
      '/places/branches/$branchId/pin',
      data: {'lat': lat, 'lng': lng},
    ),
  );

  @override
  Future<LocateResult> locate(String branchId) => apiCall(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/places/branches/$branchId/locate',
      // The server may search the web and ask the AI: longer than the usual 30 s.
      options: Options(receiveTimeout: aiWait),
    );
    return switch (res.data!['result']) {
      'tried_today' => LocateResult.triedToday,
      _ when res.data!['found'] == true => LocateResult.found,
      _ => LocateResult.notFound,
    };
  });

  @override
  Future<void> mergePlaces(List<String> from, String into, {String? name}) =>
      apiCall(
        () => _dio.post<void>(
          '/places/restaurants/merge',
          data: {'from': from, 'into': into, 'name': ?name},
        ),
      );

  @override
  Future<({int merged, int removed})> tidyBranches(String placeId) =>
      apiCall(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/places/restaurants/$placeId/tidy',
          // Clef compares the branches one by one on the server.
          options: Options(receiveTimeout: aiWait),
        );
        return (
          merged: res.data!['merged'] as int,
          removed: res.data!['removed'] as int,
        );
      });

  @override
  Future<void> deleteBranch(String branchId) =>
      apiCall(() => _dio.delete<void>('/places/branches/$branchId'));

  @override
  Future<void> updatePlace(
    String placeId, {
    required String name,
    required String category,
    String? subcategory,
    String? cuisine,
  }) => apiCall(
    () => _dio.patch<void>(
      '/places/restaurants/$placeId',
      data: {
        'name': name,
        'category': category,
        'subcategory': subcategory,
        'cuisine': cuisine,
      },
    ),
  );

  @override
  Future<void> updateBranch(
    String branchId, {
    String? label,
    String? address,
    String? city,
    String? state,
    double? lat,
    double? lng,
    BranchEditScope scope = BranchEditScope.personal,
  }) => apiCall(
    () => _dio.patch<void>(
      '/places/branches/$branchId',
      data: {
        'label': label,
        'address': address,
        'city': city,
        'state': state,
        'lat': ?lat,
        'lng': ?lng,
        'scope': scope == BranchEditScope.shared ? 'owner' : 'self',
      },
    ),
  );

  @override
  Future<BranchSuggestion> suggestBranch(String branchId) => apiCall(() async {
    final j = (await _dio.post<Map<String, dynamic>>(
      '/places/branches/$branchId/suggest',
      // Map lookups, the web pages, JAKIM (1 s between pages), the AI draft and the photo pick: minutes at worst.
      options: Options(receiveTimeout: const Duration(seconds: 240)),
    )).data!;
    final d = j['draft'] as Map<String, dynamic>;
    return BranchSuggestion(
      draft: BranchDraft(
        label: d['label'] as String?,
        address: d['address'] as String?,
        city: d['city'] as String?,
        state: d['state'] as String?,
        lat: (d['lat'] as num?)?.toDouble(),
        lng: (d['lng'] as num?)?.toDouble(),
      ),
      sources: ((j['sources'] as List?) ?? const []).cast<String>(),
      aiUsed: j['aiUsed'] as bool? ?? false,
      changed: j['changed'] as bool? ?? false,
      summary: j['summary'] as String?,
      warnings: ((j['warnings'] as List?) ?? const []).cast<String>(),
      candidates: [
        for (final c
            in ((j['candidates'] as List?) ?? const [])
                .cast<Map<String, dynamic>>())
          (
            source: c['source'] as String,
            lat: (c['lat'] as num).toDouble(),
            lng: (c['lng'] as num).toDouble(),
            address: c['address'] as String?,
            fromDraftM: (c['fromDraftM'] as num?)?.round(),
          ),
      ],
      pages: [
        for (final p
            in ((j['pages'] as List?) ?? const []).cast<Map<String, dynamic>>())
          (url: p['url'] as String, title: p['title'] as String?),
      ],
      photos: ((j['photos'] as List?) ?? const []).cast<String>(),
      placeId: j['placeId'] as String?,
      jakim: switch (j['jakim']) {
        final Map<String, dynamic> k => (
          url: k['url'] as String,
          rows: [
            for (final r
                in ((k['rows'] as List?) ?? const [])
                    .cast<Map<String, dynamic>>())
              _jakimRow(r),
          ],
          pick: (k['pick'] as num?)?.toInt(),
        ),
        _ => null,
      },
    );
  });

  @override
  Future<List<String>> searchBranchCoverPhotos(String branchId) =>
      _coverPhotos('/places/branches/$branchId/cover-search');

  @override
  Future<List<String>> searchRestaurantCoverPhotos(String placeId) =>
      _coverPhotos('/places/restaurants/$placeId/cover-search');

  Future<List<String>> _coverPhotos(String path) => apiCall(() async {
    final j = (await _dio.post<Map<String, dynamic>>(
      path,
      options: Options(receiveTimeout: const Duration(seconds: 120)),
    )).data!;
    return ((j['photos'] as List?) ?? const []).cast<String>();
  });

  @override
  Future<void> addSiblingBranch(
    String branchId, {
    String? address,
    String? city,
    String? state,
    required double? lat,
    required double? lng,
    JakimRow? cert,
    String? certUrl,
  }) => apiCall(
    () => _dio.post<void>(
      '/places/branches/$branchId/sibling',
      data: {
        'address': address,
        'city': city,
        'state': state,
        'lat': lat,
        'lng': lng,
        if (cert != null && certUrl != null) 'cert': _certJson(cert, certUrl),
      },
    ),
  );

  @override
  Future<Map<String, String>> pinQueries(String branchId) => apiCall(
    () async =>
        ((await _dio.get<Map<String, dynamic>>(
                  '/places/branches/$branchId/search-pin',
                )).data!['queries']
                as Map<String, dynamic>)
            .cast<String, String>(),
  );

  @override
  Future<({String query, List<PinHit> hits})> searchPin(
    String branchId,
    String source, {
    String? q,
  }) => apiCall(() async {
    final j = (await _dio.post<Map<String, dynamic>>(
      '/places/branches/$branchId/search-pin',
      data: {'source': source, 'q': ?q},
      // JAKIM: up to 5 pages, 1 a second.
      options: Options(receiveTimeout: aiWait),
    )).data!;
    return (
      query: j['query'] as String,
      hits: [
        for (final h in (j['hits'] as List).cast<Map<String, dynamic>>())
          (
            lat: (h['lat'] as num?)?.toDouble(),
            lng: (h['lng'] as num?)?.toDouble(),
            address: h['address'] as String,
            city: h['city'] as String?,
            state: h['state'] as String?,
            source: h['source'] as String,
            name: h['name'] as String?,
          ),
      ],
    );
  });

  @override
  Future<List<AreaState>> areas() => apiCall(() async {
    final j = (await _dio.get<Map<String, dynamic>>('/places/areas')).data!;
    return [
      for (final s in j['states'] as List)
        (name: s['name'] as String, towns: (s['towns'] as List).cast<String>()),
    ];
  });

  @override
  Future<MapsPin> pinFromMapsLink(String url) => apiCall(() async {
    final j = (await _dio.post<Map<String, dynamic>>(
      '/places/maps-link',
      data: {'url': url},
    )).data!;
    return (
      lat: (j['lat'] as num).toDouble(),
      lng: (j['lng'] as num).toDouble(),
      name: j['name'] as String?,
    );
  });

  @override
  Future<void> remove(String id) =>
      apiCall(() => _dio.delete<void>('/places/$id'));

  @override
  Future<List<NearbyBranch>> nearby(double lat, double lng, double km) =>
      apiCall(() async {
        final data = (await _dio.get<Map<String, dynamic>>(
          '/places/nearby',
          queryParameters: {'lat': lat, 'lng': lng, 'km': km},
        )).data!;
        return [
          for (final j
              in (data['branches'] as List).cast<Map<String, dynamic>>())
            nearbyBranchFromJson(j),
        ];
      });

  @override
  Future<List<Market>> markets(double lat, double lng, double km) =>
      apiCall(() async {
        final data = (await _dio.get<Map<String, dynamic>>(
          '/places/markets',
          queryParameters: {'lat': lat, 'lng': lng, 'km': km},
        )).data!;
        return [
          for (final j in (data['items'] as List).cast<Map<String, dynamic>>())
            Market.fromJson(j),
        ];
      });

  @override
  Future<({bool market, List<MarketDay> days})> branchSchedule(
    String branchId,
  ) => apiCall(() async {
    final data = (await _dio.get<Map<String, dynamic>>(
      '/places/branches/$branchId/schedule',
    )).data!;
    return (
      market: data['market'] as bool,
      days: [
        for (final d in (data['days'] as List).cast<Map<String, dynamic>>())
          MarketDay.fromJson(d),
      ],
    );
  });

  @override
  Future<void> setSchedule(String branchId, List<MarketDay> days) => apiCall(
    () => _dio.put<void>(
      '/places/branches/$branchId/schedule',
      data: {
        'days': [for (final d in days) d.toJson()],
      },
    ),
  );

  @override
  Future<RatingSummary> rateBranch(String branchId, int stars) =>
      apiCall(() async {
        final data = (await _dio.put<Map<String, dynamic>>(
          '/places/branches/$branchId/rating',
          data: {'stars': stars},
        )).data!;
        return ratingFromJson(data['rating']);
      });

  @override
  Future<RatingSummary> clearRating(String branchId) => apiCall(() async {
    final data = (await _dio.delete<Map<String, dynamic>>(
      '/places/branches/$branchId/rating',
    )).data!;
    return ratingFromJson(data['rating']);
  });

  @override
  Future<({RatingSummary rating, Review? review})> saveReview(
    String branchId,
    int stars,
    String text, {
    bool anonymous = false,
  }) => apiCall(() async {
    final data = (await _dio.put<Map<String, dynamic>>(
      '/places/branches/$branchId/review',
      data: {'stars': stars, 'text': text, 'anonymous': anonymous},
    )).data!;
    return (
      rating: ratingFromJson(data['rating']),
      review: data['review'] == null
          ? null
          : reviewFromJson(data['review'] as Map<String, dynamic>),
    );
  });

  @override
  Future<RatingSummary> removeReview(String branchId) => apiCall(() async {
    final data = (await _dio.delete<Map<String, dynamic>>(
      '/places/branches/$branchId/review',
    )).data!;
    return ratingFromJson(data['rating']);
  });

  @override
  Future<ReviewPage> reviews(String branchId, {int offset = 0}) =>
      apiCall(() async {
        final data = (await _dio.get<Map<String, dynamic>>(
          '/places/branches/$branchId/reviews',
          queryParameters: {'offset': offset},
        )).data!;
        return reviewPageFromJson(data);
      });

  @override
  Future<ReviewVotes> voteReview(String reviewId, ReviewVote? vote) =>
      apiCall(() async {
        final data = vote == null
            ? (await _dio.delete<Map<String, dynamic>>(
                '/places/reviews/$reviewId/vote',
              )).data!
            : (await _dio.put<Map<String, dynamic>>(
                '/places/reviews/$reviewId/vote',
                data: {'vote': vote.wire},
              )).data!;
        return reviewVotesFromJson(data['votes']);
      });

  @override
  Future<void> reportReview(
    String reviewId,
    ReviewReason reason,
    String? note,
  ) => apiCall(
    () => _dio.post<void>(
      '/places/reviews/$reviewId/report',
      data: {'reason': reason.wire, 'note': ?note},
    ),
  );

  @override
  Future<void> report(ReportDraft draft) => apiCall(
    () => _dio.post<void>(
      '/places/reports',
      data: {
        'target': {'type': draft.target.name, 'id': draft.targetId},
        'field': draft.field.name,
        'lat': ?draft.lat,
        'lng': ?draft.lng,
        'value': ?draft.value,
        'note': ?draft.note,
      },
    ),
  );

  @override
  Future<Place> saveBranch(
    String branchId, {
    SaveVisibility visibility = SaveVisibility.public,
    bool anonymous = false,
  }) => apiCall(() async {
    final data = (await _dio.post<Map<String, dynamic>>(
      '/places',
      data: {
        'branchId': branchId,
        'visibility': visibility.wire,
        'anonymous': anonymous,
      },
    )).data!;
    return placeFromJson(data);
  });

  @override
  Future<List<String>> recentSearches() => apiCall(() async {
    final data = (await _dio.get<Map<String, dynamic>>('/places/search/recent'))
        .data!;
    return (data['items'] as List).cast<String>();
  });

  @override
  Future<List<PlaceHit>> search(
    String query,
    double lat,
    double lng, {
    bool submit = false,
  }) => apiCall(() async {
    final data = (await _dio.get<Map<String, dynamic>>(
      '/places/search',
      queryParameters: {
        'q': query.trim(),
        'lat': lat,
        'lng': lng,
        'submit': submit ? '1' : '0',
      },
    )).data!;
    return [
      for (final j in (data['items'] as List).cast<Map<String, dynamic>>())
        PlaceHit(
          branchId: j['branchId'] as String?,
          poiId: j['poiId'] as String?,
          name: j['name'] as String,
          address: j['address'] as String?,
          lat: (j['lat'] as num).toDouble(),
          lng: (j['lng'] as num).toDouble(),
          distanceM: (j['distanceM'] as num).toInt(),
          saved: j['saved'] as bool? ?? false,
        ),
    ];
  });

  // shortcut: FIFO, not LRU; a Home grid shows far fewer covers than this.
  final _covers = <String, Future<Uint8List?>>{};

  @override
  Future<Uint8List?> branchCover(String branchId, String cover) {
    if (_covers.length >= 80) _covers.remove(_covers.keys.first);
    final key = 'b/$branchId/$cover';
    return _covers[key] ??=
        diskCached(
          'rcover-$cover', // the same photo as a place cover that took it
          () => _bytes('/places/branches/$branchId/cover'),
        )..catchError((Object _) {
          _covers.remove(key);
          return null;
        });
  }

  @override
  Future<void> setBranchCover(String branchId, String? url) => apiCall(
    () => _dio.put<void>(
      '/places/branches/$branchId/cover',
      data: {'url': url},
      // The server downloads the photo first.
      options: Options(receiveTimeout: const Duration(seconds: 60)),
    ),
  );

  @override
  Future<void> uploadBranchCover(String branchId, String path) =>
      apiCall(() async {
        await _dio.put<void>(
          '/places/branches/$branchId/cover/photo',
          data: FormData.fromMap({
            'image': await MultipartFile.fromFile(
              path,
              contentType: DioMediaType(
                'image',
                'jpeg',
              ), // the photo editor's output
            ),
          }),
        );
      });

  @override
  Future<Uint8List?> placeCover(String placeId, String cover) {
    if (_covers.length >= 80) _covers.remove(_covers.keys.first);
    final key = '$placeId/$cover';
    return _covers[key] ??=
        diskCached(
          'rcover-$cover',
          () => _bytes('/places/restaurants/$placeId/cover'),
        )..catchError((Object _) {
          _covers.remove(key); // a failed fetch is tried again next time
          return null;
        });
  }

  @override
  Future<({List<String> covers, String? current})> coverCandidates(
    String placeId,
  ) => apiCall(() async {
    final j = (await _dio.get<Map<String, dynamic>>(
      '/places/restaurants/$placeId/covers',
    )).data!;
    return (
      covers: (j['covers'] as List).cast<String>(),
      current: j['current'] as String?,
    );
  });

  @override
  Future<Uint8List?> coverCandidate(String placeId, String cover) =>
      _bytes('/places/restaurants/$placeId/covers/$cover');

  @override
  Future<void> setRestaurantCover(String placeId, String? cover) => apiCall(
    () => _dio.put<void>(
      '/places/restaurants/$placeId/cover',
      data: {'cover': cover},
    ),
  );

  @override
  Future<void> uploadRestaurantCover(String placeId, String path) =>
      apiCall(() async {
        await _dio.put<void>(
          '/places/restaurants/$placeId/cover/photo',
          data: FormData.fromMap({
            'image': await MultipartFile.fromFile(
              path,
              contentType: DioMediaType(
                'image',
                'jpeg',
              ), // the photo editor's output
            ),
          }),
        );
      });

  @override
  Future<List<MenuPrice>> prices(String placeId) => apiCall(() async {
    final j = (await _dio.get<Map<String, dynamic>>(
      '/places/restaurants/$placeId/prices',
    )).data!;
    return [
      for (final i in (j['items'] as List).cast<Map<String, dynamic>>())
        (
          name: i['name'] as String,
          priceSen: i['priceSen'] as int,
          people: i['people'] as int,
        ),
    ];
  });

  @override
  Future<PlaceCompanies> placeCompanies(String placeId) => apiCall(() async {
    final j = (await _dio.get<Map<String, dynamic>>(
      '/places/restaurants/$placeId/halal-companies',
    )).data!;
    return [
      for (final b in (j['branches'] as List).cast<Map<String, dynamic>>())
        (
          branchId: b['branchId'] as String,
          label: b['label'] as String?,
          info: BranchCompany.fromJson(b),
        ),
    ];
  });

  @override
  Future<BranchCompany> branchCompany(
    String branchId, {
    bool refresh = false,
  }) => apiCall(() async {
    final path = '/places/branches/$branchId/halal-company';
    final res = refresh
        ? await _dio.post<Map<String, dynamic>>(
            path,
            // JAKIM's site, maybe a "Check JAKIM" first (a page at a time).
            options: Options(receiveTimeout: aiWait),
          )
        : await _dio.get<Map<String, dynamic>>(path);
    return BranchCompany.fromJson(res.data!);
  });

  @override
  Future<BranchCompany> copyBranchCompany(String branchId, String from) =>
      apiCall(
        () async => BranchCompany.fromJson(
          (await _dio.put<Map<String, dynamic>>(
            '/places/branches/$branchId/halal-company',
            data: {'from': from},
          )).data!,
        ),
      );

  @override
  Future<JakimCheck> checkHalalBranch(String branchId, {String? q}) =>
      apiCall(() async {
        final j = (await _dio.post<Map<String, dynamic>>(
          '/places/branches/$branchId/halal-check',
          data: q == null ? null : {'q': q},
          // JAKIM's site, a page at a time, then Clef.
          options: Options(receiveTimeout: aiWait),
        )).data!;
        return (
          status: j['status'] as String,
          url: j['url'] as String?,
          rows: [
            for (final r
                in ((j['rows'] as List?) ?? const [])
                    .cast<Map<String, dynamic>>())
              (
                premise: r['premise'] as String,
                company: r['company'] as String?,
                address: r['address'] as String,
                expiresOn: DateTime.parse(r['expiresOn'] as String),
              ),
          ],
          pick: (j['pick'] as num?)?.toInt(),
        );
      });

  @override
  Future<JakimOutlets> placeOutlets(String placeId, {String? q}) =>
      apiCall(() async {
        final j = (await _dio.post<Map<String, dynamic>>(
          '/places/restaurants/$placeId/halal-outlets',
          data: q == null ? null : {'q': q},
          // JAKIM's site, up to 5 pages a second apart.
          options: Options(receiveTimeout: aiWait),
        )).data!;
        return (
          status: j['status'] as String,
          url: j['url'] as String?,
          rows: [
            for (final r
                in ((j['rows'] as List?) ?? const [])
                    .cast<Map<String, dynamic>>())
              (
                row: _jakimRow(r),
                branchId: r['branchId'] as String?,
                nearBranchId: r['nearBranchId'] as String?,
              ),
          ],
          more: j['more'] as bool? ?? false,
        );
      });

  @override
  Future<void> setHalalCert(String branchId, JakimRow? row, String url) =>
      apiCall(
        () => _dio.put<void>(
          '/places/branches/$branchId/halal-cert',
          data: {'cert': row == null ? null : _certJson(row, url)},
        ),
      );

  @override
  Future<void> setRestaurantCoverUrl(String placeId, String url) => apiCall(
    () => _dio.put<void>(
      '/places/restaurants/$placeId/cover',
      data: {'url': url},
      // The server downloads the photo first.
      options: Options(receiveTimeout: const Duration(seconds: 60)),
    ),
  );

  /// Through Dio, not Image.network: the request needs the token (and its refresh); R2 is private. 404 = null.
  Future<Uint8List?> _bytes(String path) => apiCall(() async {
    final res = await _dio.get<List<int>>(
      path,
      options: Options(
        responseType: ResponseType.bytes,
        validateStatus: (s) => s == 200 || s == 404,
      ),
    );
    return res.statusCode == 200 ? Uint8List.fromList(res.data!) : null;
  });

  @override
  Future<Place> savePoi(
    String poiId, {
    SaveVisibility visibility = SaveVisibility.public,
    bool anonymous = false,
  }) => apiCall(() async {
    final data = (await _dio.post<Map<String, dynamic>>(
      '/places',
      data: {
        'poiId': poiId,
        'visibility': visibility.wire,
        'anonymous': anonymous,
      },
    )).data!;
    return placeFromJson(data);
  });
}

double? _num(Object? v) => v is num ? v.toDouble() : null;

NearbyBranch nearbyBranchFromJson(Map<String, dynamic> j) => NearbyBranch(
  branchId: j['branchId'] as String,
  placeId: j['placeId'] as String,
  name: j['name'] as String,
  label: j['label'] as String?,
  address: j['address'] as String?,
  lat: (j['lat'] as num).toDouble(),
  lng: (j['lng'] as num).toDouble(),
  distanceM: (j['distanceM'] as num).toInt(),
  cuisine: j['cuisine'] as String?,
  halalClaim: j['halalClaim'] as String?,
  halalQuote: j['halalQuote'] as String?,
  halalSourceUrl: j['halalSourceUrl'] as String?,
  saved: j['saved'] as bool,
  savedPlaceId: j['savedPlaceId'] as String?,
  rating: ratingFromJson(j['rating']),
  cover: j['cover'] as String?,
  halalCert: HalalCert.fromJson(j['halalCert']),
  schedule: [
    for (final s
        in (j['schedule'] as List? ?? const []).cast<Map<String, dynamic>>())
      MarketDay.fromJson(s),
  ],
);

ReviewVotes reviewVotesFromJson(Object? json) {
  if (json is! Map<String, dynamic>) return const ReviewVotes();
  return ReviewVotes(
    up: (json['up'] as num?)?.toInt() ?? 0,
    down: (json['down'] as num?)?.toInt() ?? 0,
    mine: ReviewVote.fromWire(json['mine']),
  );
}

Review reviewFromJson(Map<String, dynamic> j) => Review(
  id: j['id'] as String,
  stars: (j['stars'] as num).toInt(),
  text: j['text'] as String,
  author: j['author'] as String,
  mine: j['mine'] as bool? ?? false,
  hidden: j['hidden'] as bool? ?? false,
  createdAt: dbTime(j['createdAt'] as String),
  updatedAt: dbTime(j['updatedAt'] as String),
  votes: reviewVotesFromJson(j['votes']),
  reported: j['reported'] as bool? ?? false,
  visited: j['visited'] as bool? ?? false,
  anonymous: j['anonymous'] as bool? ?? false,
  avatar: j['avatar'] as String?,
);

ReviewPage reviewPageFromJson(Map<String, dynamic> j) {
  final branch = j['branch'] as Map<String, dynamic>;
  return ReviewPage(
    branchId: branch['id'] as String,
    branchName: branch['name'] as String,
    branchLabel: branch['label'] as String?,
    rating: ratingFromJson(branch['rating']),
    reviews: [
      for (final r in (j['reviews'] as List).cast<Map<String, dynamic>>())
        reviewFromJson(r),
    ],
    nextOffset: (j['nextOffset'] as num?)?.toInt(),
  );
}

Place placeFromJson(Map<String, dynamic> j) {
  final r = j['restaurant'] as Map<String, dynamic>;
  return Place(
    id: j['id'] as String,
    mine: j['mine'] as bool? ?? true,
    // An older API has only `private`.
    visibility: j['visibility'] == null
        ? ((j['private'] as bool? ?? false)
              ? SaveVisibility.private
              : SaveVisibility.family)
        : SaveVisibility.fromWire(j['visibility']),
    anonymous: j['anonymous'] as bool? ?? false,
    savedBy: [
      for (final s
          in (j['savedBy'] as List? ?? const []).cast<Map<String, dynamic>>())
        (
          name: s['name'] as String?,
          isMe: s['isMe'] as bool,
          userId: s['userId'] as String?,
          avatar: s['avatar'] as String?,
        ),
    ],
    note: j['note'] as String?,
    createdAt: dbTime(j['createdAt'] as String),
    branchId: j['branchId'] as String?,
    sourceUrl: j['sourceUrl'] as String?,
    shareId: j['shareId'] as String?,
    visited: j['visited'] as bool? ?? false, // older API: none visited
    regular: j['regular'] as bool? ?? false,
    restaurant: restaurantFromJson(r),
    branches: [
      for (final b in (j['branches'] as List).cast<Map<String, dynamic>>())
        Branch(
          id: b['id'] as String,
          label: b['label'] as String?,
          address: b['address'] as String?,
          city: b['city'] as String?,
          state: b['state'] as String?,
          lat: _num(b['lat']),
          lng: _num(b['lng']),
          pinSource: b['pinSource'] as String?,
          closed: b['closedAt'] != null,
          rating: ratingFromJson(b['rating']),
          halalCert: HalalCert.fromJson(b['halalCert']),
          cover: b['cover'] as String?,
          schedule: [
            for (final s
                in ((b['schedule'] as List?) ?? const [])
                    .cast<Map<String, dynamic>>())
              MarketDay.fromJson(s),
          ],
        ),
    ],
  );
}

Map<String, dynamic> _certJson(JakimRow row, String url) => {
  'premise': row.premise,
  'expiresOn': row.expiresOn.toIso8601String().substring(0, 10),
  'url': url,
};

JakimRow _jakimRow(Map<String, dynamic> r) => (
  premise: r['premise'] as String,
  company: r['company'] as String?,
  address: r['address'] as String,
  expiresOn: DateTime.parse(r['expiresOn'] as String),
);
