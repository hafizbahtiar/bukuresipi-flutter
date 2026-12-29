import 'dart:async';

import 'dart:typed_data';

import 'package:bukuresipi_flutter/features/places/domain/market.dart';
import 'package:bukuresipi_flutter/features/places/domain/nearby_branch.dart';
import 'package:bukuresipi_flutter/features/places/domain/place.dart';
import 'package:bukuresipi_flutter/features/places/domain/places_repository.dart';
import 'package:bukuresipi_flutter/features/places/domain/rating.dart';
import 'package:bukuresipi_flutter/features/places/domain/saver.dart';
import 'package:bukuresipi_flutter/features/places/domain/report.dart';
import 'package:bukuresipi_flutter/features/places/domain/review.dart';

const placeJson = {
  'id': 'p-1',
  'note': 'Dishes: Ayam goreng',
  'createdAt': '2026-11-02 12:00:00',
  'branchId': 'b-2',
  'sourceUrl': 'https://www.tiktok.com/@makan/video/1',
  'restaurant': {
    'id': 'r-1',
    'name': 'Nasi Kandar Pelita',
    'category': 'food',
    'subcategory': null,
    'cuisine': null,
    'halalClaim': 'says_halal',
    'halalQuote': 'Halal ya',
    'halalSourceUrl': 'https://www.tiktok.com/@makan/video/1',
  },
  'branches': [
    {
      'id': 'b-1',
      'label': 'Pelita Mars',
      'address': null,
      'city': null,
      'state': null,
      'lat': null,
      'lng': null,
    },
    {
      'id': 'b-2',
      'label': 'Pelita Jalan Ampang',
      'address': 'Jalan Ampang',
      'city': 'Kuala Lumpur',
      'state': null,
      'lat': 3.1579,
      'lng': 101.7123,
      'pinSource': 'user',
      'halalCert': {
        'premise': 'NASI KANDAR PELITA - JALAN AMPANG',
        'expiresOn': '2026-11-30',
        'url': 'https://www.halal.gov.my/index.php?cari=pelita',
        'checkedAt': 1794873600000,
      },
    },
  ],
};

Place place({
  String id = 'p-1',
  String name = 'Nasi Kandar Pelita',
  double? lat = 3.1579,
  String? halal = 'says_halal',
  String? sourceUrl,
  RatingSummary? rating,
  HalalCert? cert,
  ({int outlets, String url})? brand,
  bool visited = false,
  bool regular = false,
  bool mine = true,
  SaveVisibility visibility = SaveVisibility.family,
  bool anonymous = false,
  String? restaurantCover,
  String? branchCover,
  String? shareId,
  List<({String? name, bool isMe, String? userId, String? avatar})> savedBy =
      const [],
}) => Place(
  id: id,
  visibility: visibility,
  anonymous: anonymous,
  mine: mine,
  savedBy: savedBy,
  shareId: shareId,
  visited: visited,
  regular: regular,
  sourceUrl: sourceUrl,
  note: null,
  createdAt: DateTime.utc(2026, 11, 2),
  branchId: 'b-1',
  restaurant: PlaceRestaurant(
    id: 'r-$id',
    name: name,
    halalClaim: halal,
    halalQuote: halal == null ? null : 'Halal ya',
    halalSourceUrl: halal == null
        ? null
        : 'https://www.tiktok.com/@makan/video/1',
    cover: restaurantCover,
    halalBrand: brand,
  ),
  branches: [
    Branch(
      id: 'b-1',
      label: '$name Ampang',
      lat: lat,
      lng: lat == null ? null : 101.7,
      pinSource: lat == null ? null : 'osm',
      cover: branchCover,
      rating: rating ?? const RatingSummary(),
      halalCert: cert,
    ),
  ],
);

const nearbyBranchJson = {
  'branchId': 'b-1',
  'placeId': 'r-1',
  'name': 'Kedai Sederhana',
  'label': 'Kedai Sederhana Bangsar',
  'address': 'Jalan Telawi',
  'lat': 3.16,
  'lng': 101.71,
  'distanceM': 2400,
  'cuisine': 'Melayu',
  'halalClaim': 'says_halal',
  'halalQuote': 'Halal ya',
  'halalSourceUrl': 'https://www.tiktok.com/@makan/video/1',
  'saved': false,
  'savedPlaceId': null,
};

NearbyBranch nearbyBranch({
  String branchId = 'b-1',
  String name = 'Kedai Sederhana',
  double lat = 3.16,
  double lng = 101.71,
  int distanceM = 2400,
  bool saved = false,
  String? savedPlaceId,
  String? cover,
  RatingSummary? rating,
  HalalCert? cert,
  String? cuisine = 'Melayu',
  List<MarketDay> schedule = const [],
}) => NearbyBranch(
  branchId: branchId,
  placeId: 'r-1',
  name: name,
  label: 'Kedai Sederhana Bangsar',
  address: 'Jalan Telawi',
  lat: lat,
  lng: lng,
  distanceM: distanceM,
  cuisine: cuisine,
  halalClaim: 'says_halal',
  halalQuote: 'Halal ya',
  halalSourceUrl: 'https://www.tiktok.com/@makan/video/1',
  schedule: schedule,
  saved: saved,
  savedPlaceId: savedPlaceId,
  cover: cover,
  rating: rating ?? const RatingSummary(),
  halalCert: cert,
);

class FakePlaces implements PlacesRepository {
  List<Place> places = [];
  Object? error;
  final removed = <String>[];
  final notes = <String, String?>{};
  List<NearbyBranch> nearbyResults = [];
  Object? nearbyError;
  final nearbyCalls = <(double, double, double)>[];
  final savedBranches = <String>[];
  Object? saveBranchError;
  Place? saveBranchResult;
  final reports = <ReportDraft>[];
  Object? reportError;

  /// How many times [list] was asked; [hold] keeps the next answer waiting until completed.
  int lists = 0;
  Completer<void>? hold;

  @override
  Future<List<Place>> list() async {
    lists++;
    final snapshot = places;
    if (hold case final h?) {
      hold = null;
      await h.future;
    }
    if (error != null) throw error!;
    return snapshot;
  }

  @override
  Future<List<NearbyBranch>> nearby(double lat, double lng, double km) async {
    nearbyCalls.add((lat, lng, km));
    if (nearbyError != null) throw nearbyError!;
    return nearbyResults;
  }

  List<Market> marketResults = const [];
  Object? marketError;
  ({bool market, List<MarketDay> days}) schedule = (
    market: false,
    days: const [],
  );
  Object? setScheduleError;
  final setSchedules = <(String, List<MarketDay>)>[];

  List<String> branchCoverPhotoResults = const [];
  List<String> restaurantCoverPhotoResults = const [];
  Object? branchCoverPhotoSearchError;
  Object? restaurantCoverPhotoSearchError;
  final branchCoverPhotoSearches = <String>[];
  final restaurantCoverPhotoSearches = <String>[];

  @override
  Future<List<String>> searchBranchCoverPhotos(String branchId) async {
    branchCoverPhotoSearches.add(branchId);
    if (branchCoverPhotoSearchError != null) {
      throw branchCoverPhotoSearchError!;
    }
    return branchCoverPhotoResults;
  }

  @override
  Future<List<String>> searchRestaurantCoverPhotos(String placeId) async {
    restaurantCoverPhotoSearches.add(placeId);
    if (restaurantCoverPhotoSearchError != null) {
      throw restaurantCoverPhotoSearchError!;
    }
    return restaurantCoverPhotoResults;
  }

  @override
  Future<List<Market>> markets(double lat, double lng, double km) async {
    if (marketError != null) throw marketError!;
    return marketResults;
  }

  @override
  Future<({bool market, List<MarketDay> days})> branchSchedule(
    String branchId,
  ) async => schedule;

  @override
  Future<void> setSchedule(String branchId, List<MarketDay> days) async {
    if (setScheduleError != null) throw setScheduleError!;
    setSchedules.add((branchId, days));
  }

  List<PlaceHit> searchHits = const [];
  final searches = <(String, bool)>[];
  final savedPois = <String>[];

  /// What each save sent: (branch or poi id, visibility, anonymous).
  final saves = <(String, SaveVisibility, bool)>[];

  /// What each [setVisibility] sent as `anonymous` (null = not sent), by place id.
  final anonymousSent = <String, bool?>{};

  @override
  Future<List<PlaceHit>> search(
    String query,
    double lat,
    double lng, {
    bool submit = false,
  }) async {
    searches.add((query, submit));
    return searchHits;
  }

  List<String> recent = const [];
  @override
  Future<List<String>> recentSearches() async => recent;

  List<String> coverIds = const [];
  String? currentCover;
  final coverPicks = <String?>[];

  @override
  Future<Uint8List?> placeCover(
    String placeId,
    String cover, {
    bool small = false,
  }) async => null;

  @override
  Future<Uint8List?> branchCover(String branchId, String cover) async => null;

  /// Branch cover calls: (branch, url, `file:PATH` for an upload, or null).
  final branchCovers = <(String, String?)>[];
  Object? branchCoverUploadError;

  @override
  Future<void> setBranchCover(String branchId, String? url) async =>
      branchCovers.add((branchId, url));

  @override
  Future<void> uploadBranchCover(String branchId, String path) async {
    if (branchCoverUploadError != null) throw branchCoverUploadError!;
    branchCovers.add((branchId, 'file:$path'));
  }

  @override
  Future<({List<String> covers, String? current})> coverCandidates(
    String placeId,
  ) async => (covers: coverIds, current: currentCover);

  @override
  Future<Uint8List?> coverCandidate(String placeId, String cover) async => null;

  @override
  Future<void> setRestaurantCover(String placeId, String? cover) async {
    coverPicks.add(cover);
    currentCover = cover;
  }

  /// [uploadRestaurantCover] calls: (restaurant, file path).
  final coverUploads = <(String, String)>[];

  @override
  Future<void> uploadRestaurantCover(String placeId, String path) async =>
      coverUploads.add((placeId, path));

  /// What "Check JAKIM" answers, and the branches / places it was asked for.
  JakimCheck halalCheck = (
    status: 'none',
    url: null,
    rows: const [],
    pick: null,
  );
  JakimOutlets outlets = (status: 'ok', url: null, rows: const [], more: false);

  /// `branch:ID` per branch check, `place:ID` (or `place:ID:q`) per outlet list.
  final halalChecks = <String>[];

  BranchCompany company = const BranchCompany();
  BranchCompany refreshed = const BranchCompany(status: 'none');

  /// `get:ID` / `refresh:ID` per company call.
  final companyCalls = <String>[];

  /// What [prices] answers.
  List<MenuPrice> pricesList = const [];

  @override
  Future<List<MenuPrice>> prices(String placeId) async => pricesList;

  /// What [placeCompanies] answers.
  PlaceCompanies placeCompaniesList = const [];

  @override
  Future<PlaceCompanies> placeCompanies(String placeId) async {
    companyCalls.add('list:$placeId');
    return placeCompaniesList;
  }

  @override
  Future<BranchCompany> copyBranchCompany(String branchId, String from) async {
    companyCalls.add('copy:$branchId:$from');
    return company = copied;
  }

  /// What [copyBranchCompany] answers.
  BranchCompany copied = const BranchCompany();

  @override
  Future<BranchCompany> branchCompany(
    String branchId, {
    bool refresh = false,
  }) async {
    companyCalls.add('${refresh ? 'refresh' : 'get'}:$branchId');
    return refresh ? (company = refreshed) : company;
  }

  @override
  Future<JakimCheck> checkHalalBranch(String branchId, {String? q}) async {
    halalChecks.add(q == null ? 'branch:$branchId' : 'branch:$branchId:$q');
    return halalCheck;
  }

  @override
  Future<JakimOutlets> placeOutlets(String placeId, {String? q}) async {
    halalChecks.add(q == null ? 'place:$placeId' : 'place:$placeId:$q');
    return outlets;
  }

  /// [setHalalCert] calls: (branch, JAKIM outlet or null, directory url).
  final halalCerts = <(String, String?, String)>[];

  @override
  Future<void> setHalalCert(String branchId, JakimRow? row, String url) async =>
      halalCerts.add((branchId, row?.premise, url));

  /// [setRestaurantCoverUrl] calls: (restaurant, photo url).
  final coverUrls = <(String, String)>[];
  Object? coverUrlError;

  @override
  Future<void> setRestaurantCoverUrl(String placeId, String url) async {
    coverUrls.add((placeId, url));
    if (coverUrlError != null) throw coverUrlError!;
  }

  @override
  Future<Place> savePoi(
    String poiId, {
    SaveVisibility visibility = SaveVisibility.public,
    bool anonymous = false,
  }) async {
    savedPois.add(poiId);
    saves.add((poiId, visibility, anonymous));
    return saveBranchResult ??
        place(visibility: visibility, anonymous: anonymous);
  }

  @override
  Future<Place> saveBranch(
    String branchId, {
    SaveVisibility visibility = SaveVisibility.public,
    bool anonymous = false,
  }) async {
    if (saveBranchError != null) throw saveBranchError!;
    savedBranches.add(branchId);
    saves.add((branchId, visibility, anonymous));
    return saveBranchResult ??
        place(visibility: visibility, anonymous: anonymous);
  }

  @override
  Future<void> report(ReportDraft draft) async {
    if (reportError != null) throw reportError!;
    reports.add(draft);
  }

  @override
  Future<void> updateNote(String id, String? note) async {
    if (error != null) throw error!;
    notes[id] = note;
  }

  final visibilities = <String, SaveVisibility>{};

  @override
  Future<void> setVisibility(
    String id,
    SaveVisibility v, {
    bool? anonymous,
  }) async {
    if (error != null) throw error!;
    visibilities[id] = v;
    anonymousSent[id] = anonymous;
  }

  SaversPage saversPage = const SaversPage(count: 0, savers: []);

  /// A page by the cursor that asks for it (null = the first); a cursor with no entry answers [saversPage].
  final saversByCursor = <String, SaversPage>{};
  final savedByCalls = <(String, String?)>[];
  Object? savedByError;
  Completer<void>? savedByHold;
  Object? reportNoteError;
  final noteReports = <(String, ReviewReason)>[];

  @override
  Future<SaversPage> savedBy(String placeId, {String? cursor}) async {
    savedByCalls.add((placeId, cursor));
    if (savedByHold case final h?) await h.future;
    if (savedByError != null) throw savedByError!;
    return saversByCursor[cursor] ?? saversPage;
  }

  @override
  Future<void> reportNote(String saveId, ReviewReason reason) async {
    if (reportNoteError != null) throw reportNoteError!;
    noteReports.add((saveId, reason));
  }

  final myBranches = <String, String>{};

  @override
  Future<void> setBranch(String id, String branchId) async {
    if (error != null) throw error!;
    myBranches[id] = branchId;
  }

  final pins = <(String, double, double)>[];
  final located = <String>[];
  final deletedBranches = <String>[];
  final tidied = <String>[];
  final branchUpdates =
      <
        ({
          String id,
          String? label,
          String? address,
          String? city,
          String? state,
          double? lat,
          double? lng,
          BranchEditScope scope,
        })
      >[];
  final suggested = <String>[];
  final ratingCalls = <(String, int?)>[];
  RatingSummary ratingResult = const RatingSummary();
  Object? ratingError;
  final reviewSaves = <(String, int, String, bool)>[];
  final reviewRemoves = <String>[];
  final reviewVotes = <(String, ReviewVote?)>[];
  final reviewReports = <(String, ReviewReason, String?)>[];
  ReviewPage? reviewPage;
  ReviewVotes voteResult = const ReviewVotes();
  Review? savedReview;
  Object? reviewError;
  BranchSuggestion suggestion = const BranchSuggestion(
    draft: BranchDraft(),
    sources: [],
    aiUsed: false,
    changed: false,
  );

  /// (from, into, name) per merge.
  final merges = <(List<String>, String, String?)>[];

  @override
  Future<void> mergePlaces(
    List<String> from,
    String into, {
    String? name,
  }) async => merges.add((from, into, name));

  @override
  Future<({int merged, int removed})> tidyBranches(String placeId) async {
    tidied.add(placeId);
    return (merged: 1, removed: 1);
  }

  LocateResult locateResult = LocateResult.found;

  @override
  Future<void> setPin(String branchId, double lat, double lng) async =>
      pins.add((branchId, lat, lng));

  @override
  Future<LocateResult> locate(String branchId) async {
    located.add(branchId);
    return locateResult;
  }

  @override
  Future<void> deleteBranch(String branchId) async =>
      deletedBranches.add(branchId);

  /// [updatePlace] calls: (restaurant, name, category, subcategory, cuisine).
  final restaurantUpdates = <(String, String, String, String?, String?)>[];
  Object? restaurantUpdateError;

  @override
  Future<void> updatePlace(
    String placeId, {
    required String name,
    required String category,
    String? subcategory,
    String? cuisine,
  }) async {
    if (restaurantUpdateError != null) throw restaurantUpdateError!;
    restaurantUpdates.add((placeId, name, category, subcategory, cuisine));
  }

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
  }) async {
    if (error != null) throw error!;
    branchUpdates.add((
      id: branchId,
      label: label,
      address: address,
      city: city,
      state: state,
      lat: lat,
      lng: lng,
      scope: scope,
    ));
  }

  @override
  Future<BranchSuggestion> suggestBranch(String branchId) async {
    if (error != null) throw error!;
    suggested.add(branchId);
    return suggestion;
  }

  /// [addSiblingBranch] calls: (branch, address, lat, JAKIM premise).
  final siblings = <(String, String?, double?, String?)>[];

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
  }) async => siblings.add((branchId, address, lat, cert?.premise));

  /// What [pinQueries] answers (none by default: the box starts empty).
  Map<String, String> pinDefaults = const {};

  @override
  Future<Map<String, String>> pinQueries(String branchId) async => pinDefaults;

  /// What [searchPin] answers; [pinSearches] records (branch, source, q).
  List<PinHit> pinHits = const [];
  final pinSearches = <(String, String, String?)>[];

  @override
  Future<({String query, List<PinHit> hits})> searchPin(
    String branchId,
    String source, {
    String? q,
  }) async {
    if (error != null) throw error!;
    pinSearches.add((branchId, source, q));
    return (query: q ?? 'Shop, Kuala Lumpur', hits: pinHits);
  }

  List<AreaState> areaList = const [
    (name: 'Kelantan', towns: ['Ketereh', 'Kota Bharu']),
    (name: 'Kuala Lumpur', towns: ['Kuala Lumpur', 'Setapak']),
    (name: 'Selangor', towns: ['Kajang', 'Shah Alam']),
  ];

  @override
  Future<List<AreaState>> areas() async => areaList;

  /// What [pinFromMapsLink] answers; set [error] to make it throw.
  MapsPin mapsPin = (
    lat: 3.1994645,
    lng: 101.6956504,
    name: 'Port Lepak Sentul',
  );
  final mapsLinks = <String>[];

  @override
  Future<MapsPin> pinFromMapsLink(String url) async {
    if (error != null) throw error!;
    mapsLinks.add(url);
    return mapsPin;
  }

  @override
  Future<RatingSummary> rateBranch(String branchId, int stars) async {
    if (ratingError != null) throw ratingError!;
    ratingCalls.add((branchId, stars));
    return ratingResult;
  }

  @override
  Future<RatingSummary> clearRating(String branchId) async {
    if (ratingError != null) throw ratingError!;
    ratingCalls.add((branchId, null));
    return ratingResult;
  }

  @override
  Future<({RatingSummary rating, Review? review})> saveReview(
    String branchId,
    int stars,
    String text, {
    bool anonymous = false,
  }) async {
    if (reviewError != null) throw reviewError!;
    reviewSaves.add((branchId, stars, text, anonymous));
    return (rating: ratingResult, review: savedReview);
  }

  @override
  Future<RatingSummary> removeReview(String branchId) async {
    if (reviewError != null) throw reviewError!;
    reviewRemoves.add(branchId);
    return ratingResult;
  }

  @override
  Future<ReviewPage> reviews(String branchId, {int offset = 0}) async {
    if (reviewError != null) throw reviewError!;
    return reviewPage ??
        ReviewPage(
          branchId: branchId,
          branchName: 'Kedai',
          rating: ratingResult,
          reviews: const [],
        );
  }

  @override
  Future<ReviewVotes> voteReview(String reviewId, ReviewVote? vote) async {
    if (reviewError != null) throw reviewError!;
    reviewVotes.add((reviewId, vote));
    return voteResult;
  }

  @override
  Future<void> reportReview(
    String reviewId,
    ReviewReason reason,
    String? note,
  ) async {
    if (reviewError != null) throw reviewError!;
    reviewReports.add((reviewId, reason, note));
  }

  @override
  Future<void> remove(String id) async {
    if (error != null) throw error!;
    removed.add(id);
  }
}
