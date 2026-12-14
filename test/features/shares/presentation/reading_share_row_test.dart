import 'package:bukuresipi_flutter/core/network/api_exception.dart';
import 'package:bukuresipi_flutter/features/shares/domain/share.dart';
import 'package:bukuresipi_flutter/features/shares/presentation/recent_shares.dart';
import 'package:bukuresipi_flutter/features/shares/presentation/widgets/share_reading.dart';
import 'package:bukuresipi_flutter/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'share_intake_test.dart' show FakeShares;

const pending = Share(
  id: 'one',
  status: 'pending',
  kind: 'unknown',
  error: 'quota',
);
const processing = Share(id: 'one', status: 'processing', kind: 'unknown');

class _Claimed extends FakeShares {
  @override
  Future<void> dismiss(String id) async {
    recentList = [processing];
    throw const ApiException('not_found', status: 404);
  }
}

void main() {
  for (final width in [320, 1280]) {
    final locale = Locale(width == 320 ? 'ms' : 'en');
    Future<void> show(WidgetTester t, FakeShares repo) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width.toDouble(), 840);
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final recent = RecentShares(repo, onFinished: () async {});
      await recent.load();
      await t.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => recent,
          child: MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Consumer<RecentShares>(
                builder: (_, shares, _) => ListView(
                  children: [
                    for (final share in shares.reading)
                      ReadingShareRow(share: share),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 500));
    }

    Future<void> remove(WidgetTester t) async {
      final l = AppLocalizations.of(t.element(find.byType(ReadingShareRow)));
      await t.tap(find.text(l.remove));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text(l.shareDismissConfirm), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('dialog-confirm')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.pump();
    }

    testWidgets('quota wait can be removed at $width', (t) async {
      final repo = FakeShares()..recentList = [pending];
      await show(t, repo);
      await remove(t);
      expect(repo.dismissed, ['one']);
      expect(find.byType(ReadingShareRow), findsNothing);
    });
    testWidgets('processing has no removal at $width', (t) async {
      await show(t, FakeShares()..recentList = [processing]);
      expect(find.byType(ReadingShareRow), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
    });
    testWidgets('a claim during removal reloads quietly at $width', (t) async {
      final repo = _Claimed()..recentList = [pending];
      await show(t, repo);
      await remove(t);
      expect(repo.recentReads, 2);
      expect(
        t.widget<ReadingShareRow>(find.byType(ReadingShareRow)).share.status,
        'processing',
      );
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });
  }
}
