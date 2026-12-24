import 'package:bukuresipi_flutter/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  test(
    'field edges and yellow icons are at least 3:1 on paper, errors 4.5:1',
    () {
      for (final nb in [Notebook.light, Notebook.dark]) {
        expect(contrast(nb.edge, nb.paper), greaterThanOrEqualTo(3));
        expect(contrast(nb.kunyitInk, nb.paper), greaterThanOrEqualTo(3));
        expect(contrast(nb.errorInk, nb.paper), greaterThanOrEqualTo(4.5));
      }
    },
  );
}
