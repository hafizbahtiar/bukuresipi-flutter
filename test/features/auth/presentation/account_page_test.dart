import 'dart:convert';

import 'package:extended_image/extended_image.dart';

import 'dart:async';

import 'package:bukuresipi_flutter/core/settings/locale_controller.dart';
import 'package:bukuresipi_flutter/core/settings/theme_controller.dart';
import 'package:bukuresipi_flutter/core/theme/app_theme.dart';
import 'package:bukuresipi_flutter/features/auth/domain/user.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/pages/account_page.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/pages/settings_page.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../fakes.dart';

void main() {
  late LocaleController locale;
  late ThemeController theme;
  late FakeAuthRepository repo;

  Future<void> pump(
    WidgetTester t, [
    Widget page = const AccountPage(),
    User user = testUser,
  ]) async {
    SharedPreferences.setMockInitialValues({});
    locale = LocaleController(await SharedPreferences.getInstance());
    theme = ThemeController(await SharedPreferences.getInstance());
    repo = FakeAuthRepository()
      ..session = true
      ..meResult = user;
    final auth = AuthController(repo);
    await auth.restore();
    // A tall phone: the whole page (Name, Family rows included) without scrolling.
    t.view.physicalSize = const Size(1080, 2800);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: locale),
          ChangeNotifierProvider.value(value: theme),
        ],
        child: MaterialApp(
          theme: AppTheme.light(), // its full-width FilledButton is what a sheet's Row must fit
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ms')],
          home: page,
        ),
      ),
    );
  }

  testWidgets(
    'the account page: who, email not confirmed yet (resend); sign out and the rest are in Settings',
    (t) async {
      await pump(t);
      expect(find.text('Ali'), findsOneWidget);
      expect(find.byKey(const ValueKey('account-saved')), findsOneWidget);
      expect(find.byKey(const ValueKey('account-shopping')), findsOneWidget);
      expect(
        t.getTopLeft(find.byKey(const ValueKey('account-settings'))).dy,
        lessThan(t.getTopLeft(find.byKey(const ValueKey('account-avatar'))).dy),
      );
      expect(find.text('a@example.com'), findsOneWidget);
      // Not confirmed: a small "Verify" chip beside the email; tapping it sends the link again.
      expect(find.text('Verify'), findsOneWidget);
      await t.tap(find.text('Verify'));
      await t.pump();
      expect(repo.resends, 1);
      expect(
        find.text('Send confirmation email again'),
        findsNothing,
      ); // no separate row any more
      expect(find.text('Sign out'), findsNothing); // in Settings now
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('account-avatar')),
          matching: find.byType(CircleAvatar),
        ),
        findsOneWidget,
      ); // the picture, or the initial (the icon tiles are CircleAvatars too)
      // Settings (language, email, password, devices, about) has its own page now.
      expect(find.byKey(const ValueKey('account-settings')), findsOneWidget);
      expect(find.text('EN'), findsNothing);
      expect(find.text('Signed-in devices'), findsNothing);
      // Everyone has Usage (their own limits).
      expect(find.byKey(const ValueKey('account-usage')), findsOneWidget);
    },
  );

  testWidgets('settings: language switch', (t) async {
    await pump(t, const SettingsPage());
    expect(find.byType(SegmentedButton<String>), findsNothing);
    await t.tap(find.text('EN'));
    await t.pump();
    expect(locale.lang, 'en');
    await t.tap(find.text('BM'));
    await t.pump();
    expect(locale.lang, 'ms');
  });

  testWidgets('settings: appearance follows the phone until a choice is made', (
    t,
  ) async {
    await pump(t, const SettingsPage());
    expect(find.text('Appearance'), findsOneWidget);
    expect(theme.mode, ThemeMode.light); // nothing chosen yet: light
    await t.tap(find.byTooltip('Dark'));
    await t.pump();
    expect(theme.mode, ThemeMode.dark);
    // Saved on the phone: a fresh controller reads it back.
    expect(
      ThemeController(await SharedPreferences.getInstance()).mode,
      ThemeMode.dark,
    );
    await t.tap(find.byTooltip('Match phone'));
    await t.pump();
    expect(theme.mode, ThemeMode.system);
  });

  testWidgets('the name opens in a sheet that saves it', (t) async {
    await pump(t);
    await t.tap(find.byKey(const ValueKey('account-edit-name')));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull); // Save beside Cancel lays out
    final rule = find.textContaining('never your email');
    expect(
      t.widget<Text>(rule).maxLines,
      greaterThan(1),
    ); // the name's rule wraps
    await t.enterText(find.byType(TextField), 'Siti');
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await t.pumpAndSettle();
    expect(repo.names, ['Siti']);
  });

  testWidgets('sign out (in Settings) asks first', (t) async {
    await pump(t, const SettingsPage());
    await t.scrollUntilVisible(find.text('Sign out'), 200);
    await t.tap(find.text('Sign out'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(repo.clears, 0);
    await t.tap(find.text('Sign out'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await t.pumpAndSettle();
    expect(repo.clears, 1);
  });

  testWidgets('settings links to About and the credits', (t) async {
    await pump(t, const SettingsPage());
    expect(find.text('About'), findsOneWidget);
    expect(find.text('Credits'), findsOneWidget);
  });

  testWidgets('a long email is cut with … and the chip stays on screen', (
    t,
  ) async {
    const address = 'a.very.long.email.address.for.small.phones@example.com';
    await pump(
      t,
      const AccountPage(),
      const User(
        id: 'u-1',
        email: address,
        name: 'Ali',
        role: 'user',
        lang: 'ms',
        emailVerified: false,
      ),
    );
    t.view.physicalSize = const Size(
      480,
      2800,
    ); // 240 dp: too narrow for the whole email
    await t.pump();
    final email = t.widget<Text>(find.text(address));
    expect((email.maxLines, email.overflow), (1, TextOverflow.ellipsis));
    expect(t.takeException(), isNull); // no overflow stripe
    expect(t.getRect(find.text('Verify')).right, lessThanOrEqualTo(240));
    final p = TextPainter(
      text: TextSpan(text: email.data, style: email.style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: t.getSize(find.text(address)).width);
    expect(
      p.didExceedMaxLines,
      isTrue,
    ); // it really is cut, not just allowed to be
  });

  testWidgets(
    'the picture: none = straight to camera or photos; one = it opens, with Change and Remove under it',
    (t) async {
      await pump(t);
      expect(find.text('A'), findsOneWidget); // Ali's initial
      await t.tap(find.byKey(const ValueKey('account-avatar')));
      await t.pumpAndSettle();
      expect(find.text('Take photo'), findsOneWidget);
      expect(find.text('From photos'), findsOneWidget);
      await t.tapAt(const Offset(10, 10)); // close the sheet
      await t.pumpAndSettle();

      repo.meResult = User(
        id: testUser.id,
        email: testUser.email,
        name: testUser.name,
        role: testUser.role,
        lang: testUser.lang,
        emailVerified: false,
        avatar: 'av-1',
      );
      unawaited(
        t.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
      ); // completes only as frames are pumped
      await t.pumpAndSettle();
      // The photo is decoded before it flies (a real decode: needs real time in a test).
      Future<void> openPhoto() async {
        await t.tap(find.byKey(const ValueKey('account-avatar')));
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await t.pumpAndSettle();
      }

      // A tap opens the photo itself (pinch to zoom).
      repo.avatarBytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
      );
      await openPhoto();
      expect(find.byKey(const ValueKey('photo-viewer')), findsOneWidget);
      // In a dialog: a swipe down is the photo's slide-out; ✕ closes it.
      expect(find.byType(ExtendedImageSlidePage), findsOneWidget);
      expect(find.text('Change'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('photo-close')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('photo-viewer')), findsNothing);

      // Remove asks first; Cancel keeps the picture, Remove deletes it.
      await openPhoto();
      await t.tap(find.text('Remove'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('photo-viewer')), findsNothing);
      expect(
        find.textContaining('Remove your profile picture?'),
        findsOneWidget,
      );
      await t.tap(find.byKey(const ValueKey('dialog-cancel')));
      await t.pumpAndSettle();
      expect(repo.avatarsRemoved, 0);
      await openPhoto();
      await t.tap(find.text('Remove'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('dialog-confirm')));
      await t.pumpAndSettle();
      expect(repo.avatarsRemoved, 1);
    },
  );
}
