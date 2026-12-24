import '../../shares/presentation/share_intake_test.dart'
    show FakeCaptions, FakeIncoming, FakeShares;

import 'package:bukuresipi_flutter/features/shares/presentation/share_intake.dart';
import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/pages/login_page.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../fakes.dart';

void main() {
  Future<void> pump(WidgetTester t, FakeAuthRepository repo) => t.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => AuthController(repo),
      child: const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: [Locale('en'), Locale('ms')],
        home: LoginPage(),
      ),
    ),
  );

  testWidgets('brand fits at 320 dp while form text stays at 200%', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(t, FakeAuthRepository());
    await t.pumpAndSettle();
    final name = find.text('Bukuresipi');
    final box = t.renderObject<RenderBox>(name);
    expect(box.localToGlobal(Offset.zero).dx, greaterThanOrEqualTo(0));
    expect(
      box.localToGlobal(box.size.bottomRight(Offset.zero)).dx,
      lessThanOrEqualTo(320),
    );
    expect(t.widget<Text>(name).maxLines, 1);
    expect(
      MediaQuery.textScalerOf(t.element(find.byType(TextFormField).first))
          .scale(16),
      32,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('a screen reader names the email and password fields', (t) async {
    final semantics = t.ensureSemantics();
    await pump(t, FakeAuthRepository());
    for (final (i, label) in ['Email', 'Password'].indexed) {
      final node = t.getSemantics(find.byType(EditableText).at(i));
      expect(node.label, label);
      expect(node.flagsCollection.isTextField, isTrue);
    }
    semantics.dispose();
  });

  testWidgets('an empty password asks for one, not "wrong password"', (
    t,
  ) async {
    await pump(t, FakeAuthRepository());
    await t.enterText(find.byType(TextFormField).first, 'a@example.com');
    final button = find.widgetWithText(FilledButton, 'Sign in');
    await t.ensureVisible(button);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(find.text('Wrong email or password.'), findsNothing);
  });

  testWidgets('an invalid email is caught before any request', (t) async {
    final repo = FakeAuthRepository()
      ..loginError = StateError('must not be called');
    await pump(t, repo);
    await t.enterText(find.byType(TextFormField).first, 'not-an-email');
    final button = find.widgetWithText(FilledButton, 'Sign in');
    await t.ensureVisible(button);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testWidgets('wrong password shows the API error in words', (t) async {
    await pump(
      t,
      FakeAuthRepository()
        ..loginError = const ApiException('invalid_credentials', status: 401),
    );
    await t.enterText(find.byType(TextFormField).at(0), 'a@example.com');
    await t.enterText(find.byType(TextFormField).at(1), 'whatever');
    final button = find.widgetWithText(FilledButton, 'Sign in');
    await t.ensureVisible(button);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(find.text('Wrong email or password.'), findsOneWidget);
  });

  testWidgets('a share waiting for sign-in: the page says why they are here', (
    t,
  ) async {
    final l = lookupAppLocalizations(const Locale('en'));
    final auth = AuthController(FakeAuthRepository());
    await auth.restore();
    final intake = ShareIntake(
      FakeIncoming(),
      FakeShares(),
      auth,
      FakeCaptions(),
    );
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: intake),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LoginPage(),
        ),
      ),
    );
    expect(find.text(l.shareWaitingLogin), findsNothing);
    intake.add(const Incoming.text('https://www.tiktok.com/@a/video/1'));
    await t.pump();
    expect(find.text(l.shareWaitingLogin), findsOneWidget);
  });
}
