import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme_constant.dart';
import '../../../core/widgets/notebook.dart' show NotebookTitle, navRoom;
import '../../../core/widgets/pill_switch.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../receipts/presentation/pages/calories_page.dart';
import '../../receipts/presentation/pages/receipts_page.dart';
import 'pages/home_page.dart' show HomeOpen;

/// The Receipts tab, like a recipe's page. Its Receipts | Calories switch stays under the title over
/// two pages, swiped or picked; each side stays loaded once seen, so a switch is instant (and reloads that side quietly).
class ReceiptsTab extends StatefulWidget {
  const ReceiptsTab({super.key, this.open, this.active = true});

  /// Home's route `extra`: a new [HomeOpen] with `calories` switches to the Calories side and reloads it.
  final Object? open;

  /// On screen: false behind another tab or page. Shown again = the side in front reloads (a receipt may have been
  /// added, corrected or deleted meanwhile).
  final bool active;

  @override
  State<ReceiptsTab> createState() => _ReceiptsTabState();
}

class _ReceiptsTabState extends State<ReceiptsTab> {
  bool _calories = false;
  final _receipts = GlobalKey<ReceiptsSectionState>();
  final _kcal = GlobalKey<CaloriesSectionState>();
  // Receipts | Calories as pages: swiped, or driven by the pill (it follows the swipe).
  final _pages = PageController();

  @override
  void didUpdateWidget(covariant ReceiptsTab old) {
    super.didUpdateWidget(old);
    final open = widget.open;
    if (open is! HomeOpen || !open.calories || identical(open, old.open)) {
      if (widget.active && !old.active) _refresh(quiet: true);
      return;
    }
    // On Receipts: the page change reloads Calories (onPageChanged). Already there: reload it here.
    if (_calories) {
      _kcal.currentState?.refresh();
    } else {
      _pages.jumpToPage(1);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _refresh({bool quiet = false}) async => _calories
      ? _kcal.currentState?.refresh(quiet: quiet)
      : _receipts.currentState?.refresh(quiet: quiet);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: _layout);

  Widget _layout(BuildContext context, BoxConstraints room) {
    // Home can already have consumed the keyboard inset. Measure the space
    // the tab actually received instead of relying on screen size alone.
    final media = MediaQuery.of(context);
    final compact =
        room.maxHeight - media.padding.top - media.viewInsets.bottom <
        shortViewportHeight;
    final l = AppLocalizations.of(context);
    Widget page(Widget section, Future<void> Function() refresh) => _KeepAlive(
      child: RefreshIndicator(
        onRefresh: refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            section,
            SliverToBoxAdapter(child: SizedBox(height: navRoom(context))),
          ],
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: compact ? kMinInteractiveDimension : 76,
        title: NotebookTitle(l.receiptsTitle, highlight: true),
      ),
      body: Column(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: readableWidth),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: spaceM,
                vertical: compact ? 0 : spaceS,
              ),
              child: PillSwitch<bool>(
                key: const ValueKey('receipts-switch'),
                expand: true,
                value: _calories,
                onChanged: (
                  _,
                ) {}, // with pages, onPageChanged reports the change
                pages: _pages,
                options: [
                  (
                    false,
                    PillLabel(Icons.receipt_long_outlined, l.navReceipts),
                    null,
                  ),
                  (
                    true,
                    PillLabel(
                      Icons.local_fire_department_outlined,
                      l.navCalories,
                    ),
                    null,
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: (i) {
                setState(() => _calories = i == 1);
                _refresh(); // a receipt may have been added meanwhile
              },
              children: [
                page(
                  ReceiptsSection(key: _receipts),
                  () async => _receipts.currentState?.refresh(),
                ),
                page(
                  CaloriesSection(key: _kcal),
                  () async => _kcal.currentState?.refresh(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps a page built while the other one shows: both sides stay loaded, so a switch is instant.
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
