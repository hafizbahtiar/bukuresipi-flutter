import 'package:bukuresipi_flutter/core/widgets/system_pages.dart';
import 'package:bukuresipi_flutter/core/widgets/wide_page.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/pages/change_email_page.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../fakes.dart';

void main() {
  testWidgets('email draft, selection and focus survive folding both ways', (
    t,
  ) async {
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(720, 840);
    await t.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthController(FakeAuthRepository()),
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: WidePage(child: ChangeEmailPage()),
        ),
      ),
    );
    await t.pumpAndSettle();
    final email = find.byType(EditableText).first;
    await t.enterText(email, 'draft@example.com');
    final before = t.widget<EditableText>(email).controller.value;
    for (final width in [721.0, 720.0, 390.0, 1280.0, 390.0]) {
      t.view.physicalSize = Size(width, 840);
      await t.pumpAndSettle();
      final field = t.widget<EditableText>(email);
      expect(field.controller.value, before);
      expect(field.focusNode.hasFocus, isTrue);
    }
  });

  for (final locale in ['ms', 'en']) {
    testWidgets('update action reachable at 200% in $locale', (t) async {
      addTearDown(t.view.reset);
      t.view.devicePixelRatio = 1;
      for (final size in [const Size(320, 640), const Size(800, 360)]) {
        t.view.physicalSize = size;
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            locale: Locale(locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const UpdateRequiredPage(),
          ),
        );
        await t.pumpAndSettle();
        final store = find.byKey(const ValueKey('update-store'));
        await t.ensureVisible(store);
        await t.pumpAndSettle();
        expect(store.hitTestable(), findsOneWidget);
        expect(t.takeException(), isNull);
      }
    });
  }
}
