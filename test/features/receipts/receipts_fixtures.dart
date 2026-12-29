import 'dart:async';

import 'dart:typed_data';

import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/einvoice_details.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/einvoice_link.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/receipt.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/receipts_repository.dart';

Receipt receipt({
  String id = 'r-1',
  String status = 'review',
  ReceiptPlace? place = (
    placeId: 'x',
    branchId: 'b-1',
    name: 'Port Lepak Sentul',
  ),
  int? totalSen = 4115,
  DateTime? visitedAt,
  List<String> gaps = const [],
  List<ReceiptItem> items = const [],
  List<ReceiptCharge> charges = const [],
  String? reason,
  int eatenKcal = 0,
  bool hasEstimate = false,
  bool caloriesPending = false,
  bool placePending = false,
  bool hasSplit = false,
  ReceiptEinvoice? einvoice,
  DateTime? einvoiceBy,
}) => Receipt(
  id: id,
  status: status,
  shop: 'Port Lepak Sentul',
  place: place,
  visitedAt: visitedAt ?? DateTime(2026, 11, 8, 20, 41),
  totalSen: totalSen,
  gaps: gaps,
  items: items,
  charges: charges,
  hasImage: status != 'saved',
  reason: reason,
  eatenKcal: eatenKcal,
  hasEstimate: hasEstimate,
  caloriesPending: caloriesPending,
  placePending: placePending,
  hasSplit: hasSplit,
  einvoice: einvoice,
  einvoiceBy: einvoiceBy,
);

class FakeReceipts implements ReceiptsRepository {
  /// What get() answers, in order; the last one repeats.
  List<Receipt> answers = [receipt()];
  ReceiptStats stats_ = const ReceiptStats(
    totalSen: 0,
    visits: 0,
    months: [],
    places: [],
  );
  List<Receipt> items = [];

  /// The saved receipt a confirm runs into (409 `duplicate_receipt`).
  String? duplicateOf;
  final uploaded = <String>[];
  final confirmed =
      <({String id, int totalSen, DateTime visitedAt, String? branchId})>[];
  final removed = <String>[];
  int gets = 0;

  final einvoiceDone = <(String, bool)>[];

  /// What addEinvoiceFromPhoto finds in a photo; null = no QR.
  String? qrLink;
  final qrPhotos = <String>[];

  @override
  Future<bool> addEinvoiceFromPhoto(String id, String path) async {
    qrPhotos.add(path);
    return qrLink != null;
  }

  /// What Google's live scanner answers.
  EinvoiceScan liveScan = EinvoiceScan.closed;
  int liveScans = 0;

  /// Holds the scanner open until completed.
  Completer<void>? scanOpen;

  @override
  Future<EinvoiceScan> scanEinvoice(String id) async {
    liveScans++;
    await scanOpen?.future;
    return liveScan;
  }

  @override
  Future<void> setEinvoiceDone(String id, bool done) async =>
      einvoiceDone.add((id, done));

  @override
  Future<String> upload(String path) async {
    uploaded.add(path);
    return 'r-1';
  }

  @override
  Future<Receipt> get(String id) async {
    if (failNextGet case final e?) {
      failNextGet = null;
      throw e;
    }
    return answers[(gets++).clamp(0, answers.length - 1)];
  }

  /// The next [get] throws this once (a moment offline).
  Object? failNextGet;

  @override
  Future<({List<Receipt> items, String? next})> list({
    String? cursor,
    String? place,
    int? limit,
  }) async {
    if (place != null) {
      listedPlaces.add(place);
      return (
        items: [
          for (final r in items)
            if (r.place?.placeId == place && r.status == 'saved') r,
        ],
        next: null,
      );
    }
    // pageSize set = paged like the API: the cursor is the index to start at.
    final size = pageSize;
    if (size == null) return (items: items, next: null);
    final from = int.parse(cursor ?? '0');
    final end = (from + size).clamp(0, items.length);
    return (
      items: items.sublist(from, end),
      next: end < items.length ? '$end' : null,
    );
  }

  int? pageSize;

  /// Places asked with `?place=`.
  final listedPlaces = <String>[];

  @override
  Future<Receipt> confirm(
    String id, {
    required int totalSen,
    required DateTime visitedAt,
    String? branchId,
    bool update = false,
  }) async {
    if (duplicateOf != null && !update) {
      throw ApiException(
        'duplicate_receipt',
        status: 409,
        data: {'existingId': duplicateOf},
      );
    }
    confirmed.add((
      id: id,
      totalSen: totalSen,
      visitedAt: visitedAt,
      branchId: branchId,
    ));
    final r = answers.last;
    return Receipt(
      id: update ? duplicateOf! : id,
      status: 'saved',
      shop: r.shop,
      place: r.place,
      visitedAt: visitedAt,
      totalSen: totalSen,
      items: r.items,
    );
  }

  final corrected =
      <({String id, int totalSen, DateTime visitedAt, String? branchId})>[];

  @override
  Future<Receipt> correct(
    String id, {
    required int totalSen,
    required DateTime visitedAt,
    String? branchId,
  }) async {
    if (duplicateOf != null) {
      throw const ApiException('duplicate_receipt', status: 409);
    }
    corrected.add((
      id: id,
      totalSen: totalSen,
      visitedAt: visitedAt,
      branchId: branchId,
    ));
    return receipt(
      id: id,
      status: 'saved',
      totalSen: totalSen,
      visitedAt: visitedAt,
    );
  }

  @override
  Future<void> remove(String id) async => removed.add(id);

  @override
  Future<Uint8List?> image(String id) async {
    images++;
    return photo;
  }

  /// How many times the photo was downloaded.
  int images = 0;

  /// The receipt photo [image] answers; null = none (the plain "Reading…" spinner).
  Uint8List? photo;

  int statCalls = 0;

  @override
  Future<ReceiptStats> stats({int months = 12}) async {
    statCalls++;
    return stats_;
  }

  final eaten = <({String id, int position, double eaten})>[];
  Object? eatenError;

  @override
  Future<void> setEaten(String id, int position, double eaten) async {
    if (eatenError != null) throw eatenError!;
    this.eaten.add((id: id, position: position, eaten: eaten));
  }

  /// Names the shop was looked for as.
  final placeNames = <String>[];

  @override
  Future<void> findPlace(String id, String name) async => placeNames.add(name);

  final renamed = <({String id, int position, String name})>[];
  Object? renameError;

  /// Holds [renameItem] back until completed (the server asking its AI).
  Completer<void>? renaming;

  @override
  Future<void> renameItem(String id, int position, String name) async {
    await renaming?.future;
    if (renameError != null) throw renameError!;
    renamed.add((id: id, position: position, name: name));
  }

  DailyCalories today = (
    eatenKcal: 0,
    target: null,
    hasEstimate: false,
    unknownEaten: 0,
    macros: null,
    receipts: const [],
    meals: const [],
  );

  @override
  Future<DailyCalories> calories() async => today;

  List<MealItem> estimate = const [];
  Object? estimateError;
  final estimated = <String>[];
  final savedMeals = <List<MealItem>>[];
  final removedMeals = <String>[];

  @override
  Future<List<MealItem>> estimateMeal(String path) async {
    estimated.add(path);
    if (estimateError != null) throw estimateError!;
    return estimate;
  }

  @override
  Future<void> saveMeal(DateTime eatenAt, List<MealItem> items) async =>
      savedMeals.add(items);

  @override
  Future<void> removeMeal(String id) async => removedMeals.add(id);

  final replacedMeals = <(String, DateTime, List<MealItem>)>[];

  @override
  Future<void> replaceMeal(
    String id,
    DateTime eatenAt,
    List<MealItem> items,
  ) async => replacedMeals.add((id, eatenAt, items));

  CalorieDays calorieDaysAnswer = const CalorieDays(days: [], target: null);
  final calorieDayRanges = <int>[];

  @override
  Future<CalorieDays> calorieDays({int days = 30}) async {
    calorieDayRanges.add(days);
    return calorieDaysAnswer;
  }

  ReceiptSplit splitAnswer = const ReceiptSplit(
    people: [],
    portions: [],
    shares: [],
    totalSen: 4115,
  );
  final savedSplits =
      <({String id, List<SplitPerson> people, List<SplitPortion> portions})>[];
  final cleared = <String>[];

  @override
  Future<ReceiptSplit> split(String id) async => splitAnswer;

  @override
  Future<ReceiptSplit> saveSplit(
    String id, {
    required List<SplitPerson> people,
    required List<SplitPortion> portions,
  }) async {
    savedSplits.add((id: id, people: people, portions: portions));
    splitAnswer = ReceiptSplit(
      people: people,
      portions: portions,
      shares: splitAnswer.shares,
      totalSen: splitAnswer.totalSen,
    );
    return splitAnswer;
  }

  @override
  Future<void> clearSplit(String id) async {
    cleared.add(id);
    splitAnswer = ReceiptSplit(
      people: const [],
      portions: const [],
      shares: const [],
      totalSen: splitAnswer.totalSen,
    );
  }
}

/// The phone-only e-invoice details, per user id.
class FakeEinvoiceDetails implements EinvoiceDetailsStore {
  final saved = <String, EinvoiceDetails>{};

  @override
  Future<EinvoiceDetails> load(String userId) async =>
      saved[userId] ?? const EinvoiceDetails();

  @override
  Future<void> save(String userId, EinvoiceDetails details) async =>
      saved[userId] = details;
}
