import 'package:bukuresipi_flutter/core/network/api_exception.dart';

import 'dart:async';

import 'package:bukuresipi_flutter/features/recipes/domain/recipe.dart';
import 'package:bukuresipi_flutter/features/recipes/domain/recipe_variant.dart';
import 'package:bukuresipi_flutter/features/owner/data/owner_repository_impl.dart';
import 'package:bukuresipi_flutter/features/owner/domain/owner.dart';
import 'package:bukuresipi_flutter/features/owner/domain/owner_repository.dart';
import 'package:bukuresipi_flutter/features/places/domain/market.dart';
import 'package:bukuresipi_flutter/features/places/domain/place.dart';
import 'package:bukuresipi_flutter/features/places/domain/rating.dart';
import 'package:bukuresipi_flutter/features/places/domain/saver.dart';

Meter meter({
  String code = 'geo:nominatim',
  int used = 90,
  int cap = 100,
  bool active = true,
}) =>
    Meter(code: code, name: 'Nominatim', used: used, cap: cap, active: active);

OwnerUser ownerUser(
  String email, {
  bool verified = true,
  int shares = 0,
  String role = 'user',
  ({DateTime? until, String? reason})? ban,
}) => OwnerUser(
  id: 'u-$email',
  email: email,
  role: role,
  verified: verified,
  createdAt: DateTime.utc(2026, 11, 1),
  shares: shares,
  ban: ban,
);

/// GET /owner/ai as the server sends it: one provider, the default, three of the uses (one overridden).
const aiSettingsJson = {
  'providers': [
    {
      'id': 'commandcode',
      'name': 'Command Code',
      'configured': true,
      'models': [
        {
          'id': 'deepseek/deepseek-v4.1-flash',
          'name': 'DeepSeek v4.1 Flash',
          'reasoning': ['off', 'low', 'high', 'max'],
          'images': true,
        },
      ],
    },
  ],
  'default': {
    'provider': 'commandcode',
    'model': 'deepseek/deepseek-v4.1-flash',
    'reasoning': 'off',
  },
  'uses': [
    {'id': 'share_extract', 'budget': true, 'images': false, 'setting': null},
    {
      'id': 'place_draft',
      'budget': false,
      'images': false,
      'setting': {
        'provider': 'commandcode',
        'model': 'deepseek/deepseek-v4.1-flash',
        'reasoning': 'high',
      },
    },
    {'id': 'receipt_read', 'budget': true, 'images': true, 'setting': null},
  ],
};

class FakeOwner implements OwnerRepository {
  OwnerStats stats = OwnerStats(
    usersTotal: 12,
    usersNewThisWeek: 3,
    sharesToday: 7,
    failedToday: 2,
    meters: [meter()],
  );
  List<OwnerUser> users = [];
  List<FailedShare> shares = [];
  List<ReportTicket> tickets = [];
  final queries = <String?>[];
  final reportQueries = <String>[];
  final loggedOut = <String>[];
  final meterUpdates = <(String, int?, String?, bool?)>[];
  final resolved = <(String, String, bool)>[];
  final reviewResolved = <(String, bool)>[];
  Object? reviewReportsError;
  List<ReviewReportGroup> reviewReportGroups = [];
  List<RatingBurst> bursts = [];
  List<Tester> testerList = [];
  final deletedRatings = <String>[];

  @override
  Future<OwnerStats> getStats() async => stats;

  @override
  Future<Meter> updateMeter(
    String code, {
    int? cap,
    String? period,
    bool? active,
  }) async {
    meterUpdates.add((code, cap, period, active));
    final m = stats.meters.firstWhere((m) => m.code == code);
    return Meter(
      code: code,
      name: m.name,
      used: m.used,
      cap: cap ?? m.cap,
      active: active ?? m.active,
      period: period ?? m.period,
    );
  }

  @override
  Future<List<OwnerUser>> listUsers({String? query}) async {
    queries.add(query);
    return [
      for (final u in users)
        if (query == null || u.email.contains(query)) u,
    ];
  }

  @override
  Future<void> endSessions(String userId) async => loggedOut.add(userId);

  /// (user, days, reason); days null = for good.
  final bans = <(String, int?, String)>[];
  final unbans = <String>[];

  /// (user, reason, banEmail).
  final deleted = <(String, String, bool)>[];

  bool banEmailed = true;

  @override
  Future<bool> ban(String userId, {int? days, required String reason}) async {
    bans.add((userId, days, reason));
    return banEmailed;
  }

  @override
  Future<void> unban(String userId) async => unbans.add(userId);

  /// Set to hold each delete until it completes (to see what shows meanwhile).
  Completer<void>? deleteGate;

  @override
  Future<void> deleteUser(
    String userId, {
    required String reason,
    bool banEmail = false,
  }) async {
    await deleteGate?.future;
    deleted.add((userId, reason, banEmail));
  }

  @override
  Future<List<FailedShare>> failedShares() async => shares;

  @override
  Future<List<ReportTicket>> reports({String status = 'open'}) async {
    reportQueries.add(status);
    return tickets.where((t) => t.status == status).toList();
  }

  @override
  Future<void> resolveReport({
    required String targetType,
    required String targetId,
    required String field,
    required bool apply,
  }) async {
    resolved.add((targetId, field, apply));
  }

  @override
  Future<List<ReviewReportGroup>> reviewReports() async =>
      reviewReportsError == null
      ? reviewReportGroups
      : throw reviewReportsError!;

  @override
  Future<void> resolveReviewReport({
    required String reviewId,
    required bool hide,
  }) async {
    reviewResolved.add((reviewId, hide));
  }

  @override
  Future<List<RatingBurst>> ratingBursts() async => bursts;

  @override
  Future<List<Tester>> testers() async => testerList;

  final invited = <String>[];

  @override
  Future<void> inviteTester(String email) async => invited.add(email);

  @override
  Future<OwnerPlacesPage> places({
    String? q,
    OwnerPlaceFilter filter = OwnerPlaceFilter.all,
    String? cursor,
  }) async {
    placeCalls.add((q, filter, cursor));
    if (placesError != null) throw placesError!;
    return placePages[cursor] ?? const OwnerPlacesPage(places: []);
  }

  @override
  Future<OwnerPlaceBranchesPage> placeBranches(String placeId) async {
    placeBranchCalls.add(placeId);
    return placeBranchPage;
  }

  final placeBranchCalls = <String>[];
  var placeBranchPage = const OwnerPlaceBranchesPage(
    place: OwnerPlaceGroup(placeId: 'p-1', name: 'Kopitiam'),
    restaurant: PlaceRestaurant(id: 'p-1', name: 'Kopitiam'),
    branches: [],
  );

  /// Every places() call: (q, filter, cursor). [placePages] answers by cursor (null = first page).
  final placeCalls = <(String?, OwnerPlaceFilter, String?)>[];
  var placePages = <String?, OwnerPlacesPage>{};
  Object? placesError;

  @override
  Future<OwnerPlaceDetail> place(String branchId) async {
    placeReads.add(branchId);
    if (placeError != null) throw placeError!;
    return placeDetail;
  }

  final placeReads = <String>[];
  Object? placeError;
  var placeDetail = ownerPlaceDetail();

  var noteReportList = <NoteReport>[];
  final resolvedNotes = <(String, bool)>[];
  final unhiddenNotes = <String>[];
  var hiddenNotes = <HiddenNote>[];

  @override
  Future<List<NoteReport>> noteReports() async =>
      noteReportsError == null ? noteReportList : throw noteReportsError!;

  Object? noteReportsError;

  @override
  Future<void> resolveNoteReport(String saveId, {required bool hide}) async =>
      resolvedNotes.add((saveId, hide));

  @override
  Future<void> unhideNote(String saveId) async => unhiddenNotes.add(saveId);

  List<RecipeVariant> foundVariants = const [];
  final variantSearches = <String>[];

  @override
  Future<({List<RecipeVariant> variants, bool complete})> findVariants(
    String recipeId,
  ) async {
    variantSearches.add(recipeId);
    return (variants: foundVariants, complete: true);
  }

  DishDraft? draft;
  final drafted = <String>[];

  /// Holds the draft back until completed (to see the page while it works).
  Completer<void>? draftGate;

  @override
  Future<DishDraft> draftDish(String recipeId) async {
    drafted.add(recipeId);
    await draftGate?.future;
    return draft!;
  }

  final dishCovers = <(String, String)>[];
  RecipeDetail? dishCoverResult;

  @override
  Future<RecipeDetail> setDishCover(String recipeId, String url) async {
    dishCovers.add((recipeId, url));
    return dishCoverResult!;
  }

  final hiddenRecipes = <String>[];

  @override
  Future<void> hideRecipe(String recipeId) async => hiddenRecipes.add(recipeId);

  var hiddenList = <HiddenRecipe>[];
  var hiddenReviews = <HiddenReview>[];
  final unhidden = <String>[];
  Object? unhideError;

  @override
  Future<
    ({
      List<HiddenRecipe> recipes,
      List<HiddenReview> reviews,
      List<HiddenNote> notes,
    })
  >
  hiddenContent() async =>
      (recipes: hiddenList, reviews: hiddenReviews, notes: hiddenNotes);

  @override
  Future<void> unhideRecipe(String recipeId) async {
    if (unhideError case final e?) throw e;
    unhidden.add(recipeId);
  }

  @override
  Future<void> unhideReview(String reviewId) async {
    if (unhideError case final e?) throw e;
    unhidden.add(reviewId);
  }

  @override
  Future<void> deleteRating(String ratingId) async {
    deletedRatings.add(ratingId);
    for (final b in bursts) {
      b.ratings.removeWhere((r) => r.id == ratingId);
    }
  }

  List<IngredientGap> gaps = const [];
  List<String> catalogue = const ['Minyak masak', 'Minyak zaitun', 'Garam'];
  final aliases = <(String, String)>[];
  final newIngredients = <(String, String)>[];
  int relinks = 0;

  @override
  Future<({List<IngredientGap> gaps, List<String> categories})>
  ingredientGaps() async => (gaps: gaps, categories: const ['Lain', 'Rempah']);

  @override
  Future<List<String>> searchIngredients(String query) async => [
    for (final c in catalogue)
      if (c.toLowerCase().contains(query.toLowerCase())) c,
  ];

  @override
  Future<({int lines, List<String> sample})> previewAlias(
    String ingredient,
    String alias,
  ) async {
    if (alias == 'garam') throw const ApiException('name_taken', status: 409);
    return (lines: 3, sample: const ['sedikit minyak', '2 sudu minyak']);
  }

  GapSuggestion gapAnswer = (
    name: 'minyak masak',
    ingredient: 'Minyak masak',
    category: null,
    types: const [],
  );
  List<AliasSuggestion> aliasAnswer = const [
    (ingredient: 'Bawang putih', alias: 'garlic', lines: 12),
    (ingredient: 'Bawang putih', alias: 'garlics', lines: 0),
  ];

  final fills = <String>[];
  ProductFill fillAnswer = (
    name: 'Kara UHT Coconut Cream 200ml',
    brand: 'Kara',
    brandIsNew: true,
    size: 200,
    unit: 'ml',
    ingredient: 'Santan',
    aiIngredient: true,
    source: 'https://www.jayagrocer.com/products/kara-uht-coconut-cream-200ml',
    maker: (
      name: 'PT Kara Santan Pertama',
      country: 'Indonesia',
      source: 'https://kara.test/about',
    ),
    similar: const [],
    photo: 'https://images.openfoodfacts.org/images/products/kara/front_en.400.jpg',
  );

  @override
  Future<ProductFill> fillProduct({
    String? barcode,
    String? url,
    String? name,
  }) async {
    fills.add(barcode ?? url ?? name!);
    if (barcode == '0000000000000') {
      throw const ApiException('not_found', status: 404);
    }
    return fillAnswer;
  }

  final messages =
      <({String title, String body, String? to, String kind, String? image})>[];
  List<SentMessage> sent = [];

  @override
  Future<void> sendMessage({
    required String title,
    required String body,
    String? to,
    String kind = 'message',
    String? image,
  }) async => messages.add((
    title: title,
    body: body,
    to: to,
    kind: kind,
    image: image,
  ));

  @override
  Future<List<SentMessage>> sentMessages() async => sent;

  final deletedMessages = <int>[];
  @override
  Future<void> deleteMessage(int id) async {
    deletedMessages.add(id);
    sent = [
      for (final m in sent)
        if (m.id != id) m,
    ];
  }

  @override
  Future<GapSuggestion> suggestGap(String line) async => gapAnswer;

  @override
  Future<({List<AliasSuggestion> items, int? next})> suggestAliases(
    int offset,
  ) async => (
    items: offset == 0 ? aliasAnswer : const <AliasSuggestion>[],
    next: null,
  );

  List<IngredientRow> ingredientRows = const [];
  Map<int, IngredientDetail> details = {};
  ({int lines, List<String> sample}) removeAnswer = (
    lines: 0,
    sample: const [],
  );
  ({int lines, List<String> sample}) splitAnswer = (lines: 0, sample: const []);
  final ingredientCalls = <String>[];

  IngredientDetail _without(int id, String alias) {
    final d = details[id]!;
    return details[id] = (
      id: d.id,
      name: d.name,
      category: d.category,
      aliases: [
        for (final a in d.aliases)
          if (a != alias) a,
      ],
      recipeLines: d.recipeLines,
      shoppingLines: d.shoppingLines,
      similar: d.similar,
    );
  }

  @override
  Future<List<IngredientRow>> listIngredients() async => ingredientRows;

  @override
  Future<IngredientDetail> ingredientDetail(int id) async =>
      details[id] ?? (throw const ApiException('not_found', status: 404));

  @override
  Future<IngredientDetail> updateIngredient(
    int id, {
    String? name,
    String? category,
  }) async {
    final d = details[id]!;
    ingredientCalls.add(
      'update $id ${name ?? d.name} ${category ?? d.category}',
    );
    return details[id] = (
      id: id,
      name: name ?? d.name,
      category: category ?? d.category,
      aliases: d.aliases,
      recipeLines: d.recipeLines,
      shoppingLines: d.shoppingLines,
      similar: d.similar,
    );
  }

  @override
  Future<({int lines, List<String> sample})> previewRemoveAlias(
    int id,
    String alias,
  ) async => removeAnswer;

  @override
  Future<int> removeAlias(int id, String alias) async {
    ingredientCalls.add('remove $id $alias');
    _without(id, alias);
    return removeAnswer.lines;
  }

  @override
  Future<({int lines, List<String> sample})> previewSplitAlias(
    int id,
    String alias,
  ) async => splitAnswer;

  @override
  Future<({int id, String name, int moved})> splitAlias(
    int id,
    String alias,
  ) async {
    ingredientCalls.add('split $id $alias');
    _without(id, alias);
    return (
      id: 900,
      name: alias[0].toUpperCase() + alias.substring(1),
      moved: splitAnswer.lines,
    );
  }

  @override
  Future<int> addAlias(String ingredient, String alias) async {
    aliases.add((ingredient, alias));
    gaps = const [];
    return 3;
  }

  /// Owner > AI: the settings as the server holds them; saves and clears change them as the server would.
  AiSettings aiAnswer = aiSettingsFromJson(aiSettingsJson);
  final aiSaved = <(String, AiSetting)>[];
  final aiCleared = <String>[];

  @override
  Future<AiSettings> aiSettings() async => aiAnswer;

  @override
  Future<AiSettings> saveAiSetting(String use, AiSetting setting) async {
    aiSaved.add((use, setting));
    return aiAnswer = use == 'default'
        ? (
            providers: aiAnswer.providers,
            defaults: setting,
            uses: aiAnswer.uses,
          )
        : (
            providers: aiAnswer.providers,
            defaults: aiAnswer.defaults,
            uses: [
              for (final u in aiAnswer.uses)
                u.id == use
                    ? (
                        id: u.id,
                        budget: u.budget,
                        images: u.images,
                        setting: setting,
                      )
                    : u,
            ],
          );
  }

  @override
  Future<AiSettings> clearAiSetting(String use) async {
    aiCleared.add(use);
    return aiAnswer = (
      providers: aiAnswer.providers,
      defaults: aiAnswer.defaults,
      uses: [
        for (final u in aiAnswer.uses)
          u.id == use
              ? (id: u.id, budget: u.budget, images: u.images, setting: null)
              : u,
      ],
    );
  }

  @override
  Future<List<CatalogueSuggestion>> catalogueSuggestions() async =>
      suggestionList;

  List<CatalogueSuggestion> suggestionList = const [];
  final resolvedSuggestions = <(String, PickRef)>[];
  final dismissed = <String>[];

  @override
  Future<int> resolveSuggestion(String name, PickRef target) async {
    resolvedSuggestions.add((name, target));
    final linked =
        suggestionList.where((s) => s.name == name).firstOrNull?.recipes ?? 0;
    suggestionList = [...suggestionList.where((s) => s.name != name)];
    return linked;
  }

  @override
  Future<void> dismissSuggestion(String name) async {
    dismissed.add(name);
    suggestionList = [...suggestionList.where((s) => s.name != name)];
  }

  @override
  Future<({int saved, int linked})> addAliases(
    List<({String ingredient, String alias})> items,
  ) async {
    aliasBatches++;
    for (final i in items) {
      aliases.add((i.ingredient, i.alias));
    }
    gaps = const [];
    return (saved: items.length, linked: 3);
  }

  int aliasBatches = 0;

  @override
  Future<int> addIngredient(String name, String category) async {
    newIngredients.add((name, category));
    gaps = const [];
    return 1;
  }

  @override
  Future<({int checked, int linked})> relinkIngredients() async {
    relinks++;
    return (checked: 5, linked: 2);
  }

  @override
  Future<({String ingredients, String aliases})> addedIngredientRows() async =>
      (ingredients: '| 289 | Daun salam | Rempah | — | — | — |', aliases: '');

  List<CatalogueMaker> makerList = const [
    CatalogueMaker(id: 1, name: 'Faiza Marketing', brands: 1),
  ];
  List<CatalogueBrand> brandList = const [
    CatalogueBrand(
      id: 1,
      name: 'Faiza',
      makerId: 1,
      maker: 'Faiza Marketing',
      country: 'Malaysia',
      products: 3,
    ),
  ];
  List<CatalogueProduct> productList = const [
    CatalogueProduct(
      id: 1,
      name: 'Beras Faiza 5kg',
      ingredient: 'Beras putih',
      brandId: 1,
      brand: 'Faiza',
      size: 5,
      unit: 'kg',
    ),
  ];
  final catalogueQueries = <(String, String?)>[];
  final savedRows = <(String, int?, Map<String, Object?>)>[];
  final deletedRows = <(String, int)>[];

  @override
  Future<CataloguePage<CatalogueMaker>> makers({
    String? query,
    int offset = 0,
  }) async {
    catalogueQueries.add(('makers', query));
    return (items: makerList, next: null);
  }

  @override
  Future<(CataloguePage<CatalogueBrand>, List<String>)> brands({
    String? query,
    int offset = 0,
  }) async {
    catalogueQueries.add(('brands', query));
    return ((items: brandList, next: null), const ['Malaysia', 'Thailand']);
  }

  @override
  Future<(CataloguePage<CatalogueProduct>, List<String>)> products({
    String? query,
    int offset = 0,
  }) async {
    catalogueQueries.add(('products', query));
    return ((items: productList, next: null), const ['kg', 'L']);
  }

  @override
  Future<void> saveMaker({int? id, required String name}) async {
    if (name.toLowerCase() == 'taken') {
      throw const ApiException('name_taken', status: 409);
    }
    savedRows.add(('makers', id, {'name': name}));
    if (id == null) {
      makerList = [
        ...makerList,
        CatalogueMaker(id: 800 + makerList.length, name: name),
      ];
    }
  }

  /// Holds a brand's save until completed (the sheet closed meanwhile).
  Completer<void>? saveGate;

  @override
  Future<int> saveBrand({
    int? id,
    required String name,
    int? makerId,
    String? country,
  }) async {
    await saveGate?.future;
    savedRows.add((
      'brands',
      id,
      {'name': name, 'makerId': makerId, 'country': country},
    ));
    if (id != null) return id;
    final added = CatalogueBrand(id: 900 + brandList.length, name: name);
    brandList = [...brandList, added];
    return added.id;
  }

  @override
  Future<int> saveProduct({
    int? id,
    required String name,
    String? ingredient,
    int? brandId,
    double? size,
    String? unit,
  }) async {
    savedRows.add((
      'products',
      id,
      {
        'name': name,
        'ingredient': ingredient,
        'brandId': brandId,
        'size': size,
        'unit': unit,
      },
    ));
    return id ?? 500; // a new product's id
  }

  /// (kind, id, `path:...` | `url:...` | `remove`).
  final photoCalls = <(String, int, String)>[];

  Object? photoError; // thrown by setCataloguePhoto when set

  @override
  Future<void> setCataloguePhoto(
    String kind,
    int id, {
    String? path,
    String? url,
  }) async {
    if (photoError case final e?) throw e;
    photoCalls.add((kind, id, path != null ? 'path:$path' : 'url:$url'));
  }

  @override
  Future<void> removeCataloguePhoto(String kind, int id) async =>
      photoCalls.add((kind, id, 'remove'));

  List<String> candidates = const [
    'https://kara.test/logo.png',
    'https://kara.test/og.jpg',
  ];
  final candidateSearches = <String>[];

  @override
  Future<List<String>> brandPhotoCandidates(String name) async {
    candidateSearches.add(name);
    return candidates;
  }

  @override
  Future<void> deleteCatalogueRow(String kind, int id) async =>
      deletedRows.add((kind, id));

  @override
  Future<({String makers, String brands, String products})>
  catalogueRows() async =>
      (makers: '| 122 | Kilang Baru |', brands: '', products: '');
}

/// One branch as GET /owner/places/:branchId sends it: two savers (one anonymous), one report.
OwnerPlaceDetail ownerPlaceDetail({
  String? parentCover,
  String? branchCover = 'branch-c-1',
  List<MarketDay> marketDays = const [],
  RatingSummary rating = const RatingSummary(),
}) => OwnerPlaceDetail(
  branchId: 'b-1',
  placeId: 'r-1',
  name: 'Nasi Kandar Pelita',
  restaurant: PlaceRestaurant(
    cover: parentCover,
    id: 'r-1',
    name: 'Nasi Kandar Pelita',
    cuisine: 'Mamak',
  ),
  label: 'Jalan Ampang',
  address: 'Jalan Ampang 1',
  city: 'Kuala Lumpur',
  state: 'Wilayah Persekutuan',
  lat: 3.1579,
  lng: 101.7116,
  pinSource: 'user',
  cover: 'c-1',
  branchCover: branchCover,
  rating: rating,
  savers: const [
    OwnerSaver(
      userId: 'u-aishah',
      avatar: 'av-1',
      name: 'Aishah Rahman',
      visibility: SaveVisibility.public,
      anonymous: true,
      note: 'Roti canai sedap',
    ),
    OwnerSaver(
      userId: 'u-lim',
      name: 'Lim Wei',
      visibility: SaveVisibility.family,
      anonymous: false,
    ),
  ],
  reports: const [
    OwnerPlaceReport(field: 'address', count: 3, summary: 'Jalan Ampang 2'),
  ],
  marketDays: marketDays,
);
