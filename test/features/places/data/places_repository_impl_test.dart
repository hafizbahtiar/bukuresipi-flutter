import 'package:bukuresipi_flutter/core/network/api_client.dart';
import 'package:bukuresipi_flutter/core/storage/token_store.dart';
import 'package:bukuresipi_flutter/features/places/data/places_repository_impl.dart';
import 'package:bukuresipi_flutter/features/places/domain/place.dart';
import 'package:bukuresipi_flutter/features/places/domain/review.dart';
import 'package:bukuresipi_flutter/features/places/domain/saver.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fakes.dart';
import '../places_fixtures.dart';

void main() {
  late FakeAdapter adapter;
  PlacesRepositoryImpl make((int, Object?) Function(RequestOptions) answer) {
    adapter = FakeAdapter(answer);
    final api = ApiClient(
      baseUrl: 'https://api.test',
      tokens: MemoryTokenStore(const Tokens(access: 'a', refresh: 'r')),
      appVersion: '1.0.0',
      adapter: adapter,
    );
    return PlacesRepositoryImpl(api.dio);
  }

  test(
    'list reads places, newest first, with the saved branch and its pin',
    () async {
      final older = {
        ...placeJson,
        'id': 'p-0',
        'createdAt': '2026-11-01 08:00:00',
      };
      final repo = make(
        (_) => (
          200,
          {
            'places': [older, placeJson],
          },
        ),
      );
      final places = await repo.list();
      expect(places.map((p) => p.id), ['p-1', 'p-0']);
      final p = places.first;
      expect(p.restaurant.name, 'Nasi Kandar Pelita');
      expect(p.sourceUrl, 'https://www.tiktok.com/@makan/video/1');
      expect(p.savedBranch?.label, 'Pelita Jalan Ampang');
      expect(p.pins.map((b) => b.id), [
        'b-2',
      ], reason: 'a branch without lat/lng gets no pin');
      expect(p.createdAt.isUtc, isTrue);
    },
  );

  test('nearby sends the point and radius, and reads the branches', () async {
    final repo = make(
      (o) => o.path == '/places/nearby'
          ? (
              200,
              {
                'branches': [nearbyBranchJson],
              },
            )
          : (200, {}),
    );
    final rows = await repo.nearby(3.15, 101.71, 5);
    expect(adapter.requests.single.path, '/places/nearby');
    expect(adapter.requests.single.queryParameters, {
      'lat': 3.15,
      'lng': 101.71,
      'km': 5.0,
    });
    expect(rows.single.branchId, 'b-1');
    expect(rows.single.distanceM, 2400);
    expect(rows.single.saved, isFalse);
  });

  test('saveBranch POSTs the id and reads the place', () async {
    final repo = make((_) => (200, placeJson));
    final saved = await repo.saveBranch('b-2');
    expect(
      [
        adapter.requests.single.method,
        adapter.requests.single.path,
        adapter.requests.single.data,
      ],
      [
        'POST',
        '/places',
        {'branchId': 'b-2', 'visibility': 'public', 'anonymous': false},
      ],
    );
    expect(saved.restaurant.name, 'Nasi Kandar Pelita');
    expect(saved.branchId, 'b-2');
    expect(saved.visited, isFalse); // no "visited" key (older API): not visited
    expect(placeFromJson({...placeJson, 'visited': true}).visited, isTrue);
    expect(saved.branches[0].halalCert, isNull);
    final cert = saved.branches[1].halalCert!;
    expect(
      [cert.premise, cert.expiresOn, cert.url, cert.checkedAt.toUtc()],
      [
        'NASI KANDAR PELITA - JALAN AMPANG',
        DateTime(2026, 11, 30),
        'https://www.halal.gov.my/index.php?cari=pelita',
        DateTime.utc(2026, 11, 17),
      ],
    );
    expect(
      cert.expiredAt(DateTime(2026, 11, 30, 23)),
      isFalse,
    ); // valid through its last day
    expect(cert.expiredAt(DateTime(2026, 12, 1, 1)), isTrue);
  });

  test('note: PATCH with null for empty; remove: DELETE', () async {
    final repo = make((_) => (200, {'ok': true}));
    await repo.updateNote('p-1', '  ');
    await repo.remove('p-1');
    expect(adapter.requests[0].method, 'PATCH');
    expect(adapter.requests[0].path, '/places/p-1');
    expect(adapter.requests[0].data, {'note': null});
    expect(
      [adapter.requests[1].method, adapter.requests[1].path],
      ['DELETE', '/places/p-1'],
    );
  });

  test(
    'pins: PUT the user pin, POST find location, DELETE a branch (owner)',
    () async {
      final repo = make(
        (o) =>
            o.path.endsWith('/locate') ? (200, {'found': true}) : (204, null),
      );
      await repo.setPin('b-1', 3.2, 101.69);
      expect(await repo.locate('b-1'), LocateResult.found);
      await repo.deleteBranch('b-1');
      expect(
        [for (final r in adapter.requests) '${r.method} ${r.path}'],
        [
          'PUT /places/branches/b-1/pin',
          'POST /places/branches/b-1/locate',
          'DELETE /places/branches/b-1',
        ],
      );
      expect(adapter.requests.first.data, {'lat': 3.2, 'lng': 101.69});
      // The server may search the web and ask the AI: longer than the usual 30 s wait.
      expect(adapter.requests[1].receiveTimeout, aiWait);
    },
  );

  test('one unreadable row does not take the whole list down', () async {
    final repo = make(
      (_) => (
        200,
        {
          'places': [
            placeJson,
            {'id': 'broken'},
          ],
        },
      ),
    );
    expect((await repo.list()).map((p) => p.id), ['p-1']);
  });

  test('a branch pinned by hand says so', () async {
    final repo = make(
      (_) => (
        200,
        {
          'places': [placeJson],
        },
      ),
    );
    final b = (await repo.list()).single.branches.last;
    expect([b.pinSource, b.pinnedByUser], ['user', isTrue]);
  });

  test('rating: PUT stars and DELETE, both parse the fresh summary', () async {
    final repo = make(
      (_) => (
        200,
        {
          'rating': {'average': 4.3, 'count': 7, 'mine': 4, 'canRate': true},
        },
      ),
    );
    final rated = await repo.rateBranch('b-1', 4);
    expect(adapter.requests.single.method, 'PUT');
    expect(adapter.requests.single.path, '/places/branches/b-1/rating');
    expect(adapter.requests.single.data, {'stars': 4});
    expect(rated.average, 4.3);
    expect(rated.count, 7);
    expect(rated.mine, 4);
    expect(rated.canRate, true);

    final cleared = await repo.clearRating('b-1');
    expect(adapter.requests.last.method, 'DELETE');
    expect(adapter.requests.last.path, '/places/branches/b-1/rating');
    expect(cleared.mine, 4);
  });

  test('reviews: save, list, vote and report', () async {
    final reviewJson = {
      'id': 'r-1',
      'stars': 4,
      'text': 'Sedap!',
      'author': 'Aina',
      'mine': false,
      'hidden': false,
      'createdAt': '2026-11-04 10:00:00',
      'updatedAt': '2026-11-04 10:00:00',
      'votes': {'up': 2, 'down': 1, 'mine': null},
      'reported': false,
    };
    final repo = make((request) {
      if (request.path.endsWith('/reviews')) {
        return (
          200,
          {
            'branch': {
              'id': 'b-1',
              'name': 'Kedai',
              'label': 'Kedai Bangsar',
              'rating': {
                'average': 4.3,
                'count': 7,
                'mine': 4,
                'canRate': true,
                'reviewCount': 1,
                'myReview': true,
              },
            },
            'reviews': [reviewJson],
            'nextOffset': null,
          },
        );
      }
      if (request.path.endsWith('/vote')) {
        return (
          200,
          {
            'votes': {'up': 3, 'down': 0, 'mine': 'up'},
          },
        );
      }
      if (request.path.endsWith('/report')) return (200, {});
      return (
        200,
        {
          'rating': {
            'average': 4.3,
            'count': 7,
            'mine': 4,
            'canRate': true,
            'reviewCount': 1,
            'myReview': true,
          },
          'review': reviewJson,
        },
      );
    });

    final saved = await repo.saveReview('b-1', 4, 'Sedap!');
    expect(adapter.requests.first.method, 'PUT');
    expect(adapter.requests.first.path, '/places/branches/b-1/review');
    expect(adapter.requests.first.data, {
      'stars': 4,
      'text': 'Sedap!',
      'anonymous': false,
    });
    expect(saved.review?.text, 'Sedap!');
    expect(saved.rating.reviewCount, 1);

    final page = await repo.reviews('b-1');
    expect(page.branchName, 'Kedai');
    expect(page.reviews.single.author, 'Aina');
    expect(page.reviews.single.votes.up, 2);

    final votes = await repo.voteReview('r-1', ReviewVote.up);
    expect(adapter.requests.last.method, 'PUT');
    expect(adapter.requests.last.data, {'vote': 'up'});
    expect(votes.mine, ReviewVote.up);

    await repo.reportReview('r-1', ReviewReason.spam, 'Spam');
    expect(adapter.requests.last.path, '/places/reviews/r-1/report');
    expect(adapter.requests.last.data, {'reason': 'spam', 'note': 'Spam'});
  });

  test('owner AI draft: POST and parse the branch suggestion', () async {
    final repo = make(
      (_) => (
        200,
        {
          'draft': {
            'label': 'AI Branch',
            'address': 'Jalan AI',
            'city': 'Bangi',
            'state': 'Selangor',
            'lat': 2.99,
            'lng': 101.79,
          },
          'sources': ['nominatim'],
          'aiUsed': true,
          'changed': true,
          'summary': 'Cleaned from the map.',
          'warnings': <String>[],
        },
      ),
    );
    final s = await repo.suggestBranch('b-1');
    expect(adapter.requests.single.method, 'POST');
    expect(adapter.requests.single.path, '/places/branches/b-1/suggest');
    expect(
      adapter.requests.single.receiveTimeout,
      const Duration(seconds: 240),
    );
    expect(s.draft.label, 'AI Branch');
    expect(s.draft.lat, 2.99);
    expect(s.sources, ['nominatim']);
    expect(s.aiUsed, true);
    expect(s.changed, true);
  });

  test('owner branch edit: PATCH text and optional coordinates', () async {
    final repo = make((_) => (200, {}));
    await repo.updateBranch(
      'b-1',
      label: 'Kedai Baru',
      address: null,
      city: 'Bangi',
      state: null,
      lat: 2.99,
      lng: 101.79,
    );
    final request = adapter.requests.single;
    expect([request.method, request.path], ['PATCH', '/places/branches/b-1']);
    expect(request.data, {
      'label': 'Kedai Baru',
      'address': null,
      'city': 'Bangi',
      'state': null,
      'lat': 2.99,
      'lng': 101.79,
      'scope': 'self',
    });
  });

  test(
    'Check branches: POST the restaurant, read what was merged and removed',
    () async {
      final repo = make((_) => (200, {'merged': 2, 'removed': 1}));
      expect(await repo.tidyBranches('r-1'), (merged: 2, removed: 1));
      expect(adapter.requests.single.path, '/places/restaurants/r-1/tidy');
      expect(adapter.requests.single.receiveTimeout, aiWait);
    },
  );

  test('find location reads why nothing was found', () async {
    for (final (body, want) in [
      ({'found': false, 'result': 'tried_today'}, LocateResult.triedToday),
      ({'found': false, 'result': 'not_found'}, LocateResult.notFound),
      ({'found': false}, LocateResult.notFound), // an API from before 'result'
    ]) {
      expect(await make((o) => (200, body)).locate('b-1'), want);
    }
  });

  group('public places', () {
    test('visibility parses; unknown -> family; private getter', () {
      expect(placeFromJson(placeJson).visibility, SaveVisibility.family);
      final p = placeFromJson({
        ...placeJson,
        'visibility': 'private',
        'anonymous': true,
      });
      expect(p.visibility, SaveVisibility.private);
      expect(p.private, isTrue);
      expect(p.anonymous, isTrue);
      expect(
        placeFromJson({...placeJson, 'visibility': 'wat'}).visibility,
        SaveVisibility.family,
      );
      expect(
        placeFromJson({...placeJson, 'visibility': 'public'}).visibility,
        SaveVisibility.public,
      );
    });

    test(
      'setVisibility PATCHes visibility, anonymous only when given',
      () async {
        final repo = make((_) => (200, {}));
        await repo.setVisibility('p-1', SaveVisibility.public, anonymous: true);
        await repo.setVisibility('p-1', SaveVisibility.private);
        expect(adapter.requests[0].method, 'PATCH');
        expect(adapter.requests[0].path, '/places/p-1');
        expect(adapter.requests[0].data, {
          'visibility': 'public',
          'anonymous': true,
        });
        expect(adapter.requests[1].data, {'visibility': 'private'});
      },
    );

    test('savePoi sends visibility and anonymous too', () async {
      final repo = make((_) => (200, placeJson));
      await repo.savePoi('o-1', visibility: SaveVisibility.private);
      expect(adapter.requests.single.data, {
        'poiId': 'o-1',
        'visibility': 'private',
        'anonymous': false,
      });
    });

    test('savedBy reads the page and passes the cursor', () async {
      final repo = make(
        (_) => (
          200,
          {
            'count': 5,
            'savers': [
              {
                'saveId': 's-1',
                'userId': 'u-9',
                'name': 'sa***h',
                'avatar': null,
                'note': 'Sedap',
                'anonymous': true,
                'mine': false,
              },
            ],
            'next': 'c2',
          },
        ),
      );
      final page = await repo.savedBy('r-1', cursor: 'c1');
      expect(adapter.requests.single.path, '/places/r-1/saved-by');
      expect(adapter.requests.single.queryParameters, {'cursor': 'c1'});
      expect(page.count, 5);
      expect(page.next, 'c2');
      expect(page.savers.single.saveId, 's-1');
      expect(page.savers.single.userId, 'u-9');
      expect(page.savers.single.anonymous, isTrue);
      expect(page.savers.single.note, 'Sedap');
    });

    test('reportNote POSTs the reason', () async {
      final repo = make((_) => (200, {'ok': true}));
      await repo.reportNote('s-1', ReviewReason.wrongInfo);
      expect(adapter.requests.single.path, '/places/saves/s-1/report');
      expect(adapter.requests.single.data, {'reason': 'wrong_info'});
    });

    test('saveReview always sends anonymous; the review reads it', () async {
      final repo = make(
        (_) => (
          200,
          {
            'rating': {'average': 4.0, 'count': 1},
            'review': {
              'id': 'rv-1',
              'stars': 4,
              'text': 'Sedap!',
              'author': 'me',
              'anonymous': true,
              'createdAt': '2026-11-02 12:00:00',
              'updatedAt': '2026-11-02 12:00:00',
            },
          },
        ),
      );
      final r = await repo.saveReview('b-1', 4, 'Sedap!', anonymous: true);
      expect(adapter.requests.single.data, {
        'stars': 4,
        'text': 'Sedap!',
        'anonymous': true,
      });
      expect(r.review!.anonymous, isTrue);
      expect(r.review!.avatar, isNull);
    });
  });
}
