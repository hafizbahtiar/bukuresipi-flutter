import 'package:bukuresipi_flutter/core/widgets/photo_preview.dart';
import 'package:bukuresipi_flutter/core/widgets/catalogue_photo.dart';
import 'package:extended_image/extended_image.dart';

import 'dart:ui' show TargetImageSize;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('catalogue decode follows tile DPR and preserves disk cache', (
    t,
  ) async {
    for (final (size, expected) in [(40.0, 120), (240.0, 512)]) {
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(devicePixelRatio: 3),
            child: Center(child: CataloguePhoto('test', size: size)),
          ),
        ),
      );
      final provider =
          t.widget<ExtendedImage>(find.byType(ExtendedImage)).image
              as CoverResizeImage;
      expect((provider.width, provider.height), (expected, expected));
      expect((provider.image as ExtendedNetworkImageProvider).cache, isTrue);
    }
  });

  test('cover decode keeps the short side of a wide logo, never upscales', () {
    TargetImageSize size(int w, int h) =>
        CoverResizeImage.coverSize(w, h, 120, 120);
    // A 3:1 logo: width-only decoding gave 120 x 40, blurred 3x under BoxFit.cover.
    expect((size(512, 170).width, size(512, 170).height), (361, 120));
    expect((size(1600, 400).width, size(1600, 400).height), (480, 120));
    expect((size(512, 512).width, size(512, 512).height), (120, 120));
    expect((size(60, 30).width, size(60, 30).height), (60, 30));
  });

  testWidgets('preview follows pane width and density, capped on tablets', (
    t,
  ) async {
    for (final (width, dpr, expected) in [
      (320.0, 2.0, 640),
      (240.5, 3.0, 722),
      (1280.0, 2.0, 1280),
    ]) {
      await t.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(1280, 800),
            devicePixelRatio: dpr,
          ),
          child: OverflowBox(
            maxWidth: 1280,
            minWidth: 0,
            child: SizedBox(
              width: width,
              child: PhotoPreview(
                builder: (pixels) {
                  expect(pixels, expected);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );
    }
  });
}
