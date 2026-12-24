import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:bukuresipi_flutter/core/theme/app_theme.dart';
import 'package:bukuresipi_flutter/features/places/presentation/pages/places_map_page.dart';
import 'package:bukuresipi_flutter/features/places/presentation/places_controller.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:provider/provider.dart';

import '../places_fixtures.dart';

class _PendingMap extends MapLibrePlatform {
  @override
  Widget buildView(Object params, Object created, Object? gestures) =>
      const SizedBox.expand();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Location extends GeolocatorPlatform {
  final fix = Completer<Position>();

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) =>
      fix.future;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      const Stream.empty();
}

void main() {
  testWidgets('locating, nearby failure and retry are distinct from empty', (
    t,
  ) async {
    final original = MapLibrePlatform.createInstance;
    final gps = GeolocatorPlatform.instance;
    addTearDown(() {
      MapLibrePlatform.createInstance = original;
      GeolocatorPlatform.instance = gps;
    });
    MapLibrePlatform.createInstance = _PendingMap.new;
    final location = _Location();
    GeolocatorPlatform.instance = location;
    final repo = FakePlaces()..nearbyError = Exception('offline');
    t.view.physicalSize = const Size(1280, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [Notebook.light]),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: ChangeNotifierProvider(
          create: (_) => PlacesController(repo),
          child: const PlacesMapPage(active: true),
        ),
      ),
    );
    await t.pump();
    expect(find.text('Finding where you are…'), findsOneWidget);
    location.fix.complete(
      Position(
        latitude: 3.14,
        longitude: 101.69,
        timestamp: DateTime(2026),
        accuracy: 1,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.text('Nothing found nearby.'), findsNothing);
    repo.nearbyError = null;
    await t.tap(find.textContaining('Try again'));
    await t.pump();
    await t.pump();
    expect(repo.nearbyCalls, hasLength(2));
    expect(find.text('Nothing found nearby.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  for (final width in [320.0, 1280.0]) {
    testWidgets('map timeout and retry at width $width', (t) async {
      final original = MapLibrePlatform.createInstance;
      addTearDown(() => MapLibrePlatform.createInstance = original);
      var views = 0;
      MapLibrePlatform.createInstance = () {
        views++;
        return _PendingMap();
      };
      t.view.physicalSize = Size(width, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: const [Notebook.light]),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: ChangeNotifierProvider(
            create: (_) => PlacesController(FakePlaces()),
            child: const PlacesMapPage(active: false),
          ),
        ),
      );
      expect(find.text('Loading map…'), findsOneWidget);
      await t.pump(const Duration(seconds: 21));
      await t.tap(find.textContaining('Try again'));
      await t.pump();
      expect(views, 2);
      expect(find.text('Loading map…'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  }
}
