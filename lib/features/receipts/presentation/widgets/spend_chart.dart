import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../../core/theme/app_theme.dart';
import '../../domain/receipt.dart' show rm;

/// The last 12 months as bars: rounded pandan bars on a light grid, a month with no spend a short stub, the current
/// Malaysia month in the deeper green, and the largest month's ringgit at the top left. No dependency: one painter.
/// New amounts morph: each bar grows or shrinks from its old height, and the scale (and its ringgit) with it.
class SpendChart extends StatefulWidget {
  const SpendChart({super.key, required this.months, this.budget});

  /// 'YYYY-MM' with visits only; a month with none is left out (drawn as an empty stub).
  final List<({String month, int visits, int totalSen})> months;

  /// Monthly spending limit in sen; null means the user has not set one.
  final int? budget;

  @override
  State<SpendChart> createState() => _SpendChartState();
}

class _SpendChartState extends State<SpendChart>
    with SingleTickerProviderStateMixin {
  late final _morph = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
    value: 1,
  );

  /// What was drawn before the last change (the morph's start).
  List<int>? _fromValues;
  double _fromScale = 0;
  double _fromPeak = 0;
  List<int> _values = const [];
  double _scaleTop = 0;
  double _peak = 0;

  @override
  void didUpdateWidget(SpendChart old) {
    super.didUpdateWidget(old);
    if (old.months == widget.months && old.budget == widget.budget) return;
    _fromValues = _values;
    _fromScale = _scaleTop;
    _fromPeak = _peak;
    if (MediaQuery.disableAnimationsOf(context)) {
      _morph.value = 1;
    } else {
      _morph.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _morph.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final months = widget.months;
    final nb = Notebook.of(context);
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));
    final last = [
      for (var i = 11; i >= 0; i--) DateTime(now.year, now.month - i),
    ];
    String key(DateTime m) => '${m.year}-${m.month.toString().padLeft(2, '0')}';
    final byMonth = {for (final m in months) m.month: m.totalSen};
    final locale = Localizations.localeOf(context).toString();
    final values = [for (final m in last) byMonth[key(m)] ?? 0];
    final peak = values.fold<int>(0, (a, b) => a > b ? a : b).toDouble();
    final scaleTop = _scale(values, widget.budget);
    _values = values;
    _peak = peak;
    _scaleTop = scaleTop;
    final from = _fromValues;
    final labels = [for (final m in last) DateFormat.MMM(locale).format(m)];
    return Semantics(
      label: [
        for (final (i, value) in values.indexed)
          '${labels[i]} ${last[i].year} ${rm(value)}',
      ].join(', '),
      child: SizedBox(
        key: const ValueKey('spend-chart'),
        height: 132,
        child: CustomPaint(
          painter: _SpendPainter(
            labelStyle:
                Theme.of(context).textTheme.labelSmall ?? const TextStyle(),
            t: CurvedAnimation(parent: _morph, curve: Curves.easeInOutCubic),
            nb: nb,
            fromValues: from != null && from.length == values.length
                ? from
                : values,
            fromScale: from == null ? scaleTop : _fromScale,
            fromPeak: from == null ? peak : _fromPeak,
            values: values,
            labels: labels,
            current: last.length - 1,
            scaleTop: scaleTop,
            peak: peak,
            budget: widget.budget,
            budgetLabel: widget.budget == null ? null : rm(widget.budget!),
            textScaler: MediaQuery.textScalerOf(context),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }

  static double _scale(List<int> values, int? budget) {
    final maxSpend = values.fold<int>(0, (a, b) => a > b ? a : b);
    return math.max(1, math.max(maxSpend, budget ?? 0)).toDouble() * 1.12;
  }
}

class _SpendPainter extends CustomPainter {
  _SpendPainter({
    required this.t,
    required this.fromValues,
    required this.nb,
    required this.values,
    required this.labels,
    required this.labelStyle,
    required this.current,
    required this.fromScale,
    required this.fromPeak,
    required this.scaleTop,
    required this.peak,
    required this.budget,
    required this.budgetLabel,
    required this.textScaler,
  }) : super(repaint: t);

  final Animation<double> t;
  final List<int> fromValues;
  final Notebook nb;
  final List<int> values;
  final List<String> labels;
  final TextStyle labelStyle;
  final int current;
  final double fromScale;
  final double fromPeak;
  final double scaleTop;
  final double peak;
  final int? budget;
  final String? budgetLabel;
  final TextScaler textScaler;

  static const _labelHeight = 18.0;
  static const _topPad = 16.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final k = t.value;
    double lerp(num a, num b) => a + (b - a) * k;
    final bottom =
        size.height - math.max(_labelHeight, textScaler.scale(12) + 6);
    final plot = bottom - _topPad;
    final shownScale = lerp(fromScale, scaleTop);
    final shownPeak = lerp(fromPeak, peak);
    final max = shownScale <= 0 ? 1.0 : shownScale;
    final grid = Paint()
      ..color = nb.line
      ..strokeWidth = 1;
    for (final part in const [0.0, 0.5, 1.0]) {
      final y = bottom - plot * part;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    _label(
      canvas,
      'RM ${(shownPeak / 100).round()}',
      const Offset(0, 0),
      nb.inkSoft,
      FontWeight.w500,
    );
    final slot = size.width / values.length;
    final widest = labels
        .map((s) => _text(s, nb.ink, FontWeight.w700).width)
        .reduce(math.max);
    final interval = ((widest + 4) / slot).ceil().clamp(1, values.length);
    final barWidth = (slot * 0.62).clamp(2.0, 22.0);
    for (var i = 0; i < values.length; i++) {
      final value = lerp(fromValues[i], values[i]);
      final height = value <= 0 ? 2.0 : 2 + (plot - 2) * value / max;
      final left = slot * i + (slot - barWidth) / 2;
      final paint = Paint()
        ..color = value <= 0
            ? nb.line
            : (i == current ? nb.pandanDeep : nb.pandan);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, bottom - height, barWidth, height),
          const Radius.circular(2),
        ),
        paint,
      );
      if ((current - i) % interval != 0) continue;
      final label = _text(
        labels[i],
        i == current ? nb.ink : nb.inkSoft,
        i == current ? FontWeight.w700 : FontWeight.w400,
      );
      label.paint(
        canvas,
        Offset(
          (slot * i + (slot - label.width) / 2).clamp(
            0.0,
            math.max(0.0, size.width - label.width),
          ),
          bottom + 4,
        ),
      );
    }
    if (budget != null && budgetLabel != null) {
      final y = bottom - plot * (budget! / max);
      final dash = Paint()
        ..color = nb.kunyitInk
        ..strokeWidth = 1.6;
      for (var x = 0.0; x < size.width; x += 7) {
        canvas.drawLine(Offset(x, y), Offset(x + 4, y), dash);
      }
      // Above the plot with a piece of its line, as a legend: on the line itself a bar could be behind the words.
      final label = _text(budgetLabel!, nb.inkSoft, FontWeight.w600);
      final left = math.max(0.0, size.width - label.width);
      label.paint(canvas, Offset(left, 0));
      for (final x in [left - 15, left - 8]) {
        final mid = label.height / 2;
        canvas.drawLine(Offset(x, mid), Offset(x + 4, mid), dash);
      }
    }
  }

  TextPainter _text(String text, Color color, FontWeight weight) => TextPainter(
    text: TextSpan(
      text: text,
      style: labelStyle.copyWith(
        color: color,
        fontSize: 10,
        fontWeight: weight,
      ),
    ),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
  )..layout();

  void _label(
    Canvas canvas,
    String text,
    Offset at,
    Color color,
    FontWeight weight,
  ) {
    _text(text, color, weight).paint(canvas, at);
  }

  @override
  bool shouldRepaint(_SpendPainter old) =>
      old.scaleTop != scaleTop ||
      old.fromScale != fromScale ||
      old.peak != peak ||
      old.fromPeak != fromPeak ||
      !_same(old.fromValues, fromValues) ||
      old.current != current ||
      old.nb != nb ||
      old.budget != budget ||
      old.budgetLabel != budgetLabel ||
      old.labelStyle != labelStyle ||
      old.textScaler != textScaler ||
      !_same(old.values, values) ||
      !_same(old.labels, labels);

  static bool _same<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
