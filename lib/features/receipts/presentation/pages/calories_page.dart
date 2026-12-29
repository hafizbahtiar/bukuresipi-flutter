import 'package:material_ui/material_ui.dart';

import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/utils/time_format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_theme_constant.dart';
import '../../../../core/widgets/base.dart';
import '../../../../core/widgets/pill_switch.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../l10n/gen/app_localizations.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../auth/presentation/auth_text.dart';
import '../../domain/receipt.dart';
import '../../domain/receipts_repository.dart';
import '../widgets/ledger_layout.dart';
import '../widgets/calorie_chart.dart';
import 'meal_page.dart';

/// Today's calories against the target, the last 7 / 30 days as a chart with the target line, and the day's eaten
/// lines. The Calories side of the Receipts tab: slivers under its pinned switch (ReceiptsTab). Private: the caller's own receipts.
class CaloriesSection extends StatefulWidget {
  const CaloriesSection({super.key});

  @override
  State<CaloriesSection> createState() => CaloriesSectionState();
}

class CaloriesSectionState extends State<CaloriesSection> {
  late final _repo = context.read<ReceiptsRepository>();
  int _range = 30;
  late Future<(DailyCalories, CalorieDays)> _data = _load();

  Future<(DailyCalories, CalorieDays)> _load() =>
      (_repo.calories(), _repo.calorieDays(days: _range)).wait;

  /// The daily target sheet; empty = none.
  Future<void> _setTarget(int? current) async {
    final l = AppLocalizations.of(context);
    final entered = await showBaseTextInputSheet(
      context,
      title: l.caloriesTarget,
      message: l.caloriesTargetRange,
      confirmLabel: l.save,
      initial: current?.toString() ?? '',
      fieldKey: const ValueKey('kcal-target'),
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(suffixText: 'kcal'),
    );
    if (entered == null || !mounted) return;
    final text = entered.trim();
    final kcal = int.tryParse(text);
    if (text.isNotEmpty && (kcal == null || kcal < 500 || kcal > 10000)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.caloriesTargetRange)));
      return;
    }
    try {
      await context.read<AuthController>().setKcalTarget(kcal);
      if (mounted) {
        setState(() {
          _data = _load();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(errorText(l, e))));
      }
    }
  }

  void _setRange(int range) {
    if (range == _range) return;
    setState(() {
      _range = range;
      _data = _load();
    });
  }

  /// Back from it, ReceiptsTab reloads this side.
  void _open(String id) => context.push('/receipts/$id');

  /// A saved meal: change its dishes, servings or time, or delete it.
  Future<void> _openMeal(DayMeal meal) async {
    await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => MealPage(meal: meal)));
  }

  /// Loads again; what is shown stays until the new data is in (FutureBuilder keeps the last data).
  /// [quiet] = not asked for by the user: a failure (offline) keeps what is shown.
  Future<void> refresh({bool quiet = false}) async {
    final data = _load();
    if (quiet) {
      try {
        await data;
      } catch (_) {
        return;
      }
      if (!mounted) return;
    }
    setState(() {
      _data = data;
    });
    await data;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FutureBuilder(
      future: _data,
      builder: (context, s) {
        if (s.hasError) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Text(errorText(l, s.error!)),
                  TextButton(onPressed: refresh, child: Text(l.tryAgain)),
                ],
              ),
            ),
          );
        }
        final data = s.data;
        if (data == null) {
          return const SliverToBoxAdapter(child: SkeletonRows(rows: 4));
        }
        final (today, days) = data;
        return LedgerLayout(
          summary: [
            SliverToBoxAdapter(
              key: const ValueKey('calories-header'),
              child: _Header(
                today: today,
                days: days,
                range: _range,
                onRange: _setRange,
                onTarget: () => _setTarget(today.target),
              ),
            ),
          ],
          activity: [
            SliverToBoxAdapter(
              child: _DayItems(
                today: today,
                onOpen: _open,
                onOpenMeal: _openMeal,
              ),
            ),
          ],
        );
      },
    );
  }
}

String _g(double n) => n.round().toString();

class _Header extends StatelessWidget {
  const _Header({
    required this.today,
    required this.days,
    required this.range,
    required this.onRange,
    required this.onTarget,
  });

  final DailyCalories today;
  final CalorieDays days;
  final int range;
  final ValueChanged<int> onRange;
  final VoidCallback onTarget;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    final target = today.target;
    return Padding(
      padding: const EdgeInsets.fromLTRB(spaceM, 8, spaceM, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The target belongs to today's number: its button sits on the title's line.
          Row(
            children: [
              Expanded(
                child: Text(
                  l.caloriesToday,
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              // Large system text on a narrow phone: the button gives way (wraps) instead of pushing past the edge.
              Flexible(
                child: TextButton(
                  key: const ValueKey('kcal-target-button'),
                  onPressed: onTarget,
                  child: Text(
                    target == null
                        ? l.caloriesSetTarget
                        : l.caloriesChangeTarget,
                    textAlign: TextAlign.end,
                  ),
                ),
              ),
            ],
          ),
          Text(
            target == null
                ? l.caloriesKcal('${today.eatenKcal}')
                : l.caloriesTodayOf('${today.eatenKcal}', '$target'),
            style: text.headlineMedium?.copyWith(
              color: nb.pandanDeep,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (target != null) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: (today.eatenKcal / target).clamp(0, 1).toDouble(),
                minHeight: spaceS,
                color: today.eatenKcal > target ? nb.margin : nb.pandan,
                backgroundColor: nb.mist,
              ),
            ),
            const SizedBox(height: spaceS),
            if (today.unknownEaten == 0)
              Text(
                today.eatenKcal > target
                    ? l.spendingBudgetOver(
                        l.caloriesKcal('${today.eatenKcal - target}'),
                      )
                    : l.spendingBudgetLeft(
                        l.caloriesKcal('${target - today.eatenKcal}'),
                      ),
                style: text.titleSmall?.copyWith(
                  color: today.eatenKcal > target ? nb.errorInk : nb.pandanDeep,
                ),
              ),
          ],
          if (today.macros case final m?)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l.mealMacros(_g(m.carbsG), _g(m.proteinG), _g(m.fatG)),
                style: text.bodyMedium,
              ),
            ),
          if (today.hasEstimate || today.unknownEaten > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                [
                  if (today.hasEstimate) l.caloriesAiEstimate,
                  if (today.unknownEaten > 0) l.caloriesUnknown,
                ].join(' · '),
                style: text.bodySmall?.copyWith(color: nb.inkSoft),
              ),
            ),
          // A blank chart says nothing. Only the longest range hides it: a quiet week must keep the way back to 30.
          if (range < 30 || days.days.any((d) => d.eatenKcal > 0)) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: PillSwitch<int>(
                value: range,
                expand: false,
                onChanged: onRange,
                options: [
                  (7, Text(l.caloriesDays7), null),
                  (30, Text(l.caloriesDays30), null),
                ],
              ),
            ),
            const SizedBox(height: 8),
            CalorieChart(days: days.days, target: target),
          ],
          // The chart draws kcal; the range's carbs/protein/fat as a day's average, over the days whose lines all
          // have numbers (a partial day would pull the average down).
          if ([
                for (final d in days.days)
                  if (d.eatenKcal > 0) ?d.macros,
              ]
              case final known when known.isNotEmpty)
            Padding(
              key: const ValueKey('calorie-macros'),
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                l.caloriesMacrosAverage(
                  known.length,
                  l.mealMacros(
                    _g(known.fold(0.0, (s, m) => s + m.carbsG) / known.length),
                    _g(
                      known.fold(0.0, (s, m) => s + m.proteinG) / known.length,
                    ),
                    _g(known.fold(0.0, (s, m) => s + m.fatG) / known.length),
                  ),
                ),
                style: text.bodySmall,
              ),
            ),
          const SizedBox(height: 4),
          Text(
            l.caloriesDisclaimer,
            style: text.bodySmall?.copyWith(color: nb.inkSoft, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

/// The day's saved receipts and meals with their eaten lines, newest first; a tap opens the receipt or the meal.
class _DayItems extends StatelessWidget {
  const _DayItems({
    required this.today,
    required this.onOpen,
    required this.onOpenMeal,
  });

  final DailyCalories today;
  final ValueChanged<String> onOpen;
  final ValueChanged<DayMeal> onOpenMeal;

  static String _qty(double n) =>
      n == n.roundToDouble() ? n.toInt().toString() : '$n';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nb = Notebook.of(context);
    final text = Theme.of(context).textTheme;
    Widget entry({
      required Key key,
      required VoidCallback onTap,
      required String title,
      required DateTime at,
      required int kcal,
      required List<({String name, double eaten, int? kcal})> items,
    }) => ListTile(
      key: key,
      onTap: onTap,
      trailing: Text(
        l.caloriesKcal('$kcal'),
        style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleMedium),
          Text(
            formatTime(context, at),
            style: text.bodySmall?.copyWith(color: nb.inkSoft),
          ),
          const SizedBox(height: 4),
          for (final i in items)
            Text(
              [
                '${_qty(i.eaten)} × ${i.name}',
                if (i.kcal != null) l.caloriesKcal('${i.kcal}'),
              ].join(' · '),
              style: text.bodySmall?.copyWith(color: nb.inkSoft),
            ),
        ],
      ),
    );
    final entries = <(DateTime, Widget)>[
      for (final r in today.receipts)
        (
          r.visitedAt,
          entry(
            key: ValueKey('calories-receipt-${r.id}'),
            onTap: () => onOpen(r.id),
            title: r.shop ?? l.addReceipt,
            at: r.visitedAt,
            kcal: r.eatenKcal,
            items: [
              for (final i in r.items)
                (name: i.name, eaten: i.eaten, kcal: i.kcal),
            ],
          ),
        ),
      for (final m in today.meals)
        (
          m.eatenAt,
          entry(
            key: ValueKey('calories-meal-${m.id}'),
            onTap: () => onOpenMeal(m),
            title: l.mealRow,
            at: m.eatenAt,
            kcal: m.eatenKcal,
            items: [
              for (final i in m.items)
                (name: i.name, eaten: i.eaten, kcal: i.kcal),
            ],
          ),
        ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(spaceM, 8, spaceM, 0),
          child: Text(
            l.caloriesItemsTitle,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(spaceM, 8, spaceM, 0),
            child: Text(
              l.caloriesNoItems,
              style: text.bodyMedium?.copyWith(color: nb.inkSoft),
            ),
          )
        else
          for (final e in entries) e.$2,
      ],
    );
  }
}
