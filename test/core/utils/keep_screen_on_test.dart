import 'package:bukuresipi_flutter/core/utils/keep_screen_on.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('on with the first page that asks, off only after the last', (
    t,
  ) async {
    final calls = <Object?>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('bukuresipi/device'),
      (call) async {
        calls.add(call.arguments);
        return null;
      },
    );
    await keepScreenOn(true);
    await keepScreenOn(true); // the next recipe opens before this one closes
    await keepScreenOn(false);
    expect(calls, [true]);
    await keepScreenOn(false);
    expect(calls, [true, false]);
  });
}
