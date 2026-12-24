import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/notebook.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../../core/widgets/saved_button.dart';
import '../../domain/market.dart';
import '../../domain/nearby_branch.dart';
import '../../domain/nearby_math.dart';
import '../../domain/place.dart';
import '../places_controller.dart';
import '../widgets/map_search.dart';
import '../widgets/location_button.dart';
import '../widgets/map_legend.dart';
import '../widgets/map_place_sheets.dart';
import '../widgets/map_sheet.dart';
import '../widgets/market_layers.dart';
import '../widgets/market_sheet.dart';
import '../widgets/nearby_card.dart';
import '../widgets/nearby_sheet.dart';
import '../widgets/north_button.dart';
import '../widgets/unpinned_actions.dart';
import '../widgets/view_mode_button.dart';
import '../location.dart';
import '../widgets/visibility_choice.dart';

/// OpenFreeMap: free vector tiles, no key, no request cap; its styles carry the OpenStreetMap attribution.
/// Liberty in light mode, Dark in dark mode; a switch reloads the style, and [_styleLoaded] redraws our layers.
String mapStyle(BuildContext context) =>
    'https://tiles.openfreemap.org/styles/${Theme.of(context).brightness == Brightness.dark ? 'dark' : 'liberty'}';
const malaysiaCamera = CameraPosition(target: LatLng(4.2, 102.0), zoom: 4.6);
// The "you are here" dot. Drawn by us (not the native location component) so it appears as soon as
// the permission result arrives, even when the map was created before permission was granted.
const _hereColor = '#1E88E5';

/// The box around every pinned branch; null when nothing has a pin.
LatLngBounds? pinBounds(List<Place> places) {
  final pins = [for (final p in places) ...p.pins];
  if (pins.isEmpty) return null;
  double s = 90, w = 180, n = -90, e = -180;
  for (final b in pins) {
    if (b.lat! < s) s = b.lat!;
    if (b.lat! > n) n = b.lat!;
    if (b.lng! < w) w = b.lng!;
    if (b.lng! > e) e = b.lng!;
  }
  return LatLngBounds(southwest: LatLng(s, w), northeast: LatLng(n, e));
}

/// The Map tab: one pin per branch with coordinates (two fingers rotate and tilt for 3D; the north button turns
/// it back). Places without a pin are listed from the slip at the bottom, each with "Find location" / "Set on map".
class PlacesMapPage extends StatefulWidget {
  const PlacesMapPage({
    super.key,
    this.active = true,
    this.focus,
    this.focusMarket,
    this.onLeave,
  });

  /// Open centred on this point (a place's pin, from its page) instead of the user's location or all pins.
  final LatLng? focus;

  /// A market's branch (Home's card): its sheet opens once the markets around [focus] are in.
  final String? focusMarket;

  /// The Map tab is visible. Location tracking runs only while this and the app are active.
  final bool active;

  /// Return to Home or the route beneath the Map tab.
  final VoidCallback? onLeave;

  @override
  State<PlacesMapPage> createState() => _PlacesMapPageState();
}

class _PlacesMapPageState extends State<PlacesMapPage>
    with WidgetsBindingObserver {
  MapLibreMapController? _map;
  bool _styled = false;
  String? _style;
  int _view = 0;
  int _styleVersion = 0;
  Timer? _styleTimer;
  bool _timedOut = false;
  bool _pinsFailed = false;
  bool _painting = false;
  bool _nearbyFailed = false;
  LatLng? _failedMarket;
  bool get _finding =>
      _locating || _askingLocation || (widget.active && !_askedLocation);

  void _waitForStyle() {
    _styleTimer?.cancel();
    _styleVersion++;
    _drawing = null;
    _drawAgain = false;
    _styled = false;
    _timedOut = false;
    _pinsFailed = false;
    _painting = false;
    _layers = false;
    _hereHalo = _hereDot = null;
    _styleTimer = Timer(const Duration(seconds: 20), () {
      if (mounted && !_styled) setState(() => _timedOut = true);
    });
  }

  void _retryMap() {
    _map?.onCircleTapped.remove(_tapped);
    _map?.onFeatureTapped.remove(_featureTapped);
    setState(() {
      _map = null;
      _view++;
      _waitForStyle();
    });
  }

  /// The pins' source and layers (added on every style load), and each feature's tap data by feature id.
  bool _layers = false;
  final _features = <String, Map<String, dynamic>>{};

  /// Face images in the style, by avatar id, and the ones loading (a loaded one redraws).
  final _faceReady = <String>{};
  final _faceLoading = <String>{};
  late final PlacesController _places = context.read<PlacesController>();
  List<NearbyBranch> _nearby = const [];

  /// Pasar around the last camera position, for everyone (unlike other people's restaurants).
  List<Market> _markets = const [];
  LatLng? _marketsOrigin;
  LatLng? _marketsNext;
  bool _marketsLoading = false;
  late String? _focusMarket = widget.focusMarket;

  /// What the sheet shows: null = the list (near me); else a NearbyBranch, (Place, Branch?), PlaceHit,
  /// [_unpinned] or a map label ([MapLabel]). [_shown] bumps on each pick: the sheet rises for it.
  Object? _selected;
  int _shown = 0;
  final _sheet = DraggableScrollableController();
  static const _unpinned = 'unpinned';

  /// OpenFreeMap Liberty's place labels (the Dark style draws none, so there is nothing to tap there).
  static const _poiLayers = ['poi_r1', 'poi_r7', 'poi_r20'];
  LatLng? _here;
  LatLng? _nearbyOrigin;
  double _bearing = 0;
  double _tilt = 0;
  bool _locating = false;
  bool _askingLocation = false;
  bool _askedLocation = false;
  bool _nearbyLoading = false;
  bool _nearbyAgain = false;
  bool _resumed = true;
  int _generation = 0;
  StreamSubscription<({double lat, double lng})>? _positionSub;
  Circle? _hereHalo;
  Circle? _hereDot;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _places.addListener(_draw);
    _places.changes.addListener(_loadNearby);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.active) _activateMap();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _positionSub?.cancel();
    _places.removeListener(_draw);
    _places.changes.removeListener(_loadNearby);
    _styleTimer?.cancel();
    _sheet.dispose();
    _map?.onCircleTapped.remove(_tapped);
    _map?.onFeatureTapped.remove(_featureTapped);
    // Calls still in flight find no map and stop (see quietMap).
    _map = null;
    super.dispose();
  }

  @override
  void didUpdateWidget(PlacesMapPage old) {
    super.didUpdateWidget(old);
    if (!old.active && widget.active && _resumed) {
      _activateMap();
    }
    if (old.focusMarket != widget.focusMarket || old.focus != widget.focus) {
      _focusMarket = widget.focusMarket;
    }
    if (widget.focus case final focus?
        when focus != old.focus && _map != null && _styled) {
      unawaited(_focus(focus));
    }
    _syncLocationUpdates();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _resumed) return;
    _resumed = resumed;
    _syncLocationUpdates();
    if (resumed && widget.active) _activateMap();
  }

  void _activateMap() {
    if (!_askedLocation) {
      _askedLocation = true;
      unawaited(_askLocationOnce());
    } else {
      unawaited(_refreshLocation());
    }
  }

  Future<void> _focus(LatLng at) async {
    await quietMap(_map?.animateCamera(CameraUpdate.newLatLngZoom(at, 16)));
    _cameraIdle();
  }

  void _created(MapLibreMapController c) {
    setState(
      () => _map = c
        ..onCircleTapped.add(_tapped)
        ..onFeatureTapped.add(_featureTapped),
    );
  }

  Future<void> _styleLoaded() async {
    if (!mounted || _map == null) return;
    final version = _styleVersion;
    _styleTimer?.cancel();
    setState(() => _styled = true);
    _updateInsets();
    // A new style has none of our source, layers or images.
    _layers = false;
    _faceReady.clear();
    _faceLoading.clear();
    if (widget.focus case final focus?) {
      await _draw();
      if (!mounted || version != _styleVersion) return;
      await quietMap(
        _map?.animateCamera(CameraUpdate.newLatLngZoom(focus, 16)),
      );
      _cameraIdle();
      return;
    }
    await _draw(fit: _here == null);
    if (!mounted || version != _styleVersion) return;
    if (_here case final here?) {
      await quietMap(_map?.animateCamera(CameraUpdate.newLatLngZoom(here, 14)));
    }
    _cameraIdle();
  }

  /// The one automatic ask when the map opens. A refusal just leaves the map as it was (no nag).
  Future<void> _askLocationOnce() async {
    if (_askingLocation || _locating) return;
    setState(() => _askingLocation = true);
    try {
      final here = await _currentLocation();
      if (!mounted || here == null) return;
      // Outside Malaysia the map stays on the saved places, as before.
      if (!inMalaysia(here.latitude, here.longitude)) return;
      setState(() => _here = here);
      unawaited(_draw());
      unawaited(_loadNearby());
      _syncLocationUpdates();
      // Opened on a place: the camera stays on it.
      if (widget.focus != null) {
        return;
      }
      await quietMap(_map?.animateCamera(CameraUpdate.newLatLngZoom(here, 14)));
      _cameraIdle();
    } finally {
      if (mounted) setState(() => _askingLocation = false);
    }
  }

  /// A fresh fix for resume/tab-open. The dot and nearby list follow; the camera is left where the user put it.
  Future<void> _refreshLocation() async {
    if (_askingLocation || _locating) return;
    setState(() => _askingLocation = true);
    try {
      final here = await _currentLocation();
      if (!mounted || here == null) return;
      if (!inMalaysia(here.latitude, here.longitude)) return;
      setState(() => _here = here);
      unawaited(_draw());
      unawaited(_loadNearby());
      _syncLocationUpdates();
    } finally {
      if (mounted) setState(() => _askingLocation = false);
    }
  }

  /// Foreground updates only: no stream while the Map tab or the app is inactive.
  void _syncLocationUpdates() {
    final shouldTrack = widget.active && _resumed;
    if (shouldTrack && _positionSub == null) {
      try {
        _positionSub = positionUpdates().listen(
          _onPosition,
          onError: (_) {
            _positionSub?.cancel();
            _positionSub = null;
          },
          onDone: () => _positionSub = null,
        );
      } catch (_) {
        _positionSub = null;
      }
    } else if (!shouldTrack) {
      _positionSub?.cancel();
      _positionSub = null;
    }
  }

  void _onPosition(({double lat, double lng}) p) {
    if (!mounted || !inMalaysia(p.lat, p.lng)) return;
    final here = LatLng(p.lat, p.lng);
    final previous = _here;
    if (previous != null &&
        distanceKm(
                  previous.latitude,
                  previous.longitude,
                  here.latitude,
                  here.longitude,
                ) *
                1000 <
            10) {
      return;
    }
    setState(() {
      _here = here;
      if (_nearby.isNotEmpty) {
        _nearby = sortByDistanceFrom(_nearby, here.latitude, here.longitude);
      }
    });
    // Move only the two location circles; a full circle redraw is for nearby/saved changes.
    unawaited(_moveHereDot(here));
    final origin = _nearbyOrigin;
    final moved =
        origin == null ||
        distanceKm(
              origin.latitude,
              origin.longitude,
              here.latitude,
              here.longitude,
            ) >=
            0.2;
    if (moved) unawaited(_loadNearby());
  }

  Future<LatLng?> _currentLocation() async {
    final position = await currentPosition();
    return position == null
        ? null
        : LatLng(position.latitude, position.longitude);
  }

  /// The button: recentre on the last fix, or ask again (and say why when refused).
  Future<void> _myLocation() async {
    if (_locating || _askingLocation) return;
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _locating = true);
    try {
      // Always ask for a fresh fix; fall back to the last one only if the device cannot provide it.
      final fresh = await _currentLocation();
      if (!mounted) return;
      final here = fresh ?? _here;
      if (here == null) {
        await showLocationIssue(messenger, l);
        return;
      }
      if (fresh != null) {
        setState(() => _here = fresh);
        unawaited(_draw());
        unawaited(_loadNearby());
        _syncLocationUpdates();
      }
      await quietMap(_map?.animateCamera(CameraUpdate.newLatLngZoom(here, 15)));
      _cameraIdle();
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  /// Camera idle: refresh the compass/tilt after a gesture. The camera is queried once here instead of
  /// streaming every move to Dart (`trackCameraPosition: false`), which keeps gestures smooth.
  void _cameraIdle() => unawaited(_onCameraIdle());

  Future<void> _onCameraIdle() async {
    final map = _map;
    if (map == null || !_styled) return;
    CameraPosition? camera;
    try {
      camera = await map.queryCameraPosition();
    } catch (_) {
      return;
    }
    if (!mounted || map != _map || camera == null) return;
    _setBearing(camera.bearing);
    _setTilt(camera.tilt);
    // Zoomed out over the country a 15 km list would be a random corner of it.
    final origin = _marketsOrigin;
    if (camera.zoom >= 10 &&
        (origin == null ||
            distanceKm(
                  origin.latitude,
                  origin.longitude,
                  camera.target.latitude,
                  camera.target.longitude,
                ) >=
                _marketsKm / 2)) {
      unawaited(_loadMarkets(camera.target));
    }
  }

  static const _marketsKm = 15.0;

  /// One request at a time; a move during it asks again for the latest point.
  Future<void> _loadMarkets(LatLng centre) async {
    if (!inMalaysia(centre.latitude, centre.longitude)) return;
    if (_marketsLoading) {
      _marketsNext = centre;
      return;
    }
    setState(() {
      _marketsLoading = true;
      _failedMarket = null;
    });
    try {
      final rows = await _places.markets(
        centre.latitude,
        centre.longitude,
        _marketsKm,
      );
      if (!mounted) return;
      _markets = rows;
      _marketsOrigin = centre;
      await _paintMarkets();
      if (!mounted) return;
      final focus = rows.where((m) => m.branchId == _focusMarket).firstOrNull;
      if (focus != null) {
        _focusMarket = null;
        _show(focus, lat: focus.lat, lng: focus.lng);
      }
    } catch (_) {
      _failedMarket = centre;
    } finally {
      if (mounted) setState(() => _marketsLoading = false);
      final next = _marketsNext;
      _marketsNext = null;
      if (next != null && mounted) unawaited(_loadMarkets(next));
    }
  }

  Future<void> _paintMarkets() async {
    final map = _map;
    if (map == null || !_layers) return;
    await map.setGeoJsonSource(marketSource, marketGeoJson(_markets));
  }

  void _setBearing(double bearing) {
    if (!mounted || (bearing - _bearing).abs() < 0.5) return;
    setState(() => _bearing = bearing);
  }

  void _setTilt(double tilt) {
    if (!mounted || (tilt - _tilt).abs() < 1) return;
    setState(() => _tilt = tilt);
  }

  Future<void> _northUp() async {
    final map = _map;
    if (map == null) return;
    await quietMap(map.animateCamera(CameraUpdate.bearingTo(0)));
    if (mounted) setState(() => _bearing = 0);
  }

  /// Tilts the map between flat (2D) and 45 degrees (3D).
  Future<void> _toggleTilt() async {
    final map = _map;
    if (map == null) return;
    final threeD = _tilt > 1;
    await quietMap(map.animateCamera(CameraUpdate.tiltTo(threeD ? 0 : 45)));
    if (mounted) setState(() => _tilt = threeD ? 0 : 45);
  }

  /// Five kilometres around the phone's fix. Panning or zooming never changes this list.
  static const _nearbyKm = 5.0;

  Future<void> _loadNearby() async {
    final here = _here;
    if (here == null || !mounted) return;
    // One request at a time; a move during the request queues exactly one more.
    if (_nearbyLoading) {
      _nearbyAgain = true;
      return;
    }
    setState(() {
      _nearbyLoading = true;
      _nearbyFailed = false;
    });
    final generation = ++_generation;
    try {
      // The search point is the phone, not the camera.
      final rows = await _places.nearby(
        here.latitude,
        here.longitude,
        _nearbyKm,
      );
      final measured = sortByDistanceFrom(rows, here.latitude, here.longitude);
      if (!mounted || generation != _generation) return;
      setState(() {
        _nearby = measured;
        _nearbyOrigin = here;
      });
      await _draw();
    } catch (_) {
      _nearbyFailed = true;
    } finally {
      if (mounted) setState(() => _nearbyLoading = false);
      if (_nearbyAgain) {
        _nearbyAgain = false;
        if (mounted) unawaited(_loadNearby());
      }
    }
  }

  /// Moves the two "you are here" circles without clearing/rebuilding every annotation.
  Future<void> _moveHereDot(LatLng here) async {
    final map = _map;
    final halo = _hereHalo;
    final dot = _hereDot;
    if (!mounted || map == null || !_styled || halo == null || dot == null) {
      if (mounted) unawaited(_draw());
      return;
    }
    try {
      await map.updateCircle(halo, CircleOptions(geometry: here));
      await map.updateCircle(dot, CircleOptions(geometry: here));
    } catch (_) {
      if (mounted) unawaited(_draw());
    }
  }

  String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  static const _source = 'pins';
  static const _clusterLayer = 'pins-cluster';
  static const _countLayer = 'pins-count';
  static const _dotLayer = 'pins-dot';
  static const _faceLayer = 'pins-face';

  /// A pin as the legend shows it (MapMark), for the dot layer: colours with no alpha, the alpha as opacity.
  Map<String, dynamic> _mark(MapMark mark, Notebook nb) {
    final fill = mark.fill(nb);
    return {
      'fill': _hex(fill.withValues(alpha: 1)),
      'opacity': fill.a,
      'stroke': _hex(mark.stroke(nb)),
      'r': mark.radius,
      'sw': mark.strokeWidth,
    };
  }

  /// Every pin is one feature of one clustered GeoJSON source; the style animates the rest. Zoomed out, pins
  /// merge into clusters with a count (green when one is in your book); between zoom 9 and 12 a dot grows from a
  /// small dot to full size; a family member's photo fades in over their dot from 10.5 to 11.5, the dot's size.
  Future<void> _addLayers(MapLibreMapController map, Notebook nb) async {
    await addMarketLayers(map, _hex(MapMark.market.fill(nb)));
    await map.addSource(
      _source,
      const GeojsonSourceProperties(
        data: {'type': 'FeatureCollection', 'features': []},
        cluster: true,
        clusterMaxZoom: 11,
        clusterRadius: 44,
        // How many of a cluster's pins are in your book (yours or family's).
        clusterProperties: {
          'book': [
            '+',
            [
              'case',
              ['get', 'book'],
              1,
              0,
            ],
          ],
        },
      ),
    );
    const clustered = ['has', 'point_count'];
    await map.addCircleLayer(
      _source,
      _clusterLayer,
      CircleLayerProperties(
        circleRadius: const [
          'step',
          ['get', 'point_count'],
          14,
          10,
          17,
          50,
          21,
        ],
        circleColor: [
          'case',
          [
            '>',
            ['get', 'book'],
            0,
          ],
          _hex(nb.pandan),
          '#7B8A80',
        ],
        circleOpacity: 0.92,
        circleStrokeColor: '#FFFFFF',
        circleStrokeWidth: 2,
      ),
      filter: clustered,
    );
    await map.addSymbolLayer(
      _source,
      _countLayer,
      SymbolLayerProperties(
        textField: ['get', 'point_count_abbreviated'],
        textFont: ['Noto Sans Bold'], // in the OpenFreeMap style's glyphs
        textSize: 12,
        textColor: _hex(nb.paper), // white on light mode's deep green, near-black on dark mode's pale green
        textAllowOverlap: true,
        textIgnorePlacement: true,
      ),
      filter: clustered,
    );
    await map.addCircleLayer(
      _source,
      _dotLayer,
      const CircleLayerProperties(
        circleRadius: [
          'interpolate',
          ['linear'],
          ['zoom'],
          9,
          [
            '*',
            ['get', 'r'],
            0.45,
          ],
          12,
          ['get', 'r'],
        ],
        circleStrokeWidth: [
          'interpolate',
          ['linear'],
          ['zoom'],
          9,
          [
            'min',
            ['get', 'sw'],
            1.5,
          ],
          12,
          ['get', 'sw'],
        ],
        circleColor: ['get', 'fill'],
        circleOpacity: ['get', 'opacity'],
        circleStrokeColor: ['get', 'stroke'],
        circleSortKey: ['get', 'z'], // your book's pins over the others
      ),
      filter: [
        '!',
        ['has', 'point_count'],
      ],
    );
    await map.addSymbolLayer(
      _source,
      _faceLayer,
      const SymbolLayerProperties(
        iconImage: ['get', 'face'],
        // The image is the full dot's size: it shrinks with the dot.
        iconSize: [
          'interpolate',
          ['linear'],
          ['zoom'],
          9,
          0.45,
          12,
          1,
        ],
        iconOpacity: [
          'interpolate',
          ['linear'],
          ['zoom'],
          10.5,
          0,
          11.5,
          1,
        ],
        iconAllowOverlap: true,
        iconIgnorePlacement: true,
      ),
      filter: [
        'all',
        [
          '!',
          ['has', 'point_count'],
        ],
        ['has', 'face'],
      ],
    );
  }

  /// Coalesce updates while the native view is installing layers or painting pins.
  Future<void>? _drawing;
  bool _drawAgain = false;

  Future<void> _draw({bool fit = false}) {
    if (!mounted || !_styled || _map == null) return Future.value();
    if (_drawing != null) {
      _drawAgain = true;
      return _drawing!;
    }
    return _drawing = _renderPins(fit);
  }

  Future<void> _renderPins(bool fit) async {
    final version = _styleVersion;
    bool current() => mounted && version == _styleVersion;
    // Avoid flashing the status on every quick refresh.
    final delay = Timer(const Duration(milliseconds: 300), () {
      if (current()) setState(() => _painting = true);
    });
    try {
      do {
        _drawAgain = false;
        await _paint(version, fit: fit);
        fit = false;
      } while (current() && _drawAgain);
      if (current()) _pinsFailed = false;
    } catch (_) {
      if (current()) _pinsFailed = true;
    } finally {
      delay.cancel();
      if (current()) {
        _drawing = null;
        setState(() => _painting = false);
      }
    }
  }

  Future<void> _paint(int version, {bool fit = false}) async {
    final map = _map;
    if (map == null || !_styled || !mounted) return;
    final nb = Notebook.of(context);
    final places = _places.pinned;
    if (!_layers) {
      await _addLayers(map, nb);
      if (!mounted || version != _styleVersion) return;
      _layers = true;
      await _paintMarkets();
      if (!mounted || version != _styleVersion) return;
    }
    final nearby = othersNearby(_nearby, places);
    final features = <Map<String, dynamic>>[];
    final taps = <String, Map<String, dynamic>>{};
    void add(
      double lat,
      double lng,
      Map<String, dynamic> props,
      Map<String, dynamic> tap,
    ) {
      final id = 'f${features.length}';
      taps[id] = tap;
      features.add({
        'type': 'Feature',
        'id': id,
        'geometry': {
          'type': 'Point',
          'coordinates': [lng, lat],
        },
        'properties': props,
      });
    }

    for (final n in nearby) {
      add(
        n.lat,
        n.lng,
        {..._mark(MapMark.other, nb), 'z': 0, 'book': false},
        {'nearbyBranch': n.branchId},
      );
    }
    final ring = MapMark.family.stroke(nb);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    for (final p in places) {
      // A family member's save shows their photo once it is in the style.
      final saver = p.mine
          ? null
          : p.savedBy
                .where((s) => !s.isMe && s.avatar != null && s.userId != null)
                .firstOrNull;
      if (saver != null) _loadFace(saver.userId!, saver.avatar!, ring, dpr);
      for (final b in p.pins) {
        add(
          b.lat!,
          b.lng!,
          {
            ..._mark(
              !p.mine
                  ? MapMark.family
                  : b.pinnedByUser
                  ? MapMark.mineHandPin
                  : MapMark.mine,
              nb,
            ),
            'z': 1,
            'book': true,
            if (saver != null && _faceReady.contains(saver.avatar))
              'face': 'face-${saver.avatar}',
          },
          {'place': p.id, 'branch': b.id},
        );
      }
    }
    // New data replaces the old in place: no clear-and-redraw flicker.
    await map.setGeoJsonSource(_source, {
      'type': 'FeatureCollection',
      'features': features,
    });
    if (!mounted || version != _styleVersion) return;
    _features
      ..clear()
      ..addAll(taps);
    if (_hereHalo != null && _hereDot != null && _here != null) {
      await map.updateCircle(_hereHalo!, CircleOptions(geometry: _here));
      if (!mounted || version != _styleVersion) return;
      await map.updateCircle(_hereDot!, CircleOptions(geometry: _here));
    } else {
      await map.clearCircles();
      if (!mounted || version != _styleVersion) return;
      _hereHalo = null;
      _hereDot = null;
      final here = _here;
      if (here != null) {
        final hereCircles = await map.addCircles(
          [
            CircleOptions(
              geometry: here,
              circleRadius: 14,
              circleColor: _hereColor,
              circleOpacity: 0.16,
              circleStrokeWidth: 0,
            ),
            CircleOptions(
              geometry: here,
              circleRadius: 6.5,
              circleColor: _hereColor,
              circleStrokeWidth: 2.5,
              circleStrokeColor: '#FFFFFF',
            ),
          ],
          const [
            {'here': true},
            {'here': true},
          ],
        );
        if (!mounted || version != _styleVersion) return;
        _hereHalo = hereCircles[0];
        _hereDot = hereCircles[1];
      }
    }
    if (!fit) return;
    final box = pinBounds(places);
    if (box == null) return;
    final single = box.southwest == box.northeast;
    await quietMap(
      map.animateCamera(
        single
            ? CameraUpdate.newLatLngZoom(box.southwest, 14)
            : CameraUpdate.newLatLngBounds(
                box,
                left: 48,
                top: 64,
                right: 48,
                bottom: 120,
              ),
        duration: const Duration(milliseconds: 700),
      ),
    );
  }

  /// A face: the photo, round, in the family ring, added to the style once; then the pins are drawn again.
  void _loadFace(String userId, String avatar, Color ring, double dpr) {
    if (_faceReady.contains(avatar) || !_faceLoading.add(avatar)) return;
    final auth = context.read<AuthController>();
    final version = _styleVersion;
    unawaited(() async {
      try {
        final bytes = await auth.avatar(userId, avatar);
        final map = _map;
        if (bytes == null ||
            map == null ||
            !mounted ||
            version != _styleVersion) {
          return;
        }
        await map.addImage(
          'face-$avatar',
          await roundMapFace(bytes, ring, dpr),
        );
        if (!mounted || version != _styleVersion) return;
        _faceReady.add(avatar);
        if (mounted) unawaited(_draw());
      } catch (_) {
        // No photo: the plain dot stays.
      }
    }());
  }

  /// A cluster zooms in on itself; a pin acts as its circle did.
  Future<void> _featureTapped(
    Point<double> point,
    LatLng at,
    String id,
    String layer,
    Annotation? annotation,
  ) async {
    if (layer == _clusterLayer || layer == _countLayer) {
      final map = _map;
      double zoom = 9;
      try {
        zoom = (await map?.queryCameraPosition())?.zoom ?? 9;
      } on PlatformException {
        return;
      }
      await quietMap(
        map?.animateCamera(
          CameraUpdate.newLatLngZoom(at, zoom + 2),
          duration: const Duration(milliseconds: 500),
        ),
      );
    } else if (layer == _dotLayer || layer == _faceLayer) {
      _onTap(_features[id]);
    } else if (marketLayers.contains(layer)) {
      final branch = marketIdOf(id);
      final market = _markets.where((m) => m.branchId == branch).firstOrNull;
      if (market != null) _show(market, lat: market.lat, lng: market.lng);
    }
  }

  void _tapped(Circle c) => _onTap(c.data);

  void _onTap(Map<dynamic, dynamic>? data) {
    if (!mounted) return;
    final nearbyBranch = data?['nearbyBranch'] as String?;
    if (nearbyBranch != null) {
      final nearby = _nearby
          .where((n) => n.branchId == nearbyBranch)
          .firstOrNull;
      if (nearby != null) _showNearby(nearby);
      return;
    }
    final place = _places.byId(data?['place'] as String? ?? '');
    if (place == null) return;
    final branch =
        place.branches.where((b) => b.id == data?['branch']).firstOrNull ??
        place.savedBranch;
    _show((place, branch), lat: branch?.lat, lng: branch?.lng);
  }

  /// A tap on the map itself: a place label (OSM) shows its name at once, then our place of that name there if
  /// there is one; anywhere else goes back to the list, as Google Maps does.
  Future<void> _mapClicked(Point<double> point, LatLng at) async {
    final map = _map;
    if (map == null) return;
    List<dynamic> features = const [];
    try {
      features = await map.queryRenderedFeatures(point, _poiLayers, null);
    } on PlatformException {
      // A style still loading has no layers to ask.
    }
    final name = [
      for (final f in features)
        if (f case {'properties': {'name': final String n}}) n,
    ].firstOrNull;
    if (!mounted) return;
    if (name == null) {
      if (_selected != null) _show(null);
      return;
    }
    final label = MapLabel(name, at.latitude, at.longitude);
    _show(label, lat: at.latitude, lng: at.longitude);
    try {
      final hits = await _places.search(
        name,
        at.latitude,
        at.longitude,
        submit: false,
      );
      final hit = hits.where((h) => h.distanceM < 250).firstOrNull;
      if (hit == null || !mounted || _selected != label) return;
      setState(() => _selected = _pinOf(hit) ?? hit);
    } catch (_) {
      // The name stays: the label is all we know.
    }
  }

  /// A branch in your book, as a pin tap shows it.
  (Place, Branch)? _pinOf(PlaceHit hit) => [
    for (final p in _places.pinned)
      for (final b in p.pins)
        if (b.id == hit.branchId) (p, b),
  ].firstOrNull;

  /// The sheet shows [what] (null = the list), and the map centres a point above it.
  void _show(Object? what, {double? lat, double? lng}) {
    setState(() {
      _selected = what;
      _shown++;
    });
    _updateInsets();
    if (lat != null && lng != null) _flyTo(lat, lng);
  }

  /// A nearby place: yours as your pin, another one with Save.
  void _showNearby(NearbyBranch n) {
    final mine = n.saved ? _places.byId(n.savedPlaceId ?? '') : null;
    _show(
      mine == null
          ? n
          : (
              mine,
              mine.branches.where((b) => b.id == n.branchId).firstOrNull ??
                  mine.savedBranch,
            ),
      lat: n.lat,
      lng: n.lng,
    );
  }

  /// The sheet's "done" or X: back to the list; a saved search hit shows as your pin.
  void _closed(Object? result) =>
      result is Place ? _show((result, result.savedBranch)) : _show(null);

  void _backFromMap() {
    if (_selected != null) {
      _show(null);
      return;
    }
    if (widget.onLeave case final leave?) {
      leave();
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  /// Others' places near the map's centre, for the search bar.
  Future<List<PlaceHit>> _searchNear(String q, {required bool submit}) {
    final centre =
        _map?.cameraPosition?.target ?? const LatLng(3.139, 101.6869); // KL
    return _places.search(q, centre.latitude, centre.longitude, submit: submit);
  }

  /// A search pick: fly there. Yours (or an already saved one) opens its sheet, as a tap on its pin does; another
  /// place opens a sheet to save it.
  Future<void> _picked(Object hit) async {
    if (!mounted) return;
    if (hit is PlaceHit) {
      _show(_pinOf(hit) ?? hit, lat: hit.lat, lng: hit.lng);
      return;
    }
    final (place, branch) = hit as (Place, Branch);
    _show((place, branch), lat: branch.lat, lng: branch.lng);
  }

  void _flyTo(double lat, double lng) {
    unawaited(
      quietMap(
        _map?.easeCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(
              target: LatLng(lat, lng),
              zoom: 15,
              bearing: _bearing,
              tilt: _tilt,
            ),
          ),
          duration: const Duration(milliseconds: 900),
          interpolation: CameraAnimationInterpolation.easeInOut,
        ),
      ),
    );
  }

  Widget _nearbySheet(NearbyBranch place) => NearbySheet(
    place: place,
    onEdited: _loadNearby,
    onSave: () async {
      final saved = await saveAsMine(
        context,
        (a) => _places.saveBranch(place.branchId, anonymous: a),
      );
      if (!mounted) return;
      // The saved place carries the branch's fresh rating: canRate is true now for a verified saver.
      final rating = saved.branches
          .where((b) => b.id == place.branchId)
          .firstOrNull
          ?.rating;
      setState(() {
        _nearby = [
          for (final n in _nearby)
            n.branchId == place.branchId
                ? n.copyWith(
                    saved: true,
                    savedPlaceId: saved.id,
                    rating: rating,
                  )
                : n,
        ];
      });
      await _draw();
    },
  );

  /// Places with no pin, each with Find location / Set on map. Rebuilds as places get pinned: a found one leaves.
  Widget _unpinnedList(AppLocalizations l, double bottomPadding) =>
      Consumer<PlacesController>(
        builder: (context, places, _) {
          final text = Theme.of(context).textTheme;
          return ListView(
            shrinkWrap: true,
            padding: EdgeInsets.only(bottom: bottomPadding),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(spaceM, 0, spaceM, spaceS),
                child: Text(
                  l.unpinnedHelp,
                  style: text.bodyMedium?.copyWith(
                    color: Notebook.of(context).inkSoft,
                  ),
                ),
              ),
              for (final p in places.unpinned)
                ListTile(
                  leading: const PinMark(pinned: false),
                  onTap: () => context.push('/places/${p.id}'),
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.restaurant.name,
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (p.savedBranch case final b?) ...[
                        if (b.label != null && b.label != p.restaurant.name)
                          Text(b.label!, style: text.bodySmall),
                        UnpinnedActions(place: p, branch: b),
                      ],
                    ],
                  ),
                ),
            ],
          );
        },
      );

  /// The sheet's list: near me (the phone's location), and the places with no pin.
  Widget _nearbyList(AppLocalizations l, double bottomPadding) {
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    final shown = _nearby;
    final unpinned = _places.unpinned.length;
    return ListView(
      key: const ValueKey('map-sheet-list'),
      padding: EdgeInsets.fromLTRB(spaceM, 0, spaceM, spaceM + bottomPadding),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l.feedNearMe,
                style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (_nearbyLoading || (_finding && _here == null))
              SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  semanticsLabel: _nearbyLoading
                      ? l.mapNearbyLoading
                      : l.pinFindingYou,
                  strokeWidth: 2,
                ),
              ),
          ],
        ),
        const SizedBox(height: spaceS),
        if (_here == null && _finding)
          Text(l.pinFindingYou)
        else if (_nearbyFailed)
          TextButton.icon(
            onPressed: _loadNearby,
            icon: const Icon(Icons.refresh),
            label: Text('${l.mapNearbyFailed} ${l.tryAgain}'),
          )
        else if (_here == null)
          InkWell(
            onTap: _myLocation,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: kMinInteractiveDimension,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l.feedLocationOff,
                  style: text.bodyMedium?.copyWith(color: nb.inkSoft),
                ),
              ),
            ),
          )
        else if (shown.isEmpty && !_nearbyLoading)
          Text(
            l.mapSearchNone,
            style: text.bodyMedium?.copyWith(color: nb.inkSoft),
          ),
        for (final n in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: spaceS),
            child: SizedBox(
              key: ValueKey('nearby-card-${n.branchId}'),
              height: NearbyCard.heightOf(context),
              child: NearbyCard(place: n, onTap: () => _showNearby(n)),
            ),
          ),
        if (unpinned > 0)
          ListTile(
            key: const ValueKey('map-sheet-unpinned'),
            contentPadding: EdgeInsets.zero,
            leading: const PinMark(pinned: false),
            title: Text(
              l.unpinnedCount(unpinned),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            trailing: Icon(Icons.chevron_right, color: nb.inkSoft),
            onTap: () => _show(_unpinned),
          ),
      ],
    );
  }

  Widget _sheetContent(
    AppLocalizations l,
    double bottomPadding,
  ) => switch (_selected) {
    null => _nearbyList(l, bottomPadding),
    _unpinned => _unpinnedList(l, bottomPadding),
    final NearbyBranch n => _nearbySheet(n),
    (final Place p, final Branch? b) => PinSheet(place: p, branch: b),
    final PlaceHit h => SearchHitSheet(hit: h, places: _places),
    final MapLabel label => MapLabelSheet(label: label),
    final Market m => MarketSheet(
      market: m,
      places: _places,
      distanceM: _here == null
          ? null
          : (distanceKm(_here!.latitude, _here!.longitude, m.lat, m.lng) * 1000)
                .round(),
      onSaved: (placeId) {
        if (!mounted) return;
        setState(() {
          _markets = [
            for (final x in _markets)
              x.branchId == m.branchId ? x.copyWith(savedPlaceId: placeId) : x,
          ];
          if (identical(_selected, m)) {
            _selected = m.copyWith(savedPlaceId: placeId);
          }
        });
      },
    ),
    _ => const SizedBox.shrink(),
  };

  double _panel = 0;
  double _mapHeight = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_style != mapStyle(context)) {
      _style = mapStyle(context);
      _waitForStyle();
    }
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final panel = mapPanelWidth(size.width - safe.horizontal);
    final occupied = panel == 0 ? 0.0 : panel + safe.left;
    if (_panel == occupied && _mapHeight == size.height) return;
    _panel = occupied;
    _mapHeight = size.height;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateInsets();
    });
  }

  void _updateInsets() {
    final inset = _panel > 0
        ? EdgeInsets.only(left: _panel)
        : _selected == null
        ? EdgeInsets.zero
        : EdgeInsets.only(bottom: _mapHeight * MapSheet.half);
    unawaited(quietMap(_map?.updateContentInsets(inset)));
  }

  (String, VoidCallback?)? _status(
    AppLocalizations l,
    PlacesController places,
  ) {
    if (!_styled) {
      if (_timedOut) return (l.mapLoadFailed, _retryMap);
      return (l.mapLoading, null);
    }
    if (_pinsFailed) return (l.mapPinsFailed, _retryMap);
    if (places.loading || _painting) return (l.mapPinsLoading, null);
    if (places.error != null) return (l.mapPinsFailed, places.load);
    if (_failedMarket case final centre?) {
      return (l.mapMarketsFailed, () => _loadMarkets(centre));
    }
    if (_marketsLoading) return (l.mapMarketsLoading, null);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final places = context.watch<PlacesController>();
    final side = _panel > 0;
    final view = _view;
    final status = _status(l, places);
    // No app bar: the search bar floats on the map, the buttons below it. The keyboard covers the map and the
    // sheet (resizing a native map view stutters).
    final belowBar =
        MediaQuery.paddingOf(context).top + 8 + MapSearchBar.height + 12;
    // This map Scaffold doesn't resize for the keyboard, so its body can extend behind system UI and Home's nav.
    // Reserve that area for the sheet content while leaving the sheet surface anchored to the screen bottom.
    final sheetContentBottom = side
        ? MediaQuery.paddingOf(context).bottom
        : navRoom(context);
    // Keep the existing peek size: handle, first line, and the body's bottom inset.
    final peek =
        MapSheet.handleHeight +
        MediaQuery.textScalerOf(context).scale(48) +
        MediaQuery.paddingOf(context).bottom;
    return PopScope(
      // Back closes what the sheet shows first, as Google Maps does.
      canPop: _selected == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _show(null);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: Theme.of(context).brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
          // The keyboard covers the map instead of resizing it: a native map view re-laid out every frame stutters.
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: [
              MapLibreMap(
                key: ValueKey(view),
                styleString: _style!,
                initialCameraPosition: malaysiaCamera,
                onMapCreated: (c) {
                  if (mounted && view == _view) _created(c);
                },
                onStyleLoadedCallback: () {
                  if (view == _view) unawaited(_styleLoaded());
                },
                onCameraIdle: _cameraIdle,
                onMapClick: _mapClicked,
                // Pan, pinch-zoom, two-finger rotate and two-finger tilt (3D) all on.
                rotateGesturesEnabled: true,
                scrollGesturesEnabled: true,
                zoomGesturesEnabled: true,
                tiltGesturesEnabled: true,
                dragEnabled: true,
                doubleClickZoomEnabled: true,
                compassEnabled: false, // our own north button: always there, on the notebook's paper
                // No per-frame camera stream: the page queries the camera on idle (compass + tilt).
                trackCameraPosition: false,
                // The native location component is created before permission is granted and does not
                // reliably start afterwards; _draw paints our own dot as soon as we have a fix.
                myLocationEnabled: false,
                // Pins are style layers (_addLayers); annotations are only the you-are-here dot.
                annotationOrder: const [AnnotationType.circle],
                annotationConsumeTapEvents: const [AnnotationType.circle],
                logoEnabled: false,
                // The credit OpenStreetMap needs stays, as a faint "i" in the bottom-left corner.
                attributionButtonPosition: AttributionButtonPosition.bottomLeft,
                attributionButtonMargins: Point(
                  _panel + spaceS,
                  side ? 8 : peek + 8,
                ),
                attributionButtonColor: nb.ink.withValues(alpha: 0.3),
              ),
              if (_map != null)
                Positioned(
                  top: belowBar,
                  right: 12,
                  child: Column(
                    children: [
                      NorthButton(
                        bearing: _bearing,
                        tooltip: l.northUp,
                        onPressed: _northUp,
                      ),
                      const SizedBox(height: 8),
                      LocationButton(
                        tooltip: l.myLocation,
                        onPressed: _myLocation,
                        busy: _finding,
                      ),
                      const SizedBox(height: 8),
                      ViewModeButton(
                        threeD: _tilt > 1,
                        tooltip: _tilt > 1 ? l.view2d : l.view3d,
                        onPressed: _toggleTilt,
                      ),
                      const SizedBox(height: 8),
                      const MapLegendButton(),
                    ],
                  ),
                ),
              if (status != null)
                Positioned(
                  top: belowBar,
                  left: _panel + spaceM,
                  right: 72,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: IgnorePointer(
                      ignoring: status.$2 == null,
                      child: Semantics(
                        liveRegion: true,
                        child: MapSlip(
                          child: status.$2 == null
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox.square(
                                      dimension: spaceM,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                    const SizedBox(width: spaceS),
                                    Flexible(child: Text(status.$1)),
                                  ],
                                )
                              : TextButton.icon(
                                  onPressed: status.$2,
                                  icon: const Icon(Icons.refresh),
                                  label: Text('${status.$1} ${l.tryAgain}'),
                                ),
                        ),
                      ),
                    ),
                  ),
                )
              else if (!_finding &&
                  places.loaded &&
                  places.pinned.isEmpty &&
                  _nearby.isEmpty &&
                  _here == null)
                Positioned(
                  left: _panel + spaceM,
                  right: 72,
                  top: belowBar,
                  child: MapSlip(
                    child: Text(l.mapEmpty, textAlign: TextAlign.center),
                  ),
                ),
              // Keyed: the slips above come and go, and a re-created sheet would attach its controller twice.
              Positioned(
                key: const ValueKey('map-sheet-host'),
                top: 0,
                bottom: 0,
                left: 0,
                width: side ? _panel : null,
                right: side ? null : 0,
                child: MapSheet(
                  controller: _sheet,
                  sidePanel: side,
                  peek: peek,
                  contentBottomInset: sheetContentBottom,
                  // Full: [spaceM] under the search bar, so the bar does not sit on the sheet's edge.
                  top: side
                      ? MediaQuery.paddingOf(context).top + spaceS
                      : belowBar - 12 + spaceM,
                  shown: _shown,
                  showClose: _selected != null,
                  onClose: _closed,
                  child: KeyedSubtree(
                    key: ValueKey(_shown),
                    child: _sheetContent(l, sheetContentBottom),
                  ),
                ),
              ),
              // Last: its results drop over everything else.
              // Keep the search field over the visible map.
              Positioned(
                top: 0,
                left: _panel + 12,
                width: side
                    ? min(
                        460.0,
                        MediaQuery.sizeOf(context).width - _panel - spaceL,
                      )
                    : null,
                right: side ? null : 12,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: MapSearchBar(
                      places: places.pinned,
                      search: _searchNear,
                      recent: _places.recentSearches,
                      onPicked: _picked,
                      reserveBottom: side ? 0 : peek,
                      action: Material(
                        color: nb.paper,
                        elevation: 3,
                        shadowColor: nb.ink.withValues(alpha: 0.3),
                        shape: CircleBorder(side: BorderSide(color: nb.line)),
                        child: const SizedBox.square(
                          dimension: MapSearchBar.height,
                          child: SavedButton(key: ValueKey('map-saved')),
                        ),
                      ),
                      onBack: _backFromMap,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 22 points across, the family dot's full size (radius 8 + ring 3): [ring] round the photo, cropped to a circle. PNG at the screen's pixel ratio (the map
/// reads an image at that ratio on Android and iOS), so it stays sharp.
@visibleForTesting
Future<Uint8List> roundMapFace(Uint8List photo, Color ring, double dpr) async {
  final size = (22 * dpr).round();
  final border = 3 * dpr;
  final codec = await ui.instantiateImageCodec(
    photo,
    targetWidth: size,
    targetHeight: size, // the picture is a square crop already
  );
  ui.Image? image;
  ui.Picture? picture;
  ui.Image? out;
  try {
    image = (await codec.getNextFrame()).image;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final c = Offset(size / 2, size / 2);
    canvas.drawCircle(c, size / 2, Paint()..color = ring);
    final inner = Rect.fromCircle(center: c, radius: size / 2 - border);
    canvas.clipPath(Path()..addOval(inner));
    paintImage(canvas: canvas, rect: inner, image: image, fit: BoxFit.cover);
    picture = rec.endRecording();
    out = await picture.toImage(size, size);
    final png = await out.toByteData(format: ui.ImageByteFormat.png);
    return png!.buffer.asUint8List();
  } finally {
    out?.dispose();
    picture?.dispose();
    image?.dispose();
    codec.dispose();
  }
}

/// A map call that may outlive its map: leaving the map page mid-animation (or the activity being recreated)
/// destroys the native view, and the call then fails with MAP_NOT_READY, or with MissingPluginException once its
/// channel is gone (a redraw still running when the page was left). Nothing is left to update, so it is dropped.
Future<void> quietMap(Future<Object?>? call) async {
  try {
    await call;
  } on PlatformException {
    // The map has gone.
  } on MissingPluginException {
    // Its channel has gone too.
  }
}
