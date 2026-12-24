// Standalone Android fixture. No user session, remote map tiles or social URLs.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:bukuresipi_flutter/core/network/photo_cache.dart';
import 'package:bukuresipi_flutter/features/shares/data/webview_caption_reader.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

final _nav = GlobalKey<NavigatorState>();
final _photos = PhotoCache();
// Monotonic, so a sample delayed by Android's cached-app freezer shows up as late and the parser rejects it.
final _sincePause = Stopwatch();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  WidgetsBinding.instance.addObserver(PhotoMemoryObserver());
  runApp(
    MaterialApp(
      navigatorKey: _nav,
      home: const Scaffold(body: Text('Memory probe')),
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_run()));
}

Future<void> _sample(String phase) async {
  await Future<void>.delayed(const Duration(seconds: 1));
  final status = await File('/proc/self/status').readAsString();
  int kb(String key) => int.parse(
    RegExp(
      '$key:'
      r'\s+(\d+) kB',
    ).firstMatch(status)![1]!,
  );
  final anon = kb('RssAnon');
  final swap = kb('VmSwap');
  final retained = List.generate(
    32,
    (i) => '$i',
  ).where(_photos.containsKey).length;
  debugPrint(
    'BR_PROBE $phase anonKiB=$anon swapKiB=$swap totalKiB=${anon + swap} entries=$retained flutterBytes=${imageCache.currentSizeBytes} pausedMs=${_sincePause.elapsedMilliseconds}',
  );
}

Future<void> _run() async {
  await _sample('baseline');
  for (var i = 1; i <= 5; i++) {
    final loaded = Completer<void>();
    final route = _nav.currentState!.push<void>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          body: MapLibreMap(
            styleString: '{"version":8,"sources":{},"layers":[{"id":"bg","type":"background","paint":{"background-color":"#99ccaa"}}]}',
            initialCameraPosition: const CameraPosition(
              target: LatLng(3.14, 101.68),
              zoom: 12,
            ),
            onStyleLoadedCallback: () {
              if (!loaded.isCompleted) loaded.complete();
            },
          ),
        ),
      ),
    );
    await loaded.future.timeout(const Duration(seconds: 25));
    await _sample('map_$i');
    _nav.currentState!.pop();
    await route;
    await _sample('after_map_$i');
    final done = Completer<void>();
    final web = HeadlessInAppWebView(
      initialSettings: WebViewCaptionReader.settings,
      initialData: InAppWebViewInitialData(
        data: '<html><head><meta property="og:description" content="fixture"></head><body>test</body></html>',
      ),
      onLoadStop: (controller, _) async {
        final value = await controller.evaluateJavascript(
          source: WebViewCaptionReader.metaScript,
        );
        if (value == 'fixture' && !done.isCompleted) done.complete();
      },
    );
    try {
      await web.run();
      await done.future.timeout(const Duration(seconds: 15));
      await _sample('web_$i');
    } finally {
      await web.dispose();
    }
    await _sample('after_web_$i');
  }
  for (var i = 0; i < 32; i++) {
    await _photos.load(
      '$i',
      () async => Uint8List(1024 * 1024)..fillRange(0, 1024 * 1024, i),
    );
  }
  if (_photos.containsKey('19') || !_photos.containsKey('20')) {
    throw StateError('LRU');
  }
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(Colors.orange, BlendMode.src);
  final picture = recorder.endRecording();
  final image = await picture.toImage(512, 512);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  for (var i = 0; i < 8; i++) {
    await precacheImage(
      MemoryImage(Uint8List.fromList(png!.buffer.asUint8List())),
      _nav.currentContext!,
    );
  }
  await _sample('cache_full');
  final paused = Completer<void>();
  final listener = AppLifecycleListener(
    onPause: () {
      if (paused.isCompleted) return;
      _sincePause.start();
      paused.complete();
    },
  );
  debugPrint('BR_PROBE ready');
  await paused.future;
  listener.dispose();
  await Future<void>.delayed(const Duration(seconds: 4));
  await _sample('home_5s');
  await Future<void>.delayed(const Duration(seconds: 24));
  await _sample('home_30s');
}
