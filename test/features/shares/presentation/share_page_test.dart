import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:bukuresipi_flutter/features/shares/presentation/recent_shares.dart';
import 'package:bukuresipi_flutter/features/push/push_controller.dart';
import 'package:bukuresipi_flutter/core/router/app_router.dart';
import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/shares/domain/share_repository.dart';
import 'package:bukuresipi_flutter/features/shares/presentation/share_intake.dart';
import 'package:bukuresipi_flutter/features/shares/presentation/share_page.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../fakes.dart';
import 'share_intake_test.dart' show FakeCaptions, FakeIncoming, FakeShares;

void main() {
  var left = 0;
  void leave() => left++;

  Future<(ShareIntake, FakeIncoming)> pump(
    WidgetTester t,
    FakeShares shares,
  ) async {
    left = 0;
    final incoming = FakeIncoming();
    final auth = AuthController(FakeAuthRepository()..session = true);
    await auth.restore();
    final intake = ShareIntake(incoming, shares, auth, FakeCaptions());
    await intake.start();
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ShareRepository>.value(value: shares),
          ChangeNotifierProvider.value(value: intake),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ms')],
          home: SharePage(leave: leave),
        ),
      ),
    );
    return (intake, incoming);
  }

  testWidgets(
    'an accepted share says saved, then goes back to the app it came from',
    (t) async {
      final (_, incoming) = await pump(t, FakeShares());
      incoming.controller.add([
        const Incoming.text('https://www.tiktok.com/@a/video/1'),
      ]);
      await t.pump();
      await t.pump();
      expect(
        find.textContaining('Received. Check Saved for the result.'),
        findsOneWidget,
      );
      // The clipping names what was shared, read from the link.
      expect(find.text('Your TikTok post'), findsOneWidget);
      expect(find.text('Taking you back…'), findsOneWidget);
      expect(left, 0);
      await t.pump(const Duration(seconds: 2));
      expect(left, 1);
    },
  );

  testWidgets('a refused share says why', (t) async {
    final (_, incoming) = await pump(
      t,
      FakeShares()..error = const ApiException('story_link', status: 422),
    );
    incoming.controller.add([
      const Incoming.text('https://www.instagram.com/stories/a/1'),
    ]);
    await t.pump();
    await t.pump();
    expect(find.textContaining('Stories disappear'), findsOneWidget);
    expect(find.text('Send a screenshot'), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);
  });

  testWidgets(
    'a share over a half-filled form: sent, then the form is still there',
    (t) async {
      final shares = FakeShares();
      final incoming = FakeIncoming();
      final auth = AuthController(FakeAuthRepository()..session = true);
      await auth.restore();
      final intake = ShareIntake(incoming, shares, auth, FakeCaptions());
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: TextField()),
                ),
              ),
              child: const Text('open'),
            ),
          ),
          GoRoute(path: '/share', builder: (_, _) => const SharePage()),
        ],
      );
      intake.onShow = () => openOver(router, '/share');
      await intake.start();
      final calls = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('bukuresipi/device'),
        (call) async {
          calls.add(call.method);
          return true;
        },
      );
      await t.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: intake),
            ChangeNotifierProvider(
              create: (_) => RecentShares(shares, onFinished: () async {}),
            ),
            Provider<PushController?>.value(value: null),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'my long recipe');
      incoming.controller.add([
        const Incoming.text('https://www.tiktok.com/@a/video/1'),
      ]);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(SharePage), findsOneWidget); // shown twice, one page
      await t.pumpAndSettle();
      expect(shares.sent, hasLength(1));
      expect(find.byType(SharePage), findsNothing);
      expect(find.text('my long recipe'), findsOneWidget);
      expect(calls, ['background']); // not closed: the form lives on
    },
  );
}
