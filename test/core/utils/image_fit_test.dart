import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bukuresipi_flutter/core/utils/image_fit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_editor/image_editor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('a shared image shrinks to 2000 x 4000 at most, keeping its shape; never enlarged', () {
    expect(fitScale(1080, 2400), 1); // a phone screenshot fits
    expect(fitScale(4000, 3000), 0.5); // a camera photo: by width
    expect(
      fitScale(1080, 12000),
      closeTo(1 / 3, 1e-9),
    ); // a long scroll capture: by height
    expect(fitScale(1500, 4000, maxHeight: 2000), 0.5); // a scanned receipt
  });

  test('over 3 MB: 95% first, then lower only until it fits; a photo that fits is sent as it is', () async {
    final dir = await Directory.systemTemp.createTemp('fit');
    addTearDown(() => dir.delete(recursive: true));
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
    );
    final small = File('${dir.path}/small.png')..writeAsBytesSync(png);
    final big = File('${dir.path}/big.png')
      ..writeAsBytesSync([...png, ...Uint8List(maxPhotoBytes)]);
    final tried = <int>[];
    ImageEditorPlatform.instance = _Editor((quality) {
      tried.add(quality);
      return File('${dir.path}/q$quality.jpg')
        ..writeAsBytesSync(Uint8List(maxPhotoBytes + (quality > 80 ? 1 : 0)));
    });

    expect(await fitImage(small.path), small.path);
    expect(tried, isEmpty);
    expect(await fitImage(big.path), '${dir.path}/q75.jpg');
    expect(tried, [95, 85, 75]);
  });
}

class _Editor extends ImageEditorPlatform {
  _Editor(this.encode);

  final File Function(int quality) encode;

  @override
  Future<File?> editFileImageAndGetFile({
    required File file,
    required ImageEditorOption imageEditorOption,
  }) async => encode(imageEditorOption.outputFormat.quality);

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
