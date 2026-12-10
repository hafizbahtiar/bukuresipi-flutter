import 'package:bukuresipi_flutter/core/network/api_client.dart';
import 'package:bukuresipi_flutter/core/storage/token_store.dart';
import 'package:bukuresipi_flutter/features/owner/data/owner_repository_impl.dart';
import 'package:bukuresipi_flutter/features/owner/domain/owner.dart';
import 'package:bukuresipi_flutter/features/places/domain/saver.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fakes.dart';
import '../owner_fixtures.dart';

void main() {
  late FakeAdapter adapter;
  OwnerRepositoryImpl make((int, Object?) Function(RequestOptions) answer) {
    adapter = FakeAdapter(answer);
    final api = ApiClient(
      baseUrl: 'https://api.test',
      tokens: MemoryTokenStore(const Tokens(access: 'a', refresh: 'r')),
      appVersion: '1.0.0',
      adapter: adapter,
    );
    return OwnerRepositoryImpl(api.dio);
  }

  test('stats are read with every meter', () async {
    final repo = make(
      (_) => (
        200,
        {
          'users': {'total': 12, 'newThisWeek': 3},
          'shares': {'today': 7, 'failedToday': 2},
          'meters': [
            {
              'code': 'geo:nominatim',
              'name': 'Nominatim',
              'vendorUrl': null,
              'freeUnits': null,
              'cap': 100,
              'active': true,
              'used': 90,
            },
          ],
        },
      ),
    );
    final s = await repo.getStats();
    expect(
      [s.usersTotal, s.usersNewThisWeek, s.sharesToday, s.failedToday],
      [12, 3, 7, 2],
    );
    expect(s.meters.single.share, 0.9);
  });

  test(
    'a meter change PATCHes only what changed; the code is escaped in the path',
    () async {
      final repo = make(
        (_) => (
          200,
          {
            'code': 'geo:nominatim',
            'name': 'N',
            'cap': 50,
            'active': false,
            'used': 1,
          },
        ),
      );
      final m = await repo.updateMeter('geo:nominatim', cap: 50, period: 'day');
      expect(adapter.requests.single.method, 'PATCH');
      expect(adapter.requests.single.path, '/owner/meters/geo%3Anominatim');
      expect(adapter.requests.single.data, {'cap': 50, 'period': 'day'});
      expect([m.cap, m.active], [50, false]);
    },
  );

  test('users are searched with q; failed shares carry their gaps', () async {
    final repo = make(
      (o) => o.path == '/owner/users'
          ? (
              200,
              {
                'users': [
                  {
                    'id': 'u1',
                    'email': 'siti@b.c',
                    'role': 'user',
                    'verified': false,
                    'createdAt': '2026-11-01 08:00:00',
                    'shares': 2,
                  },
                ],
              },
            )
          : (
              200,
              {
                'shares': [
                  {
                    'id': 's1',
                    'createdAt': '2026-11-02 12:00:00',
                    'status': 'done',
                    'kind': 'other',
                    'input': 'url',
                    'platform': 'tiktok',
                    'sourceUrl': 'https://vt.tiktok.com/x',
                    'error': null,
                    'gaps': ['unreadable'],
                    'caption': null,
                  },
                ],
              },
            ),
    );
    final users = await repo.listUsers(query: 'siti');
    expect(adapter.requests.single.queryParameters, {'q': 'siti'});
    expect(
      [users.single.email, users.single.verified, users.single.shares],
      ['siti@b.c', false, 2],
    );
    final shares = await repo.failedShares();
    expect(shares.single.gaps, ['unreadable']);
    expect(shares.single.createdAt.isUtc, isTrue);
  });

  test('aiSettings reads providers, the default and uses', () async {
    final repo = make((_) => (200, aiSettingsJson));
    final ai = await repo.aiSettings();
    expect(adapter.requests.single.path, '/owner/ai');
    final model = ai.providers.single.models.single;
    expect(model.name, 'DeepSeek v4.1 Flash');
    expect(model.reasoning, ['off', 'low', 'high', 'max']);
    expect(ai.providers.single.configured, isTrue);
    expect(ai.defaults.reasoning, 'off');
    expect(ai.uses.map((u) => u.id), [
      'share_extract',
      'place_draft',
      'receipt_read',
    ]);
    expect(ai.uses.first.budget, isTrue);
    expect(ai.uses.first.setting, isNull);
    expect(ai.uses[1].setting?.reasoning, 'high');
    expect(ai.uses.last.images, isTrue);
  });

  test('saveAiSetting PUTs /owner/ai/<use>; clearAiSetting DELETEs', () async {
    final repo = make((_) => (200, aiSettingsJson));
    await repo.saveAiSetting('place_draft', (
      provider: 'commandcode',
      model: 'deepseek/deepseek-v4.1-flash',
      reasoning: 'max',
    ));
    expect(adapter.requests.last.method, 'PUT');
    expect(adapter.requests.last.path, '/owner/ai/place_draft');
    expect(adapter.requests.last.data, {
      'provider': 'commandcode',
      'model': 'deepseek/deepseek-v4.1-flash',
      'reasoning': 'max',
    });
    await repo.clearAiSetting('place_draft');
    expect(adapter.requests.last.method, 'DELETE');
    expect(adapter.requests.last.path, '/owner/ai/place_draft');
  });

  group('public places', () {
    test('restaurant groups page with q, filter and cursor', () async {
      final repo = make(
        (_) => (
          200,
          {
            'places': [
              {
                'placeId': 'r-1',
                'name': 'Pelita',
                'locationSummary': 'KL',
                'branchCount': 3,
                'saves': 3,
                'openReports': 1,
                'hiddenBranches': 2,
                'handPinBranches': 2,
                'hiddenHandPinBranches': 1,
                'closedBranches': 1,
                'noPinBranches': 1,
                'cover': 'cv-1',
              },
            ],
            'next': 'n1',
          },
        ),
      );
      final page = await repo.places(
        q: 'pel',
        filter: OwnerPlaceFilter.handPin,
        cursor: 'c0',
      );
      expect(adapter.requests.single.path, '/owner/places');
      expect(adapter.requests.single.queryParameters, {
        'q': 'pel',
        'filter': 'hand_pin',
        'cursor': 'c0',
      });
      expect(page.next, 'n1');
      final p = page.places.single;
      expect(
        [p.branchCount, p.saves, p.openReports, p.closedBranches],
        [3, 3, 1, 1],
      );
      expect(p.hidden, OwnerPlaceHidden.handPin);
      expect(p.lat, isNull);
      expect(p.cover, 'cv-1');
    });

    test('restaurant group detail parses every branch certificate and halal fields', () async {
      final repo = make(
        (_) => (
          200,
          {
            'place': {
              'placeId': 'r-1',
              'name': 'Pelita',
              'cover': 'cv-1',
              'locationSummary': 'KL',
              'branchCount': 1,
              'saves': 3,
              'openReports': 1,
              'hiddenBranches': 0,
              'handPinBranches': 0,
              'hiddenHandPinBranches': 0,
              'closedBranches': 0,
              'noPinBranches': 0,
            },
            'restaurant': {
              'id': 'r-1',
              'name': 'Pelita',
              'category': 'food',
              'subcategory': 'mamak',
              'cuisine': 'Mamak',
              'halalClaim': 'says_halal',
              'halalQuote': 'From the post',
              'halalSourceUrl': 'https://example.test/post',
              'cover': 'cv-1',
              'halalBrand': {
                'outlets': 12,
                'url': 'https://example.test/brand',
              },
            },
            'branches': [
              {
                'branchId': 'b-1',
                'placeId': 'r-1',
                'name': 'Pelita',
                'label': 'Ampang',
                'address': 'Jalan Ampang',
                'city': 'KL',
                'state': 'WP',
                'lat': 3.1,
                'lng': 101.7,
                'pinSource': 'owner',
                'saves': 3,
                'openReports': 1,
                'closed': false,
                'hidden': null,
                'cover': 'cv-1',
                'halalCert': {
                  'premise': 'PELITA AMPANG',
                  'expiresOn': '2027-12-31',
                  'url': 'https://example.test/cert',
                  'checkedAt': 1790000000000,
                },
              },
            ],
          },
        ),
      );
      final page = await repo.placeBranches('r-1');
      expect(adapter.requests.single.path, '/owner/places/r-1/branches');
      expect(page.restaurant.halalQuote, 'From the post');
      expect(page.restaurant.halalBrand?.outlets, 12);
      expect(page.branches.single.halalCert?.premise, 'PELITA AMPANG');
      expect(
        page.branches.single.branch.halalCert?.url,
        'https://example.test/cert',
      );
    });

    test('place reads the detail', () async {
      final repo = make(
        (_) => (
          200,
          {
            'branch': {
              'branchId': 'b-1',
              'placeId': 'r-1',
              'name': 'Pelita',
              'label': 'Ampang',
              'address': 'Jalan Ampang',
              'city': 'KL',
              'state': 'WP',
              'lat': 3.1,
              'lng': 101.7,
              'pinSource': 'owner',
              'closedAt': '2026-11-02 12:00:00',
              'cover': 'branch-c1',
              'rating': {
                'average': 4.3,
                'count': 7,
                'mine': 5,
                'canRate': false,
                'reviewCount': 2,
                'myReview': true,
              },
            },
            'halalCert': null,
            'cover': 'c1',
            'restaurant': {
              'id': 'r-1',
              'name': 'Pelita',
              'category': 'food',
              'subcategory': 'mamak',
              'cuisine': 'Mamak',
              'halalClaim': null,
              'halalQuote': null,
              'halalSourceUrl': null,
              'cover': 'c1',
              'halalBrand': null,
            },
            'savers': [
              {
                'userId': 'u-9',
                'name': 'Aminah',
                'avatar': null,
                'visibility': 'public',
                'anonymous': true,
                'note': 'ok',
              },
            ],
            'reports': [
              {'field': 'hours', 'count': 2, 'summary': null},
            ],
            'schedule': [],
            'marketDays': [
              {'day': 1, 'opens': '17:00', 'closes': '23:00'},
            ],
          },
        ),
      );
      final d = await repo.place('b-1');
      expect(adapter.requests.single.path, '/owner/places/b-1');
      expect(d.name, 'Pelita');
      expect(d.closed, isTrue);
      expect(d.cover, 'c1');
      expect(d.branchCover, 'branch-c1');
      expect(d.branch.cover, 'branch-c1');
      expect(d.rating.average, 4.3);
      expect(d.rating.count, 7);
      expect(d.rating.reviewCount, 2);
      expect(d.branch.rating.mine, 5);
      expect(d.restaurant.cuisine, 'Mamak');
      expect(d.restaurant.subcategory, 'mamak');
      expect(d.savers.single.userId, 'u-9');
      expect(d.savers.single.visibility, SaveVisibility.public);
      expect(d.savers.single.anonymous, isTrue);
      expect(d.reports.single.count, 2);
      expect(d.marketDays.single.day, 1);
    });

    test(
      'a note the author cleared (note: null) does not break the lists',
      () async {
        final repo = make(
          (o) => switch (o.path) {
            '/owner/note-reports' => (
              200,
              {
                'reports': [
                  {
                    'saveId': 's-1',
                    'note': null,
                    'author': 'Ali',
                    'place': 'Pelita',
                    'count': 1,
                    'reasons': ['spam'],
                    'latestAt': '2026-11-02 12:00:00',
                  },
                ],
              },
            ),
            _ => (
              200,
              {
                'recipes': [],
                'reviews': [],
                'notes': [
                  {
                    'saveId': 's-2',
                    'note': null,
                    'author': 'Ali',
                    'place': 'Pelita',
                    'hiddenAt': '2026-11-02 12:00:00',
                  },
                ],
              },
            ),
          },
        );
        expect((await repo.noteReports()).single.note, '');
        expect((await repo.hiddenContent()).notes.single.note, '');
      },
    );

    test('note reports: read, resolve, hidden notes, unhide', () async {
      final repo = make(
        (o) => switch (o.path) {
          '/owner/note-reports' => (
            200,
            {
              'reports': [
                {
                  'saveId': 's-1',
                  'note': 'spam',
                  'author': 'Ali',
                  'place': 'Pelita',
                  'count': 2,
                  'reasons': ['spam'],
                  'latestAt': '2026-11-02 12:00:00',
                },
              ],
            },
          ),
          '/owner/hidden' => (
            200,
            {
              'recipes': [],
              'reviews': [],
              'notes': [
                {
                  'saveId': 's-2',
                  'note': 'bad',
                  'author': 'Ali',
                  'place': 'Pelita',
                  'hiddenAt': '2026-11-02 12:00:00',
                },
              ],
            },
          ),
          _ => (204, null),
        },
      );
      final r = (await repo.noteReports()).single;
      expect(
        [r.saveId, r.count, r.reasons],
        [
          's-1',
          2,
          ['spam'],
        ],
      );
      await repo.resolveNoteReport('s-1', hide: true);
      expect(adapter.requests.last.path, '/owner/note-reports/resolve');
      expect(adapter.requests.last.data, {'saveId': 's-1', 'action': 'hide'});
      expect((await repo.hiddenContent()).notes.single.saveId, 's-2');
      await repo.unhideNote('s-2');
      expect(adapter.requests.last.method, 'DELETE');
      expect(adapter.requests.last.path, '/owner/saves/s-2/hidden');
    });
  });
}
