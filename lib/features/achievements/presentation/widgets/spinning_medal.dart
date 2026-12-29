import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/achievement.dart';
import 'achievement_badge.dart';

/// An earned medal as a solid thing: swipe to spin it, tap to turn it over. It has an edge, light that slides over it
/// as it turns, and a back with [engraving] struck in it. It spins in when it appears (not with "remove animations").
class SpinningMedal extends StatefulWidget {
  const SpinningMedal({
    super.key,
    required this.category,
    required this.tier,
    required this.size,
    required this.label,
    this.engraving = '',
  });

  final AchievementCategory category;
  final AchievementTier tier;
  final double size;

  /// For screen readers, e.g. "Explorer, gold".
  final String label;

  /// On the back, e.g. the date it was earned.
  final String engraving;

  @override
  State<SpinningMedal> createState() => _SpinningMedalState();
}

class _SpinningMedalState extends State<SpinningMedal>
    with SingleTickerProviderStateMixin {
  /// The turn around the upright axis in radians: 0 = the face, pi = the back.
  late final _angle = AnimationController.unbounded(vsync: this);
  bool _started = false;

  static const _spring = SpringDescription(mass: 1, stiffness: 60, damping: 11);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _angle.value = -2 * math.pi;
    _angle.animateTo(
      0,
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _angle.dispose();
    super.dispose();
  }

  void _settle(double target, [double velocity = 0]) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _angle.value = target;
      return;
    }
    _angle.animateWith(
      SpringSimulation(_spring, _angle.value, target, velocity),
    );
  }

  static double _side(double angle) => (angle / math.pi).round() * math.pi;

  void _dragEnd(DragEndDetails d) {
    final v = (d.velocity.pixelsPerSecond.dx * 2 / widget.size).clamp(
      -30.0,
      30.0,
    );
    // Where the flick would carry it, on whichever side is nearest.
    _settle(_side(_angle.value + v * 0.35), v);
  }

  @override
  Widget build(BuildContext context) {
    final metal = tierMetal(widget.tier);
    final edge = Color.lerp(metal.last, Colors.black, 0.35)!;
    final face = CustomPaint(
      painter: MedalPainter.earned(widget.category, widget.tier),
    );
    final rim = CustomPaint(
      painter: MedalPainter(rim: [edge, edge], fill: edge),
    );
    final back = _Back(metal: metal, edge: edge, text: widget.engraving);
    return Semantics(
      image: true,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _settle(_side(_angle.value) + math.pi),
        onHorizontalDragStart: (_) => _angle.stop(),
        onHorizontalDragUpdate: (d) =>
            _angle.value += (d.primaryDelta ?? 0) * 2 / widget.size,
        onHorizontalDragEnd: _dragEnd,
        child: SizedBox.square(
          dimension: widget.size,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _angle,
              builder: (_, _) => _solid(_angle.value, face, back, rim),
            ),
          ),
        ),
      ),
    );
  }

  Widget _solid(double angle, Widget face, Widget back, Widget rim) {
    final toFace = math.cos(angle) >= 0;
    final half = widget.size * 0.03;
    const slices = 7;
    // One layer of the medal [z] behind its middle (negative = nearer the face).
    Widget at(double z, Widget child, {bool flip = false}) => Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.9 / (widget.size * 4))
        ..rotateY(angle)
        ..translateByDouble(0, 0, z, 1)
        ..rotateY(flip ? math.pi : 0),
      child: child,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        // The edge, far slice first; flat on, it hides behind the medal.
        if (math.sin(angle).abs() > 0.01)
          for (var i = 0; i < slices; i++)
            at((toFace ? 1 : -1) * half * (1 - 2 * i / (slices - 1)), rim),
        if (toFace)
          at(-half, _Shine(angle: angle, child: face))
        else
          at(half, _Shine(angle: angle, child: back), flip: true),
      ],
    );
  }
}

/// A band of light that crosses the medal as it turns; none when it is flat on.
class _Shine extends StatelessWidget {
  const _Shine({required this.angle, required this.child});

  final double angle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final turn = math.sin(angle);
    if (turn.abs() < 0.02) return child;
    final x = (turn.abs() * 3 - 1.6) * turn.sign;
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (rect) => LinearGradient(
        begin: Alignment(x - 0.7, -0.5),
        end: Alignment(x + 0.7, 0.5),
        colors: const [Color(0x00FFFFFF), Color(0x80FFFFFF), Color(0x00FFFFFF)],
      ).createShader(rect),
      child: child,
    );
  }
}

/// The medal's outline in plain metal, with the app's name and [text] struck in it.
class _Back extends StatelessWidget {
  const _Back({required this.metal, required this.edge, required this.text});

  final List<Color> metal;
  final Color edge;
  final String text;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      CustomPaint(
        painter: MedalPainter(rim: metal, fill: metal.first),
      ),
      Center(
        child: FractionallySizedBox(
          widthFactor: 0.5,
          heightFactor: 0.32,
          child: FittedBox(
            child: Column(
              children: [
                Text(
                  'Bukuresipi',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: edge,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  text,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: edge,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}
