import 'package:bukuresipi_flutter/core/theme/app_theme.dart';
import 'package:bukuresipi_flutter/features/places/domain/nearby_math.dart';
import 'package:bukuresipi_flutter/features/places/presentation/widgets/map_legend.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';

import '../places_fixtures.dart';

void main() {
  testWidgets(
    'the legend lists every dot, others included, and has no switch',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ms')],
          home: const Scaffold(body: MapLegend()),
        ),
      );
      expect(find.byType(MapMarkDot), findsNWidgets(MapMark.values.length));
      expect(find.text('Other people\'s place'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
    },
  );

  test(
    'the map shows a nearby place nobody in the book saved, drawn as other',
    () {
      final mine = place(id: 'p-1', lat: 3.1);
      final book = [mine];
      final inBook = nearbyBranch(
        branchId: 'b-1',
        saved: true,
        savedPlaceId: 'p-1',
      );
      final stranger = nearbyBranch(branchId: 'b-other');
      expect(othersNearby([inBook, stranger], book), [stranger]);
      expect(MapMark.other.radius, lessThan(MapMark.mine.radius));
      expect(MapMark.other.fill(Notebook.light).a, lessThan(1));
    },
  );
}
