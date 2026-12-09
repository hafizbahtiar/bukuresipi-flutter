import 'package:bukuresipi_flutter/features/receipts/data/secure_einvoice_details.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemorySecureStorage extends Fake implements FlutterSecureStorage {
  final values = <String, String>{
    'einvoice_details.u-1': 'first',
    'einvoice_details.u-2': 'second',
    'refresh_token': 'keep',
  };

  @override
  Future<Map<String, String>> readAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => Map.of(values);

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => values.remove(key);
}

void main() {
  test('account deletion clears only that user when signed in', () async {
    final storage = _MemorySecureStorage();
    await SecureEinvoiceDetails(storage).clearForAccountDeletion('u-1');

    expect(storage.values, {
      'einvoice_details.u-2': 'second',
      'refresh_token': 'keep',
    });
  });

  test(
    'signed-out account deletion clears orphaned e-invoice records only',
    () async {
      final storage = _MemorySecureStorage();
      await SecureEinvoiceDetails(storage).clearForAccountDeletion(null);

      expect(storage.values, {'refresh_token': 'keep'});
    },
  );
}
