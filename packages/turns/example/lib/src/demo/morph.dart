import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

final _progress = Track(MotionConverter.single);

/// A spring from 0 to 1 that starts after [delay], for staggering the
/// pieces of the switch from one chat to the other.
class DelayedValue extends StatelessWidget {
  const DelayedValue({
    required this.value,
    required this.builder,
    this.delay = Duration.zero,
    this.from,
    this.motion = const Motion.smoothSpring(
      duration: Duration(milliseconds: 420),
    ),
    this.child,
    super.key,
  });

  final double value;
  final Duration delay;

  /// Where it starts when first built; by default it starts at [value].
  final double? from;
  final Motion motion;
  final Widget Function(BuildContext context, double value, Widget? child)
  builder;
  final Widget? child;

  @override
  Widget build(BuildContext context) => TrackBuilder(
    // Only read when the track is first seen, so later changes animate from
    // wherever it is.
    initialValues: [if (from case final from?) _progress.value(from)],
    animations: [
      _progress([.to(value, motion: motion)], delay: delay),
    ],
    builder: (context, read, child) => builder(context, read(_progress), child),
    child: child,
  );
}

/// Fades and slides [child] in or out after [delay].
///
/// Whether it enters, from [offset], is decided once when it mounts, so a
/// row a lazy list builds again later does not enter again.
class Stagger extends StatefulWidget {
  const Stagger({
    required this.shown,
    required this.child,
    this.enter = false,
    this.delay = Duration.zero,
    this.offset = const Offset(0, 14),
    this.motion,
    super.key,
  });

  final bool shown;

  /// Whether it enters when it mounts.
  final bool enter;
  final Duration delay;
  final Offset offset;
  final Motion? motion;
  final Widget child;

  @override
  State<Stagger> createState() => _StaggerState();
}

class _StaggerState extends State<Stagger> {
  late final _enter = widget.enter;

  /// Until it has something to animate it is just its child, so a list
  /// row costs nothing extra while it scrolls by.
  late var _animates = _enter || !widget.shown;

  @override
  Widget build(BuildContext context) {
    if (!_animates && widget.shown) return widget.child;
    final from = _enter
        ? 0.0
        : _animates
        ? null
        : 1.0;
    _animates = true;
    return DelayedValue(
      value: widget.shown ? 1 : 0,
      from: from,
      delay: widget.delay,
      motion:
          widget.motion ??
          (widget.shown
              ? const Motion.smoothSpring(
                  duration: Duration(milliseconds: 460),
                )
              : const Motion.smoothSpring(
                  duration: Duration(milliseconds: 260),
                )),
      child: widget.child,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: widget.offset * (1 - t),
          child: child,
        ),
      ),
    );
  }
}

/// Lights up the area behind [child] while [on], such as the message a jump
/// landed on.
///
/// The light is a layer of its own, added the first time it turns on, so a
/// row that is never lit costs nothing and [child] keeps its state.
class Glow extends StatefulWidget {
  const Glow({
    required this.on,
    required this.color,
    required this.child,
    this.outset = EdgeInsets.zero,
    this.radius = 0,
    super.key,
  });

  final bool on;
  final Color color;

  /// How far the light reaches past [child].
  final EdgeInsets outset;
  final double radius;
  final Widget child;

  @override
  State<Glow> createState() => _GlowState();
}

class _GlowState extends State<Glow> {
  late var _lit = widget.on;

  @override
  Widget build(BuildContext context) {
    _lit |= widget.on;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (_lit)
          Positioned(
            left: -widget.outset.left,
            top: -widget.outset.top,
            right: -widget.outset.right,
            bottom: -widget.outset.bottom,
            child: DelayedValue(
              value: widget.on ? 1 : 0,
              from: 0,
              motion: widget.on
                  ? const Motion.smoothSpring(
                      duration: Duration(milliseconds: 220),
                    )
                  : const Motion.smoothSpring(
                      duration: Duration(milliseconds: 700),
                    ),
              builder: (context, t, _) => DecoratedBox(
                decoration: ShapeDecoration(
                  color: widget.color.withValues(
                    alpha: widget.color.a * t.clamp(0.0, 1.0),
                  ),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(widget.radius),
                  ),
                ),
              ),
            ),
          ),
        widget.child,
      ],
    );
  }
}

/// A delay of [step] for each of the first [cap] places, so the pieces
/// nearest the start go first.
Duration staggerDelay(int rank, {int step = 22, int cap = 18, int base = 0}) =>
    Duration(milliseconds: base + step * rank.clamp(0, cap));
