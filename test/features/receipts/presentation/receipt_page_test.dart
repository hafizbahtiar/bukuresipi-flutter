import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/features/auth/presentation/auth_controller.dart';
import 'package:bukuresipi_flutter/features/places/presentation/places_controller.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/einvoice_link.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/einvoice_details.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/receipt.dart';
import 'package:bukuresipi_flutter/features/receipts/domain/receipts_repository.dart';
import 'package:bukuresipi_flutter/features/receipts/presentation/pages/receipt_page.dart';
import 'package:bukuresipi_flutter/features/receipts/presentation/widgets/split_bill.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:extended_image/extended_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../fakes.dart';
import '../../places/places_fixtures.dart';
import '../receipts_fixtures.dart';

/// The second get answers only when told: a slow poll.
class _SlowPoll extends FakeReceipts {
  final late_ = Completer<Receipt>();

  @override
  Future<Receipt> get(String id) =>
      gets++ == 0 ? Future.value(receipt(caloriesPending: true)) : late_.future;
}

/// A 1x1 PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

void main() {
  Future<void> pump(
    WidgetTester t,
    FakeReceipts repo, {
    Future<void> Function(String text, Rect? origin)? share,
    EinvoiceDetailsStore? details,
    AuthController? auth,
    String? photo,
  }) async {
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ReceiptsRepository>.value(value: repo),
          Provider<EinvoiceDetailsStore?>.value(value: details),
          ChangeNotifierProvider<AuthController?>.value(value: auth),
          ChangeNotifierProvider(create: (_) => PlacesController(FakePlaces())),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ms')],
          home: ReceiptPage(
            key: UniqueKey(),
            id: 'r-1',
            photo: photo,
            poll: const Duration(milliseconds: 10),
            share: share,
          ),
        ),
      ),
    );
    await t.pump();
  }

  testWidgets(
    'calories still pending: checked for ~5 minutes, then left for the next open',
    (t) async {
      final repo = FakeReceipts()
        ..answers = [receipt(status: 'saved', caloriesPending: true)];
      await pump(t, repo);
      // 20 polls at 10 ms, then 16 at 50 ms (the test's [poll]), then none.
      for (var i = 0; i < 60; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(repo.gets, 37);
      await t.pump(const Duration(seconds: 10));
      expect(repo.gets, 37);
    },
  );

  testWidgets('a poll asked for before Save cannot bring the form back', (
    t,
  ) async {
    final repo = _SlowPoll();
    await pump(t, repo);
    await t.pump(const Duration(milliseconds: 20)); // a poll is out
    await t.tap(find.text('Save'));
    await t.pump();
    expect(find.text('Save'), findsNothing);
    repo.late_.complete(receipt()); // read before the save
    await t.pump();
    await t.pump();
    expect(repo.gets, 2);
    expect(find.text('Save'), findsNothing);
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('a saved receipt: Edit corrects its total; Cancel does not', (
    t,
  ) async {
    final repo = FakeReceipts()
      ..answers = [
        receipt(status: 'saved', gaps: ['totals_mismatch']),
      ];
    Future<void> edit() async {
      await t.tap(find.byKey(const ValueKey('more-menu')));
      await t.pumpAndSettle();
      await t.tap(find.text('Edit'));
      await t.pumpAndSettle();
    }

    await pump(t, repo);
    await edit();
    expect(find.widgetWithText(TextField, '41.15'), findsOneWidget);
    expect(find.text('Split bill'), findsNothing);
    expect(find.byKey(const ValueKey('check-totals_mismatch')), findsNothing);
    await t.enterText(find.byKey(const ValueKey('receipt-total')), '99');
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(find.text('RM 41.15'), findsOneWidget);
    expect(repo.corrected, isEmpty);

    await edit();
    expect(find.widgetWithText(TextField, '41.15'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('receipt-total')), '40.50');
    await t.pump();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(repo.corrected.single, (
      id: 'r-1',
      totalSen: 4050,
      visitedAt: DateTime(2026, 11, 8, 20, 41),
      branchId: null,
    ));
    expect(repo.confirmed, isEmpty);
    expect(find.text('RM 40.50'), findsOneWidget);

    // The same visit as another one: said, the form stays, no rescan offer.
    repo.duplicateOf = 'r-2';
    await edit();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('receipt-total')), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Update'), findsNothing);
  });

  testWidgets('a saved receipt can be deleted', (t) async {
    final repo = FakeReceipts()..answers = [receipt(status: 'saved')];
    final router = GoRouter(
      initialLocation: '/receipts/r-1',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('list')),
          routes: [
            GoRoute(
              path: 'receipts/:id',
              builder: (_, _) => const ReceiptPage(id: 'r-1'),
            ),
          ],
        ),
      ],
    );
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ReceiptsRepository>.value(value: repo),
          Provider<EinvoiceDetailsStore?>.value(value: null),
          ChangeNotifierProvider<AuthController?>.value(value: null),
          ChangeNotifierProvider(create: (_) => PlacesController(FakePlaces())),
        ],
        child: MaterialApp.router(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('more-menu')));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    expect(
      find.text('Delete this receipt? Its spending and calories go too.'),
      findsOneWidget,
    );
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    expect(repo.removed, ['r-1']);
    expect(find.text('list'), findsOneWidget);
  });

  testWidgets('waits while reading, then the user checks the total and saves', (
    t,
  ) async {
    final repo = FakeReceipts()
      ..answers = [
        receipt(status: 'reading'),
        receipt(gaps: ['totals_mismatch']),
      ];
    await pump(t, repo);
    expect(find.text('Reading the receipt…'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 20));
    await t.pump();
    // The read is shown for checking; the unsure total is marked.
    expect(find.text('Port Lepak Sentul'), findsOneWidget);
    expect(find.byKey(const ValueKey('check-totals_mismatch')), findsOneWidget);
    expect(find.widgetWithText(TextField, '41.15'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('receipt-total')), '40.50');
    await t.tap(find.text('Save'));
    await t.pump();
    expect(repo.confirmed.single.totalSen, 4050);
    expect(repo.confirmed.single.branchId, isNull); // the read's own place
    expect(
      find.text('Saved. The photo is deleted; the numbers stay.'),
      findsOneWidget,
    );
    // No items or charges read: how to add them.
    expect(find.byKey(const ValueKey('receipt-rescan-hint')), findsOneWidget);
  });

  testWidgets('a date read in the future can still be corrected', (t) async {
    await pump(
      t,
      FakeReceipts()
        ..answers = [
          receipt(visitedAt: DateTime.now().add(const Duration(days: 400))),
        ],
    );
    await t.tap(find.byIcon(Icons.edit_calendar_outlined));
    await t.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a line is one 48 px tick, read out with its dish', (t) async {
    final semantics = t.ensureSemantics();
    final repo = FakeReceipts()
      ..answers = [
        receipt(
          items: const [
            (
              name: 'ROTI CANAI',
              printedName: null,
              quantity: 1,
              amountSen: 815,
              kcal: null,
              kcalSource: null,
              eaten: 0,
            ),
          ],
        ),
      ];
    await pump(t, repo);
    final line = find.text('ROTI CANAI');
    await Scrollable.ensureVisible(t.element(line), alignment: 0.5);
    await t.pump();
    final node = t.getSemantics(line);
    expect(node.label, contains('ROTI CANAI'));
    expect(
      node,
      isSemantics(hasCheckedState: true, isChecked: false, hasTapAction: true),
    );
    expect(node.rect.height, greaterThanOrEqualTo(48));
    await t.tap(line); // the whole line, not only the box
    await t.pump();
    expect(repo.eaten.single.eaten, 1);
    semantics.dispose();
  });

  testWidgets('reading with the photo shows it being scanned', (t) async {
    final png = _png;
    final repo = FakeReceipts()
      ..photo = png
      ..answers = [receipt(status: 'reading'), receipt()];
    await pump(t, repo);
    await t.pump();
    expect(find.byKey(const ValueKey('receipt-scan')), findsOneWidget);
    expect(find.text('Reading the receipt…'), findsOneWidget);
    final image = t.widget<Image>(
      find.descendant(
        of: find.byKey(const ValueKey('receipt-scan')),
        matching: find.byType(Image),
      ),
    );
    final resize = image.image as ResizeImage;
    expect(resize.policy, ResizeImagePolicy.fit);
    expect(resize.width, inInclusiveRange(1, 1280));
    expect(resize.height, 2048);
    expect(image.gaplessPlayback, isTrue); // a resize keeps the old frame
    expect((resize.imageProvider as MemoryImage).bytes, same(png));
    await t.pump(const Duration(milliseconds: 20));
    await t.pump();
    expect(find.byKey(const ValueKey('receipt-scan')), findsNothing);
    expect(find.text('Port Lepak Sentul'), findsOneWidget);
  });

  testWidgets(
    'receipt preview uses a bounded decode and zoom uses the original once',
    (t) async {
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
      );
      final repo = FakeReceipts()
        ..photo = png
        ..answers = [receipt()];
      await pump(t, repo);
      await t.pumpAndSettle();
      final photo = find.byKey(const ValueKey('receipt-photo'));
      await t.ensureVisible(photo);
      final image = t.widget<Image>(
        find.descendant(of: photo, matching: find.byType(Image)),
      );
      expect(image.image, isA<ResizeImage>());
      expect(image.gaplessPlayback, isTrue);
      final context = t.element(photo);
      await t.runAsync(
        () => precacheImage(ExtendedMemoryImageProvider(png), context),
      );
      await t.tap(photo);
      await t.pump();
      await t.pump(const Duration(milliseconds: 180));
      expect(
        find.byWidgetPredicate(
          (w) => w is Image && w.image == ExtendedMemoryImageProvider(png),
        ),
        findsWidgets,
      );
      await t.pumpAndSettle();
      final viewer = t.widget<ExtendedImage>(
        find.byKey(const ValueKey('photo-viewer')),
      );
      expect(viewer.image, ExtendedMemoryImageProvider(png));
      expect(viewer.mode, ExtendedImageMode.gesture);
      await t.tap(find.byKey(const ValueKey('photo-close')));
      await t.pumpAndSettle();
      expect(photo, findsOneWidget);
    },
  );

  testWidgets('the printed lines show while checking and after saving', (
    t,
  ) async {
    final repo = FakeReceipts()
      ..answers = [
        receipt(
          items: [
            (
              name: 'Nasi Lemak Ayam',
              printedName: null,
              quantity: 2,
              amountSen: 2580,
              kcal: null,
              kcalSource: null,
              eaten: 0,
            ),
            (
              name: 'Teh Ais',
              printedName: null,
              quantity: null,
              amountSen: 350,
              kcal: null,
              kcalSource: null,
              eaten: 0,
            ),
            (
              name: 'Diskaun',
              printedName: null,
              quantity: 1,
              amountSen: -200,
              kcal: null,
              kcalSource: null,
              eaten: 0,
            ),
          ],
          charges: [
            (kind: 'subtotal', name: null, amountSen: 2730),
            (kind: 'service', name: null, amountSen: 273),
            (kind: 'tax', name: null, amountSen: 164),
            (kind: 'other', name: 'Takeaway Charge', amountSen: 100),
            (kind: 'rounding', name: null, amountSen: -2),
          ],
        ),
      ];
    await pump(t, repo);
    await t.pump();
    await t.scrollUntilVisible(find.text('Items'), 150, scrollable: _vertical);
    await t.pump();
    expect(find.text('Items'), findsOneWidget);
    expect(find.text('2 ×'), findsOneWidget);
    expect(find.text('Nasi Lemak Ayam'), findsOneWidget);
    expect(find.text('RM 25.80'), findsOneWidget);
    expect(find.text('-RM 2.00'), findsOneWidget);
    for (final s in [
      'Subtotal',
      'Service charge',
      'SST',
      'Takeaway Charge',
      'Rounding',
      '-RM 0.02',
    ]) {
      expect(find.text(s), findsOneWidget);
    }
    final save = find.text('Save');
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pump();
    expect(find.byKey(const ValueKey('receipt-items')), findsOneWidget);
    expect(find.text('Teh Ais'), findsOneWidget);
  });

  testWidgets(
    'a rescan of a saved receipt: Save offers Update, which opens the saved one',
    (t) async {
      final repo = FakeReceipts()..duplicateOf = 'r-0';
      final router = GoRouter(
        initialLocation: '/receipts/r-1',
        routes: [
          GoRoute(
            path: '/receipts/:id',
            builder: (_, s) => ReceiptPage(
              id: s.pathParameters['id']!,
              poll: const Duration(milliseconds: 10),
            ),
          ),
        ],
      );
      await t.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ReceiptsRepository>.value(value: repo),
            ChangeNotifierProvider(
              create: (_) => PlacesController(FakePlaces()),
            ),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            locale: const Locale('en'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            supportedLocales: const [Locale('en'), Locale('ms')],
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(find.text('Already saved'), findsOneWidget);
      expect(repo.confirmed, isEmpty);
      await t.tap(find.text('Update'));
      await t.pumpAndSettle();
      expect(repo.confirmed.single.id, 'r-1');
      expect(find.text('Receipt updated'), findsOneWidget);
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        '/receipts/r-0',
      );
    },
  );

  testWidgets('no place found: Save waits until the user picks one', (t) async {
    final repo = FakeReceipts()
      ..answers = [
        receipt(place: null, gaps: ['shop']),
      ];
    await pump(t, repo);
    final save = find.widgetWithText(FilledButton, 'Save');
    expect(t.widget<FilledButton>(save).onPressed, isNull);
    expect(find.text('Choose or type the place'), findsOneWidget);
  });

  testWidgets(
    'the read shows while its place is still looked for, then the place fills in',
    (t) async {
      final repo = FakeReceipts()
        ..answers = [receipt(place: null, placePending: true), receipt()];
      await pump(t, repo);
      expect(find.text('Finding the place…'), findsOneWidget);
      expect(find.widgetWithText(TextField, '41.15'), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('receipt-total')), '40.50');
      await t.pump(const Duration(milliseconds: 20));
      await t.pump();
      expect(find.text('Port Lepak Sentul'), findsOneWidget);
      // What the user typed meanwhile stays.
      expect(find.widgetWithText(TextField, '40.50'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 50));
      expect(repo.gets, 2); // found: no more polls
    },
  );

  testWidgets(
    'no place and none saved: the shop name read, or one typed, is looked for',
    (t) async {
      final none = receipt(place: null, gaps: ['shop']);
      final repo = FakeReceipts()
        ..answers = [none, receipt(place: null, placePending: true), none];
      await pump(t, repo);
      await t.tap(find.text('Choose or type the place'));
      await t.pumpAndSettle();
      await t.tap(find.text('Use “Port Lepak Sentul”'));
      await t.pumpAndSettle();
      expect(repo.placeNames, ['Port Lepak Sentul']);
      repo.answers = [receipt()];
      await t.tap(find.text('Choose or type the place'));
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const ValueKey('picker-search')),
        'Kopi Kita',
      );
      await t.pump();
      await t.tap(find.byKey(const ValueKey('picker-custom')));
      await t.pumpAndSettle();
      expect(repo.placeNames.last, 'Kopi Kita');
      final save = find.widgetWithText(FilledButton, 'Save');
      expect(t.widget<FilledButton>(save).onPressed, isNotNull);
    },
  );

  testWidgets('a failed read offers another photo', (t) async {
    final repo = FakeReceipts()..answers = [receipt(status: 'failed')];
    await pump(t, repo);
    await t.tap(find.text('Take another photo'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('photo-gallery')), findsOneWidget);
  });

  testWidgets(
    'the photo just taken is shown from the phone; gone = downloaded',
    (t) async {
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/r.png')..writeAsBytesSync(_png);
      for (final (path, downloads) in [(file.path, 0), ('${dir.path}/x', 1)]) {
        final repo = FakeReceipts()..photo = _png;
        await pump(t, repo, photo: path);
        // Real file reads: a few turns of the real event loop.
        for (var i = 0; i < 10; i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await t.pump();
        }
        expect(repo.images, downloads);
        expect(find.byType(Image), findsWidgets);
      }
    },
  );

  testWidgets('a bad amount says so and blocks Save', (t) async {
    final repo = FakeReceipts();
    await pump(t, repo);
    await t.enterText(find.byKey(const ValueKey('receipt-total')), '4x');
    await t.pump();
    expect(find.text('Write an amount, like 41.15'), findsOneWidget);
    expect(
      t
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('an unreadable receipt says how to retake it', (t) async {
    await pump(t, FakeReceipts()..answers = [receipt(status: 'failed')]);
    expect(find.textContaining("couldn't read this receipt"), findsOneWidget);
  });

  ReceiptItem line(double? quantity, {int? kcal, double eaten = 0}) => (
    name: 'Nasi Lemak',
    printedName: null,
    quantity: quantity,
    amountSen: 800,
    kcal: kcal,
    kcalSource: kcal == null ? null : 'ai',
    eaten: eaten,
  );

  testWidgets('ticking a line sends it and shows what was eaten', (t) async {
    final repo = FakeReceipts()
      ..answers = [
        receipt(status: 'saved', items: [line(null, kcal: 640)]),
        receipt(
          status: 'saved',
          items: [line(null, kcal: 640, eaten: 1)],
          eatenKcal: 640,
          hasEstimate: true,
        ),
      ];
    await pump(t, repo);
    expect(find.text('640 kcal · AI estimate'), findsOneWidget);
    expect(
      find.text('Tick what you ate to count its calories.'),
      findsOneWidget,
    );
    await t.ensureVisible(find.byKey(const ValueKey('eaten-0')));
    await t.tap(find.byType(Checkbox));
    await t.pump();
    expect(repo.eaten.single, (id: 'r-1', position: 0, eaten: 1.0));
    expect(find.text('You ate: 640 kcal'), findsOneWidget);
    expect(find.text('AI estimate'), findsOneWidget); // the chip
  });

  testWidgets(
    'e-invoice: its last day with the reminder note; "I\'ve requested it" stops the reminder, "Not yet" undoes it',
    (t) async {
      final link = (
        url: 'https://einvoice.example.com/r/1',
        until: DateTime(2099, 11, 27),
        done: false,
      );
      final repo = FakeReceipts()
        ..answers = [
          receipt(status: 'saved', einvoice: link),
          receipt(
            status: 'saved',
            einvoice: (url: link.url, until: link.until, done: true),
          ),
          receipt(status: 'saved', einvoice: link),
        ];
      await pump(t, repo);
      await t.ensureVisible(find.byKey(const ValueKey('receipt-einvoice')));
      expect(
        find.textContaining("We'll remind you the day before."),
        findsOneWidget,
      );
      await t.tap(find.byKey(const ValueKey('einvoice-done')));
      await t.pumpAndSettle();
      expect(repo.einvoiceDone, [('r-1', true)]);
      expect(find.text("You've requested it. No reminder."), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('einvoice-done')));
      await t.pumpAndSettle();
      expect(repo.einvoiceDone.last, ('r-1', false));

      // Past its last day, or no deadline printed: said so, still openable.
      repo
        ..gets = 0
        ..answers = [
          receipt(
            status: 'saved',
            einvoice: (url: link.url, until: DateTime(2020), done: false),
          ),
        ];
      await pump(t, repo);
      expect(
        find.textContaining('The request period ended on'),
        findsOneWidget,
      );
      repo
        ..gets = 0
        ..answers = [
          receipt(
            status: 'saved',
            einvoice: (url: link.url, until: null, done: false),
          ),
        ];
      await pump(t, repo);
      expect(
        find.text("No deadline is printed, so there's no reminder."),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('einvoice-open')), findsOneWidget);
      repo
        ..gets = 0
        ..answers = [receipt(status: 'saved')];
      await pump(t, repo);
      expect(find.byKey(const ValueKey('receipt-einvoice')), findsNothing);
    },
  );

  testWidgets(
    'e-invoice details: copy buttons from the phone\'s saved details; none = a link to save them',
    (t) async {
      final auth = AuthController(FakeAuthRepository()..session = true);
      await auth.restore();
      final store = FakeEinvoiceDetails();
      final link = (
        url: 'https://e.example.com/1',
        until: DateTime(2099),
        done: false,
      );
      final repo = FakeReceipts()
        ..answers = [receipt(status: 'saved', einvoice: link)];
      await pump(t, repo, details: store, auth: auth);
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('einvoice-details-add')),
        findsOneWidget,
      );

      store.saved[testUser.id] = const EinvoiceDetails(
        tin: 'IG12345678090',
        email: 'a@b.my',
      );
      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      repo.gets = 0;
      await pump(t, repo, details: store, auth: auth);
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('einvoice-copy-name')),
        findsNothing,
      ); // blank = no button
      await t.ensureVisible(find.byKey(const ValueKey('einvoice-copy-tin')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('einvoice-copy-tin')));
      await t.pump();
      expect(copied, 'IG12345678090');
      expect(find.text('TIN copied'), findsOneWidget);
    },
  );

  testWidgets(
    'back from the shop\'s e-invoice page: asked once; "Yes" marks it requested',
    (t) async {
      final link = (
        url: 'https://e.example.com/1',
        until: DateTime(2099),
        done: false,
      );
      final repo = FakeReceipts()
        ..answers = [receipt(status: 'saved', einvoice: link)];
      await pump(t, repo);
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const ValueKey('einvoice-open')));
      await t.tap(find.byKey(const ValueKey('einvoice-open')));
      await t.pumpAndSettle();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.text('Did you request your e-invoice?'), findsOneWidget);
      await t.tap(find.text('Yes, requested'));
      await t.pumpAndSettle();
      expect(repo.einvoiceDone, [('r-1', true)]);

      // Only after Request: a plain return to the app asks nothing.
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.text('Did you request your e-invoice?'), findsNothing);
    },
  );

  testWidgets('no e-invoice link: "Scan the e-invoice QR" is offered', (
    t,
  ) async {
    await pump(t, FakeReceipts()..answers = [receipt(status: 'saved')]);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('einvoice-scan')), findsOneWidget);
  });

  testWidgets(
    'offers an e-invoice, QR missed: its last day and Google\'s scanner',
    (t) async {
      final repo = FakeReceipts()
        ..answers = [
          receipt(status: 'saved', einvoiceBy: DateTime(2099, 11, 30)),
          receipt(
            status: 'saved',
            einvoice: (
              url: 'https://pos.example.com/r/1',
              until: DateTime(2099, 11, 30),
              done: false,
            ),
          ),
        ]
        ..liveScan = EinvoiceScan.saved;
      await pump(t, repo);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('receipt-einvoice-by')), findsOneWidget);
      expect(find.textContaining('Scan its QR'), findsOneWidget);

      await t.ensureVisible(find.byKey(const ValueKey('einvoice-scan')));
      await t.tap(find.byKey(const ValueKey('einvoice-scan')));
      await t.pumpAndSettle();
      expect(repo.liveScans, 1);
      expect(repo.qrPhotos, isEmpty);
      expect(find.text('Opens pos.example.com'), findsOneWidget);
    },
  );

  testWidgets(
    'a scanned QR that is no link says so; closing the scanner says nothing',
    (t) async {
      final repo = FakeReceipts()
        ..answers = [receipt(status: 'saved')]
        ..liveScan = EinvoiceScan.notALink;
      await pump(t, repo);
      await t.pumpAndSettle();
      final scan = find.byKey(const ValueKey('einvoice-scan'));
      await t.ensureVisible(scan);
      await t.tap(scan);
      await t.pump();
      expect(find.textContaining("isn't a web link"), findsOneWidget);
      await t.pumpAndSettle(); // shown
      await t.pump(const Duration(seconds: 5)); // the message times out
      await t.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);

      repo.liveScan = EinvoiceScan.closed;
      await t.tap(scan);
      await t.pump();
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  testWidgets('a double tap on Scan opens one scanner', (t) async {
    final gate = Completer<void>();
    final repo = FakeReceipts()
      ..answers = [receipt(status: 'saved')]
      ..scanOpen = gate;
    await pump(t, repo);
    await t.pumpAndSettle();
    final scan = find.byKey(const ValueKey('einvoice-scan'));
    await t.ensureVisible(scan);
    await t.tap(scan);
    await t.tap(scan);
    await t.pump();
    expect(repo.liveScans, 1);
    gate.complete();
    await t.pumpAndSettle();
    await t.tap(scan);
    await t.pump();
    expect(repo.liveScans, 2);
  });

  testWidgets(
    'a moment offline while reading: the page stays and keeps looking',
    (t) async {
      final repo = FakeReceipts()
        ..answers = [receipt(status: 'reading'), receipt(gaps: const [])];
      await pump(t, repo);
      expect(find.text('Reading the receipt…'), findsOneWidget);
      repo.failNextGet = const ApiException(ApiException.network);
      await t.pump(const Duration(milliseconds: 40));
      await t.pump();
      expect(find.text('Port Lepak Sentul'), findsOneWidget);
    },
  );

  testWidgets('an http link asks first; Cancel stays on the receipt', (
    t,
  ) async {
    final repo = FakeReceipts()
      ..answers = [
        receipt(
          status: 'saved',
          einvoice: (
            url: 'http://pos.example.com/r/1',
            until: null,
            done: false,
          ),
        ),
      ];
    await pump(t, repo);
    await t.pumpAndSettle();
    final open = find.byKey(const ValueKey('einvoice-open'));
    await t.ensureVisible(open);
    await t.tap(open);
    await t.pumpAndSettle();
    expect(find.text('Check this link'), findsOneWidget);
    expect(
      find.textContaining('pos.example.com is not a secure link'),
      findsOneWidget,
    );
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(find.text('Check this link'), findsNothing);
    expect(open, findsOneWidget);
  });

  testWidgets('a line of 3 counts up to 3, no further', (t) async {
    final repo = FakeReceipts()
      ..answers = [
        receipt(status: 'saved', items: [line(3, eaten: 3)]),
      ];
    await pump(t, repo);
    await t.ensureVisible(find.byKey(const ValueKey('eaten-0')));
    expect(
      t
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.add))
          .onPressed,
      isNull,
    );
    await t.tap(find.widgetWithIcon(IconButton, Icons.remove));
    await t.pump();
    expect(repo.eaten.single.eaten, 2);
  });

  testWidgets('a part-eaten line of 3: its checkbox ticks all 3', (t) async {
    final repo = FakeReceipts()
      ..answers = [
        receipt(status: 'saved', items: [line(3, eaten: 1)]),
      ];
    await pump(t, repo);
    await t.ensureVisible(find.byKey(const ValueKey('eaten-0')));
    expect(t.widget<Checkbox>(find.byType(Checkbox)).value, isNull);
    await t.tap(find.byType(Checkbox));
    await t.pump();
    expect(repo.eaten.single.eaten, 3);
  });

  testWidgets('counting calories polls until the server is done', (t) async {
    final repo = FakeReceipts()
      ..answers = [
        receipt(status: 'saved', items: [line(1)], caloriesPending: true),
        receipt(status: 'saved', items: [line(1, kcal: 200)]),
      ];
    await pump(t, repo);
    expect(find.text('Counting calories…'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 20));
    await t.pump();
    expect(find.text('Counting calories…'), findsNothing);
    expect(find.text('200 kcal · AI estimate'), findsOneWidget);
  });

  testWidgets('a receipt that is not from a restaurant says so', (t) async {
    final repo = FakeReceipts()
      ..answers = [receipt(status: 'failed', reason: 'not_restaurant')];
    await pump(t, repo);
    expect(find.textContaining('Not a restaurant receipt'), findsOneWidget);
  });

  testWidgets(
    'a read receipt has Receipt | Split bill; a reading one does not',
    (t) async {
      await pump(t, FakeReceipts()..answers = [receipt(status: 'saved')]);
      expect(find.text('Split bill'), findsOneWidget);
      await pump(t, FakeReceipts()..answers = [receipt(status: 'reading')]);
      expect(find.text('Split bill'), findsNothing);
      await pump(t, FakeReceipts()..answers = [receipt(status: 'failed')]);
      expect(find.text('Split bill'), findsNothing);
    },
  );

  testWidgets(
    'split: Me first, add Ali, assign a line and share the exact text',
    (t) async {
      final repo = FakeReceipts()
        ..answers = [
          receipt(
            status: 'saved',
            items: [
              (
                name: 'Nasi Lemak',
                printedName: null,
                quantity: 1,
                amountSen: 1840,
                kcal: null,
                kcalSource: null,
                eaten: 1,
              ),
              (
                name: 'Teh Ais',
                printedName: null,
                quantity: 1,
                amountSen: 2275,
                kcal: null,
                kcalSource: null,
                eaten: 1,
              ),
            ],
          ),
        ]
        ..splitAnswer = const ReceiptSplit(
          people: [],
          portions: [],
          shares: [
            (person: 0, amountSen: 1840, lines: ['Nasi Lemak']),
            (person: 1, amountSen: 2275, lines: ['Teh Ais']),
          ],
          totalSen: 4115,
        );
      final shared = <String>[];
      await pump(t, repo, share: (text, _) async => shared.add(text));
      await t.tap(find.text('Split bill'));
      await t.pumpAndSettle();
      // Opened for the first time: a draft with Me who pays it all; nothing saved (the calorie ticks stay).
      expect(repo.savedSplits, isEmpty);
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('split-share-0')),
        150,
        scrollable: _vertical,
      );
      await t.pumpAndSettle();
      expect(find.text('RM 41.15'), findsWidgets);
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('split-add-person')),
        -150,
        scrollable: _vertical,
      );
      await t.pumpAndSettle();

      await t.tap(find.byKey(const ValueKey('split-add-person')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('split-name')), 'Ali');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(repo.savedSplits.last.people.map((p) => p.name), ['Me', 'Ali']);

      // One serving: a checkbox; Ali takes it.
      await t.tap(find.byKey(const ValueKey('split-line-0')));
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: find.byKey(const ValueKey('portion-1')),
          matching: find.byType(Checkbox),
        ),
      );
      await t.pump();
      await t.tap(find.byKey(const ValueKey('portion-done')));
      await t.pumpAndSettle();
      expect(repo.savedSplits.last.portions, [
        (position: 0, person: 1, quantity: 1.0),
      ]);
      // Ali's share (the Teh Ais line also costs RM 22.75: on a wide screen both are built).
      final aliShare = find.byKey(const ValueKey('split-share-1'));
      await t.scrollUntilVisible(aliShare, 200, scrollable: _vertical);
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('split-share-1')),
          matching: find.text('RM 22.75'),
        ),
        findsOneWidget,
      );

      final shareButton = find.byKey(const ValueKey('split-share-button'));
      await t.scrollUntilVisible(shareButton, 200, scrollable: _vertical);
      await t.pumpAndSettle();
      await t.tap(shareButton);
      await t.pumpAndSettle();
      expect(shared.single, 'Me RM 18.40: Nasi Lemak\nAli RM 22.75: Teh Ais');
    },
  );

  testWidgets('split: the paid tick is saved per person', (t) async {
    final repo = FakeReceipts()
      ..answers = [receipt(status: 'saved', hasSplit: true)]
      ..splitAnswer = const ReceiptSplit(
        people: [(name: 'Me', paid: false), (name: 'Ali', paid: false)],
        portions: [],
        shares: [
          (person: 0, amountSen: 2058, lines: []),
          (person: 1, amountSen: 2057, lines: []),
        ],
        totalSen: 4115,
      );
    await pump(t, repo);
    await t.tap(find.text('Split bill'));
    await t.pumpAndSettle();
    final paid = find.descendant(
      of: find.byKey(const ValueKey('split-share-1')),
      matching: find.byType(Checkbox),
    );
    await t.scrollUntilVisible(paid, 200, scrollable: _vertical);
    await t.pumpAndSettle();
    await t.tap(paid);
    await t.pumpAndSettle();
    expect(repo.savedSplits.single.people[1].paid, isTrue);
  });

  testWidgets('reduced motion returns to Receipt without sliding after stop', (
    t,
  ) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pump(t, FakeReceipts()..answers = [receipt(status: 'saved')]);
    await t.tap(find.text('Split bill'));
    await t.pumpAndSettle();
    final pages = t.widget<PageView>(find.byType(PageView)).controller!;
    expect(pages.page, 1);
    t.widget<SplitBill>(find.byType(SplitBill)).onStop();
    expect(pages.page, 0);
    await t.pumpAndSettle();
  });

  testWidgets('split: stopping removes it and returns to the receipt', (
    t,
  ) async {
    final repo = FakeReceipts()
      ..answers = [receipt(status: 'saved', hasSplit: true)]
      ..splitAnswer = const ReceiptSplit(
        people: [(name: 'Me', paid: false)],
        portions: [],
        shares: [(person: 0, amountSen: 4115, lines: [])],
        totalSen: 4115,
      );
    await pump(t, repo);
    await t.tap(find.text('Split bill'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const ValueKey('split-stop')),
      200,
      scrollable: _vertical,
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('split-stop')));
    await t.pumpAndSettle();
    await t.tap(find.text('Stop splitting').last);
    await t.pumpAndSettle();
    expect(repo.cleared, ['r-1']);
    expect(find.text('Saved'), findsOneWidget);
  });

  Future<void> openName(WidgetTester t) async {
    await t.ensureVisible(find.byKey(const ValueKey('edit-names')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('edit-names')));
    await t.pump();
    final line = find.text('Nasi Lemak');
    await Scrollable.ensureVisible(t.element(line), alignment: 0.5);
    await t.pump();
    await t.tap(line);
    await t.pumpAndSettle();
  }

  testWidgets('edit names: a line is renamed at once, its calories recounted', (
    t,
  ) async {
    final repo = FakeReceipts()
      ..renaming = Completer<void>()
      ..answers = [
        receipt(status: 'saved', items: [line(1, kcal: 640, eaten: 1)]),
      ];
    await pump(t, repo);
    await openName(t);
    expect(find.byType(Checkbox), findsNothing); // a tap names, never ticks
    await t.enterText(find.byKey(const ValueKey('item-name')), ' Nasi Ayam ');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('Nasi Ayam'), findsOneWidget); // before the server answers
    expect(find.text('640 kcal · AI estimate'), findsNothing);
    expect(find.text('Counting calories…'), findsOneWidget);
    repo.renaming!.complete();
    await t.pumpAndSettle();
    expect(repo.renamed.single, (id: 'r-1', position: 0, name: 'Nasi Ayam'));
    expect(repo.eaten, isEmpty);
    expect(repo.gets, 2); // the server's names and calories
    await t.tap(find.text('Done'));
    await t.pump();
    expect(find.byType(Checkbox), findsOneWidget);
  });

  testWidgets('edit names: the same name or an empty one sends nothing', (
    t,
  ) async {
    final repo = FakeReceipts()
      ..answers = [
        receipt(items: [line(1)]),
      ];
    await pump(t, repo);
    await openName(t);
    await t.enterText(find.byKey(const ValueKey('item-name')), '  ');
    await t.tap(find.text('Save').last);
    await t.pumpAndSettle();
    expect(repo.renamed, isEmpty);
    expect(find.text('Nasi Lemak'), findsOneWidget);
  });

  testWidgets('edit names: emptied, a renamed line takes its printed name', (
    t,
  ) async {
    final repo = FakeReceipts()
      ..answers = [
        receipt(
          status: 'saved',
          hasSplit: true, // no ticks, names still editable
          items: const [
            (
              name: 'Nasi Lemak',
              printedName: 'NSI LMK',
              quantity: 1,
              amountSen: 800,
              kcal: null,
              kcalSource: null,
              eaten: 1,
            ),
          ],
        ),
      ];
    await pump(t, repo);
    await openName(t);
    expect(find.textContaining('On the receipt: NSI LMK'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('item-name')), '');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(repo.renamed.single.name, 'NSI LMK');
  });

  testWidgets('edit names: a failed save says so and shows the old name', (
    t,
  ) async {
    final repo = FakeReceipts()
      ..renameError = const ApiException('not_found', status: 404)
      ..answers = [
        receipt(status: 'saved', items: [line(1)]),
      ];
    await pump(t, repo);
    await openName(t);
    await t.enterText(find.byKey(const ValueKey('item-name')), 'Mee');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Nasi Lemak'), findsOneWidget);
    expect(find.text('Mee'), findsNothing);
  });

  testWidgets('a split hides the manual calorie ticks', (t) async {
    final repo = FakeReceipts()
      ..answers = [
        receipt(status: 'saved', hasSplit: true, items: [line(1, kcal: 640)]),
      ];
    await pump(t, repo);
    expect(find.byKey(const ValueKey('eaten-0')), findsNothing);
    expect(
      find.text('Calories follow what is assigned to Me.'),
      findsOneWidget,
    );
  });
}

/// The page's up-down list: Receipt | Split bill are pages of a sideways PageView, itself a Scrollable.
final _vertical = find
    .byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    )
    .first;
