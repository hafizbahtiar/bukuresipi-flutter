import 'dart:math' as math;
import 'dart:ui' show TargetImageSize;

import 'package:flutter/widgets.dart';

/// Physical pixels for a small image with a known logical size.
int previewPixels(BuildContext context, double size, {int limit = 1280}) =>
    (size * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(1, limit);

/// Decodes [image] just large enough to cover a [width] × [height] box (physical pixels), keeping its aspect ratio
/// and never upscaling. A width-only decode blurs a wide logo under [BoxFit.cover]; a fit decode blurs it too.
class CoverResizeImage extends ImageProvider<(Object, int, int)> {
  const CoverResizeImage(
    this.image, {
    required this.width,
    required this.height,
  });

  final ImageProvider<Object> image;
  final int width;
  final int height;

  @override
  Future<(Object, int, int)> obtainKey(ImageConfiguration configuration) =>
      image.obtainKey(configuration).then((key) => (key, width, height));

  @override
  ImageStreamCompleter loadImage(
    (Object, int, int) key,
    ImageDecoderCallback decode,
  ) => image.loadImage(
    key.$1,
    (buffer, {getTargetSize}) =>
        decode(buffer, getTargetSize: (w, h) => coverSize(w, h, width, height)),
  );

  @visibleForTesting
  static TargetImageSize coverSize(int w, int h, int boxW, int boxH) {
    final scale = math.min(1.0, math.max(boxW / w, boxH / h));
    return TargetImageSize(
      width: math.max(1, (w * scale).round()),
      height: math.max(1, (h * scale).round()),
    );
  }
}

/// Resolve against the actual pane or sheet, including split-screen layouts.
class PhotoPreview extends StatelessWidget {
  const PhotoPreview({super.key, required this.builder});

  final Widget Function(int pixels) builder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => builder(
      previewPixels(
        context,
        constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width,
      ),
    ),
  );
}
