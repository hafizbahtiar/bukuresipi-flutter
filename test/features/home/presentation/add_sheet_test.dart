import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/receipts_repository.dart';
import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/home/presentation/add_sheet.dart';
import 'package:bukuresipi_flutter/features/shares/presentation/share_intake.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../fakes.dart';
import '../../receipts/receipts_fixtures.dart';
import '../../shares/presentation/share_intake_test.dart'
    show FakeCaptions, FakeIncoming, FakeShares;

/// Each upload waits for the test's answer.
class _Receipts extends FakeReceipts {
  final uploads = <Completer<String>>[];

  @override
  Future<String> upload(String path) {
    uploaded.add(path);
    uploads.add(Completer());
    return uploads.last.future;
  }
}

void main() {
  testWidgets(
    'Paste a link: a sheet with Paste; adding closes it cleanly and sends the link',
    (t) async {
      final shares = FakeShares();
      final auth = AuthController(FakeAuthRepository()..session = true);
      await auth.restore();
      final intake = ShareIntake(FakeIncoming(), shares, auth, FakeCaptions());
      await intake.start();
      const link = 'https://maps.app.goo.gl/VqWrfFt4FTQYNESR8';
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.getData') return {'text': ' $link '};
          return null;
        },
      );
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: intake,
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showAddSheet(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('add-link')));
      await t.pumpAndSettle();
      final add = find.byKey(const ValueKey('add-link-submit'));
      expect(
        t.widget<FilledButton>(add).onPressed,
        isNull,
      ); // nothing to add yet
      await t.tap(find.byKey(const ValueKey('add-link-paste')));
      await t.pumpAndSettle();
      await t.tap(add);
      await t.pumpAndSettle(); // the sheet's closing animation used to hit a disposed field
      expect(t.takeException(), isNull);
      expect(find.byKey(const ValueKey('add-link-field')), findsNothing);
      expect(shares.sent, ['link:$link']);
    },
  );

  testWidgets(
    'Receipt and Meal ask camera or photos in the same sheet (its next step), never a second sheet',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showAddSheet(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      for (final (row, camera) in [
        ('add-meal', 'Snap a meal'),
        ('add-receipt', 'Snap a receipt'),
      ]) {
        await t.tap(find.text('open'));
        await t.pumpAndSettle();
        final sheet = ModalRoute.of(t.element(find.byKey(ValueKey(row))));
        await t.tap(find.byKey(ValueKey(row)));
        await t.pumpAndSettle();
        expect(find.byKey(ValueKey(row)), findsNothing); // the menu has gone
        final tile = find.byKey(const ValueKey('photo-camera'));
        expect(
          find.descendant(of: tile, matching: find.text(camera)),
          findsOneWidget,
        );
        expect(
          ModalRoute.of(t.element(tile)),
          same(sheet),
        ); // the same sheet, not a new one
        expect(
          find.byType(ModalBarrier),
          findsNWidgets(2),
        ); // the app's own + one sheet
        await t.tapAt(const Offset(10, 10)); // close
        await t.pumpAndSettle();
        expect(tile, findsNothing);
      }
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'each step\'s Back returns to the menu in the same sheet; the typed link is kept',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showAddSheet(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      final sheet = ModalRoute.of(
        t.element(find.byKey(const ValueKey('add-meal'))),
      );
      final back = find.byKey(const ValueKey('sheet-back'));
      expect(back, findsNothing); // the menu has none
      for (final (row, title) in [
        ('add-meal', 'Meal'),
        ('add-receipt', 'Receipt'),
        ('add-link', 'Paste a link'),
      ]) {
        await t.tap(find.byKey(ValueKey(row)));
        await t.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
        if (row == 'add-link') {
          await t.enterText(
            find.byKey(const ValueKey('add-link-field')),
            'https://x.y',
          );
        }
        await t.tap(back);
        await t.pumpAndSettle();
        expect(find.byKey(ValueKey(row)), findsOneWidget); // the menu again
        expect(back, findsNothing);
        expect(
          ModalRoute.of(t.element(find.byKey(ValueKey(row)))),
          same(sheet),
        );
      }
      await t.tap(find.byKey(const ValueKey('add-link')));
      await t.pumpAndSettle();
      expect(find.text('https://x.y'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'a receipt says it is being sent; a failure keeps the photo and Try again sends it',
    (t) async {
      final l = lookupAppLocalizations(const Locale('en'));
      final repo = _Receipts();
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/image_picker'),
        (_) async => '/tmp/receipt.jpg',
      );
      await t.pumpWidget(
        Provider<ReceiptsRepository>.value(
          value: repo,
          child: MaterialApp.router(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: GoRouter(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (context, _) => Scaffold(
                    body: TextButton(
                      onPressed: () => showAddSheet(context, step: 'receipt'),
                      child: const Text('open'),
                    ),
                  ),
                ),
                GoRoute(
                  path: '/receipts/:id',
                  builder: (_, s) => Scaffold(
                    body: Text(
                      'receipt page ${s.pathParameters['id']} ${s.extra}',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('photo-gallery')));
      await t.pumpAndSettle();
      expect(find.text(l.receiptSending), findsOneWidget);
      repo.uploads
          .removeAt(0)
          .completeError(const ApiException(ApiException.network));
      await t.pumpAndSettle();
      expect(find.text(l.receiptSending), findsNothing);
      expect(find.text(l.receiptNotSent), findsOneWidget);
      await t.tap(find.text(l.tryAgain));
      await t.pumpAndSettle();
      repo.uploads.removeAt(0).complete('r-1');
      await t.pumpAndSettle();
      expect(repo.uploaded, ['/tmp/receipt.jpg', '/tmp/receipt.jpg']);
      expect(find.text('receipt page r-1 /tmp/receipt.jpg'), findsOneWidget);
      expect(find.text(l.receiptSending), findsNothing);
      // The same photo again: the receipt it already is.
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await t.pumpAndSettle();
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('photo-gallery')));
      await t.pumpAndSettle();
      repo.uploads.last.completeError(
        const ApiException(
          'duplicate_receipt',
          status: 409,
          data: {'existingId': 'r-0'},
        ),
      );
      await t.pumpAndSettle();
      expect(find.text(l.errDuplicateReceipt), findsOneWidget);
      expect(find.text('receipt page r-0 null'), findsOneWidget);
    },
  );
}
