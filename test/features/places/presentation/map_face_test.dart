import 'dart:convert';

import 'package:bukuresipi_flutter/features/places/presentation/pages/places_map_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'map face PNG remains usable after disposing the render resources',
    () async {
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
      );
      final face = await roundMapFace(png, Colors.red, 2);
      final decoded = await decodeImageFromList(face);
      expect(decoded.width, 44);
      expect(decoded.height, 44);
      decoded.dispose();
    },
  );
}
