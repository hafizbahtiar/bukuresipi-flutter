import 'package:flutter/services.dart';

int _holders = 0;

/// Keeps the screen on while at least one page asks (a recipe being cooked from). Call with true, then once with false.
/// shortcut: Android only (MainActivity.kt); add it to the iOS runner when iOS ships.
Future<void> keepScreenOn(bool on) async {
  final before = _holders > 0;
  _holders += on ? 1 : -1;
  if (before == _holders > 0) return;
  try {
    await const MethodChannel('bukuresipi/device')
        .invokeMethod<void>('keepScreenOn', on);
  } on MissingPluginException {
    // iOS for now, tests: the screen sleeps as usual.
  }
}
