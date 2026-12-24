import 'package:bukuresipi_flutter/features/recipes/domain/recipe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? note(String raw, String? name, [String? quantity, String? unit]) =>
      RecipeIngredient(
        rawText: raw,
        name: name,
        quantity: quantity,
        unit: unit,
      ).note;

  test('what the line says beyond amount and name is kept', () {
    expect(
      note(
        '20 tangkai cili kering, direndam dan dibuang biji',
        'Cili kering',
        '20',
        'tangkai',
      ),
      'direndam dan dibuang biji',
    );
    expect(note('1 ekor ayam, potong 12', 'Ayam', '1', 'ekor'), 'potong 12');
    expect(note('2 cups of flour, sifted', 'Flour', '2', 'cups'), 'sifted');
    // Another word for the catalogue's name: nothing is dropped.
    expect(
      note('3 cloves garlic, minced', 'Bawang putih', '3', 'cloves'),
      'garlic, minced',
    );
  });

  test('nothing more to say = no note', () {
    expect(note('500g ayam', 'Ayam', '500', 'g'), isNull);
    expect(note('½ cawan gula', 'Gula', '1/2', 'cawan'), isNull);
    expect(note('sedikit bahan rahsia', null), isNull);
  });
}
