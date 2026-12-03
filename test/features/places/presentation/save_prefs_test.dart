import 'package:bukuresipi_flutter/features/places/presentation/save_prefs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('the switch is remembered per kind, off until set', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(lastAnonymous(prefs, 'save'), isFalse);
    await rememberAnonymous(prefs, 'save', true);
    expect(lastAnonymous(prefs, 'save'), isTrue);
    expect(lastAnonymous(prefs, 'review'), isFalse);
    expect(prefs.getBool('save.anonymous'), isTrue);
    await rememberAnonymous(prefs, 'review', true);
    expect(prefs.getBool('review.anonymous'), isTrue);
  });
}
