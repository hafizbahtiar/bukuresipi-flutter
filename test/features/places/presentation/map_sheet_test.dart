import 'package:bukuresipi_flutter/core/theme/app_theme_constant.dart';
import 'package:bukuresipi_flutter/features/places/presentation/widgets/map_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// A 400 x 800 map with the sheet on it; [shown] / [showClose] as the map page passes them.
class _Host extends StatefulWidget {
  const _Host({required this.closed, this.keyed = false});

  final List<Object?> closed;

  /// Each thing shown is its own content (keyed), as the map page's: the sheet animates the change.
  final bool keyed;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  final controller = DraggableScrollableController();
  int shown = 0;
  bool picked = false;

  void pick() => setState(() {
    picked = true;
    shown++;
  });

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: MapSheet(
          controller: controller,
          sidePanel: mapPanelWidth(MediaQuery.sizeOf(context).width) > 0,
          peek: 80,
          top: 100,
          shown: shown,
          showClose: picked,
          onClose: (r) {
            widget.closed.add(r);
            setState(() {
              picked = false;
              shown++;
            });
          },
          child: Builder(
            key: widget.keyed ? ValueKey(shown) : null,
            builder: (context) => ListView(
              children: [
                Text(widget.keyed ? 'Page $shown' : 'Title'),
                // A content's "done", as the place sheets call it.
                TextButton(
                  onPressed: () => sheetCloser(context)('saved'),
                  child: const Text('Done'),
                ),
                for (var i = 0; i < 40; i++) Text('row $i'),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

void main() {
  Future<_HostState> pump(
    WidgetTester t,
    List<Object?> closed, {
    Size size = const Size(400, 800),
    bool keyed = false,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: _Host(closed: closed, keyed: keyed),
      ),
    );
    await t.pumpAndSettle();
    return t.state<_HostState>(find.byType(_Host));
  }

  double sheetHeight(WidgetTester t) =>
      t.getSize(find.byKey(const ValueKey('map-sheet'))).height;

  testWidgets('the sheet peeks, rises for a pick and is never closed', (
    t,
  ) async {
    final closed = <Object?>[];
    final host = await pump(t, closed);
    expect(sheetHeight(t), moreOrLessEquals(80, epsilon: 1));
    expect(find.text('Title'), findsOneWidget);
    expect(find.byKey(const ValueKey('map-sheet-close')), findsNothing);
    expect(t.takeException(), isNull); // a lowered sheet clips, never overflows

    host.pick();
    await t.pumpAndSettle();
    expect(sheetHeight(t), moreOrLessEquals(400, epsilon: 1));

    // Up to full: the map's top (the search bar) stays in view.
    await t.fling(find.text('Title'), const Offset(0, -300), 2000);
    await t.pumpAndSettle();
    expect(sheetHeight(t), moreOrLessEquals(700, epsilon: 1));

    // A hard fling down from full lands on half, then peek, never gone.
    await t.fling(find.text('Title'), const Offset(0, 300), 2000);
    await t.pumpAndSettle();
    await t.fling(find.text('Title'), const Offset(0, 300), 2000);
    await t.pumpAndSettle();
    await t.fling(find.text('Title'), const Offset(0, 300), 2000);
    await t.pumpAndSettle();
    expect(sheetHeight(t), moreOrLessEquals(80, epsilon: 1));
    expect(find.text('Title'), findsOneWidget);

    // The X goes back to the list.
    expect(
      t.getSize(find.byKey(const ValueKey('map-sheet-close'))),
      const Size.square(kMinInteractiveDimension),
    );
    await t.tap(find.byKey(const ValueKey('map-sheet-close')));
    await t.pumpAndSettle();
    expect(closed, [null]);
    expect(find.byKey(const ValueKey('map-sheet-close')), findsNothing);
  });

  testWidgets(
    'the map behind the search bar turns to paper as the sheet reaches full, and never takes a tap',
    (t) async {
      final host = await pump(t, []);
      double paper() => t
          .widget<ColoredBox>(
            find.descendant(
              of: find.byKey(const ValueKey('map-sheet-header')),
              matching: find.byType(ColoredBox),
            ),
          )
          .color
          .a;
      expect(paper(), 0); // peek
      // Down to the sheet's top at full (100) and under its round corners.
      expect(
        t.getSize(find.byKey(const ValueKey('map-sheet-header'))).height,
        120,
      );
      host.pick();
      await t.pumpAndSettle();
      expect(paper(), 0); // half
      host.controller.jumpTo(
        700 / 800 - 0.05,
      ); // half way through the last stretch
      await t.pump();
      expect(paper(), moreOrLessEquals(0.5, epsilon: 0.01));
      await t.fling(find.text('Title'), const Offset(0, -300), 2000);
      await t.pumpAndSettle();
      expect(sheetHeight(t), moreOrLessEquals(700, epsilon: 1));
      expect(paper(), moreOrLessEquals(1, epsilon: 0.001));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('map-sheet-header')),
          matching: find.byType(IgnorePointer),
        ),
        findsOneWidget,
      );
    },
  );

  test('map decisions use the space left after rail and safe edges', () {
    expect(mapPanelWidth(720), 0);
    expect(mapPanelWidth(759), 0);
    expect(mapPanelWidth(760), 320);
    expect(mapPanelWidth(1000), 360);
    expect(mapPanelWidth(1200), 400);
  });
  testWidgets('a side panel stays full and a fold restores a half sheet', (
    t,
  ) async {
    final host = await pump(t, [], size: const Size(800, 400));
    expect(sheetHeight(t), moreOrLessEquals(300, epsilon: 1));
    host.pick();
    await t.pumpAndSettle();
    expect(sheetHeight(t), moreOrLessEquals(300, epsilon: 1)); // 400 - top 100
    t.view.physicalSize = const Size(720, 800);
    await t.pumpAndSettle();
    expect(sheetHeight(t), moreOrLessEquals(400, epsilon: 1));
  });

  testWidgets(
    'a new content slides in as the old one fades away; then its list moves the sheet',
    (t) async {
      final host = await pump(t, [], keyed: true);
      host.pick();
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Page 0'), findsOneWidget); // fading out
      expect(find.text('Page 1'), findsOneWidget); // sliding in, from the right
      expect(
        t.getTopLeft(find.text('Page 1')).dx,
        greaterThan(t.getTopLeft(find.text('Page 0')).dx),
      );
      await t.pumpAndSettle();
      expect(find.text('Page 0'), findsNothing);
      expect(sheetHeight(t), moreOrLessEquals(400, epsilon: 1));
      // The new content's list holds the sheet's scroll now: a fling up opens it full.
      await t.fling(find.text('Page 1'), const Offset(0, -300), 2000);
      await t.pumpAndSettle();
      expect(sheetHeight(t), moreOrLessEquals(700, epsilon: 1));
      expect(t.takeException(), isNull);

      // Back (the X): the list comes in from the left.
      await t.tap(find.byKey(const ValueKey('map-sheet-close')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(
        t.getTopLeft(find.text('Page 2')).dx,
        lessThan(t.getTopLeft(find.text('Page 1')).dx),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );

  testWidgets("a content's done closes the sheet's pick, not the page", (
    t,
  ) async {
    final closed = <Object?>[];
    final host = await pump(t, closed);
    host.pick();
    await t.pumpAndSettle();
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(closed, ['saved']);
    expect(find.byType(_Host), findsOneWidget);
  });

  testWidgets('outside the map sheet, done pops as before', (t) async {
    Object? popped;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => popped = await Navigator.push<Object?>(
              context,
              MaterialPageRoute<Object?>(
                builder: (context) => TextButton(
                  onPressed: () => sheetCloser(context)('saved'),
                  child: const Text('Done'),
                ),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(popped, 'saved');
  });
}
