import 'package:bukuresipi_flutter/core/theme/app_theme.dart';
import 'package:bukuresipi_flutter/core/widgets/base/tabs.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

DetailSection _tab(String id) => DetailSection(
  id: id,
  label: id,
  rows: [TextField(key: ValueKey('field-$id'))],
);

Widget _app(List<DetailSection> sections) => MaterialApp(
  theme: ThemeData(extensions: const [Notebook.light]),
  home: Scaffold(body: EditTabs(sections: sections)),
);

void main() {
  testWidgets(
    'a tab arriving before the picked one keeps the pick and what was typed',
    (tester) async {
      await tester.pumpWidget(_app([_tab('Details'), _tab('Notes')]));
      await tester.tap(find.text('Notes'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('field-Notes')), 'hi');

      // Price arrives in front of Notes.
      await tester.pumpWidget(
        _app([_tab('Details'), _tab('Price'), _tab('Notes')]),
      );
      await tester.pumpAndSettle();

      final notes = find.byKey(const ValueKey('field-Notes'));
      expect(notes.hitTestable(), findsOneWidget);
      expect(find.descendant(of: notes, matching: find.text('hi')), findsOne);
    },
  );
}
