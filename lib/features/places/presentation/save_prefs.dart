import 'package:shared_preferences/shared_preferences.dart';

/// The "Show my name" switch is remembered per kind: `save` (a place save) or `review`.
String _anonymousKey(String kind) => '$kind.anonymous';

const firstNoteKey = 'save.firstNoteShown';

bool lastAnonymous(SharedPreferences prefs, String kind) =>
    prefs.getBool(_anonymousKey(kind)) ?? false;

Future<void> rememberAnonymous(SharedPreferences prefs, String kind, bool v) =>
    prefs.setBool(_anonymousKey(kind), v);

/// Per account, not per phone: forgotten on sign-out.
Future<void> clearSavePrefs(SharedPreferences prefs) => Future.wait([
  prefs.remove(firstNoteKey),
  prefs.remove(_anonymousKey('save')),
  prefs.remove(_anonymousKey('review')),
]);
