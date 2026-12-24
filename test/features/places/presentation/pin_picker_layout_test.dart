import 'package:bukuresipi_flutter/features/places/presentation/pages/pin_picker_page.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;

void main() {
  testWidgets('pin and save remain reachable at 200% across rotation', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(600, 320);
    t.view.padding = const FakeViewPadding(top: 24, bottom: 12);
    addTearDown(t.view.reset);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    const canvas = ValueKey('canvas');
    var saved = false;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('ms'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          appBar: AppBar(toolbarHeight: 76),
          body: PinPickerBody(
            map: const ColoredBox(key: canvas, color: Colors.green),
            point: const LatLng(3.1579, 101.7),
            resultOnly: false,
            onSave: () => saved = true,
          ),
        ),
      ),
    );
    final map = find.byKey(canvas);
    final button = find.byType(FilledButton);
    final element = t.element(map);
    expect(t.getSize(map).height, greaterThanOrEqualTo(200));
    expect(t.getRect(map).right, lessThanOrEqualTo(t.getRect(button).left));
    expect(button.hitTestable(), findsOneWidget);
    await t.ensureVisible(find.textContaining('3.157900'));
    await t.pumpAndSettle();
    expect(find.textContaining('3.157900').hitTestable(), findsOneWidget);
    t.view.physicalSize = const Size(320, 600);
    await t.pumpAndSettle();
    expect(t.element(map), same(element));
    expect(t.getSize(map).height, greaterThanOrEqualTo(250));
    expect(t.getRect(map).bottom, lessThanOrEqualTo(t.getRect(button).top));
    await t.tap(button);
    await t.pump();
    expect(saved, isTrue);
    expect(t.takeException(), isNull);
  });
}
