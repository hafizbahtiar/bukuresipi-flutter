import 'package:bukuresipi_flutter/features/places/domain/place.dart';
import 'package:bukuresipi_flutter/features/places/domain/saver.dart';
import 'package:bukuresipi_flutter/features/places/presentation/places_controller.dart';
import 'package:bukuresipi_flutter/features/places/presentation/save_prefs.dart';
import 'package:bukuresipi_flutter/features/places/presentation/widgets/visibility_choice.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../places_fixtures.dart';

Future<void> save(WidgetTester t, Place returned) async {
  final controller = PlacesController(FakePlaces());
  late BuildContext ctx;
  await t.pumpWidget(
    ChangeNotifierProvider.value(
      value: controller,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ms')],
        home: Scaffold(
          body: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    ),
  );
  await t.runAsync(() => saveAsMine(ctx, (_) async => returned));
  await t.pump();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a save that is not public shows no note and keeps the flag', (
    t,
  ) async {
    await save(t, place(visibility: SaveVisibility.family));
    expect(find.textContaining('for everyone'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(firstNoteKey), isNull);
  });

  testWidgets('the note follows the returned save: masked name', (t) async {
    await save(t, place(visibility: SaveVisibility.public, anonymous: true));
    expect(find.textContaining('masked name'), findsOneWidget);
  });

  testWidgets('after a sign-out clear the note shows again, switch is off', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({
      firstNoteKey: true,
      'save.anonymous': true,
      'review.anonymous': true,
    });
    final prefs = await SharedPreferences.getInstance();
    await clearSavePrefs(prefs);
    expect(lastAnonymous(prefs, 'save'), isFalse);
    expect(lastAnonymous(prefs, 'review'), isFalse);
    await save(t, place(visibility: SaveVisibility.public));
    expect(find.textContaining('for everyone'), findsOneWidget);
  });
}
