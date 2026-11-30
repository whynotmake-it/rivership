/// @docImport 'package:motor/src/track_phase_timeline.dart';
library;

import 'package:flutter/foundation.dart' show listEquals, objectRuntimeType;
import 'package:meta/meta.dart';
import 'package:motor/src/controllers/track_controller.dart'
    show TrackController;
import 'package:motor/src/motion.dart';
import 'package:motor/src/motion_converter.dart';
import 'package:motor/src/track_step.dart';

/// Identity for a single animated property (e.g. a panel's size or a tint).
///
/// A controller tracks values per [Track], keyed by object identity, so
/// declare tracks as top-level or `static final` variables and reuse the same
/// instance. The identity is the object reference itself, so editing fields
/// like [initial] during hot reload keeps the same track.
base class Track<T extends Object> {
  /// Creates a track with a [converter] and optional [initial] value.
  ///
  /// If [motion] is provided, it becomes the default motion for steps on this
  /// track that don't specify their own motion.
  ///
  /// {@template Track.initial}
  /// [initial] is the resting value of this track before anything plays. It is
  /// optional: when a controller first needs a value for this track and no
  /// `from` override, prior value, `initialValues`, or [initial] is available,
  /// the track starts at the animation's first concrete target
  /// ([TrackStep.to]/[TrackStep.at]/[TrackStep.loop] `from`), or falls back to
  /// a zero-filled value if the animation is empty and [converter] declares
  /// its [MotionConverter.dimensions].
  /// {@endtemplate}
  Track(
    this.converter, {
    this.initial,
    this.motion,
    this.debugLabel,
  }) : motionPerDimension = null;

  /// Creates a track whose default motion differs per normalized dimension.
  ///
  /// [motionPerDimension] becomes the per-dimension default for steps on this
  /// track that don't specify their own motion.
  ///
  /// {@macro Track.initial}
  Track.motionPerDimension(
    this.converter, {
    required this.motionPerDimension,
    this.initial,
    this.debugLabel,
  })  : assert(
          debugCheckDimensions(converter, motionPerDimension!.length),
          'motionPerDimension must match the converter dimensions',
        ),
        motion = null;

  /// A human-readable name shown by optional inspection tools.
  final String? debugLabel;

  /// Converts track values to and from normalized dimensions.
  final MotionConverter<T> converter;

  /// The default resting value for this track, if any.
  ///
  /// {@macro Track.initial}
  final T? initial;

  /// The default motion for steps on this track.
  ///
  /// When a [TrackStep.to] or [TrackStep.at] omits its motion, this value is
  /// used as the fallback at playback time. Mutually exclusive with
  /// [motionPerDimension].
  final Motion? motion;

  /// The per-dimension default motions for steps on this track.
  ///
  /// When a step omits its motion, these are used as the fallback at playback
  /// time. Mutually exclusive with [motion].
  final List<Motion>? motionPerDimension;

  /// Creates an animation that plays [steps] on this track, for example
  /// `track([TrackStep.to(1)])`.
  ///
  /// {@template Track.fromVelocity}
  /// [from] starts the animation from a different value (jumping to it first)
  /// and keeps the current velocity, and [withVelocity] seeds the starting
  /// velocity instead, without moving the value.
  /// {@endtemplate}
  ///
  /// {@macro TrackAnimation.delay}
  TrackAnimation<T> call(
    List<TrackStep<T>> steps, {
    T? from,
    T? withVelocity,
    Duration delay = Duration.zero,
  }) =>
      TrackAnimation._(
        this,
        steps,
        from: from,
        withVelocity: withVelocity,
        delay: delay,
      );

  /// Creates a value snapshot for this track, optionally with a [velocity].
  ///
  /// {@macro TrackValue}
  TrackValue<T> value(T value, {T? velocity}) =>
      TrackValue._(this, value, velocity: velocity);

  /// Creates a snapshot that sets only this track's [velocity] and keeps its
  /// current value.
  ///
  /// {@macro TrackValue}
  TrackValue<T> velocity(T velocity) =>
      TrackValue._(this, null, velocity: velocity);

  /// Creates a [TrackAnimation] from a list of steps whose static type may
  /// have been erased to `TrackStep<Object>`.
  ///
  /// [StepSync] barriers (which carry no value) are re-wrapped as
  /// `StepSync<T>` so the resulting list has a uniform runtime type.
  /// All other steps must already be `TrackStep<T>` at runtime.
  @internal
  TrackAnimation<T> animationFromUntypedSteps(
    List<TrackStep<Object>> steps, {
    T? from,
    T? withVelocity,
  }) =>
      TrackAnimation._(
        this,
        _retypeSteps(steps),
        from: from,
        withVelocity: withVelocity,
      );

  List<TrackStep<T>> _retypeSteps(List<TrackStep<Object>> steps) => [
        for (final step in steps)
          switch (step) {
            PhaseBoundary(:final token) => PhaseBoundary<T>(token: token),
            LoopBarrier(:final token) => LoopBarrier<T>(token: token),
            StepSync(:final token) => StepSync<T>(token: token),
            StepLoop(
              :final steps,
              :final from,
              :final mode,
              :final count,
              :final together,
            ) =>
              StepLoop<T>(
                _retypeSteps(steps),
                from: from as T?,
                mode: mode,
                count: count,
                together: together,
              ),
            _ => step as TrackStep<T>,
          },
      ];
}

/// A value snapshot for a [Track].
///
/// {@template TrackValue}
/// Used to jump tracks to a value with [TrackController.set] and as
/// per-track initial values of a [TrackPhaseTimeline]. A snapshot can also
/// carry the [velocity] the track has at that value; without one, the
/// controller estimates it from the values it was set to. A snapshot made
/// with [Track.velocity] has no [value]: it sets the velocity and keeps the
/// track where it is.
///
/// Snapshots compare by value.
/// {@endtemplate}
@immutable
final class TrackValue<T extends Object> {
  /// Creates a value snapshot for [track].
  const TrackValue._(this.track, this.value, {this.velocity});

  /// The track this snapshot applies to.
  final Track<T> track;

  /// The value for [track], or null when this snapshot only sets the
  /// [velocity] (see [Track.velocity]).
  final T? value;

  /// The velocity [track] has at [value], in units per second, or null to
  /// leave it to the controller: it estimates the velocity from the values
  /// the track was set to, unless its velocity tracking is off.
  final T? velocity;

  /// A typed instant step to [value], or null when this snapshot carries only
  /// a velocity.
  @internal
  TrackStep<T>? get instantStep => switch (value) {
        final v? => TrackStep<T>.to(v, motion: const Motion.instant()),
        null => null,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackValue<T> &&
          other.runtimeType == runtimeType &&
          other.track == track &&
          other.value == value &&
          other.velocity == velocity;

  @override
  int get hashCode => Object.hash(runtimeType, track, value, velocity);

  @override
  String toString() => '${objectRuntimeType(this, 'TrackValue')}($track, $value'
      '${velocity == null ? '' : ', velocity: $velocity'})';
}

/// An animation instruction for a single [Track].
///
/// Besides the [steps] to play, an animation can carry a per-track [from]
/// override (jump to this value before animating) and an initial
/// [withVelocity]. Loops live inside [steps] via [TrackStep.loop].
///
/// Animations compare by value, including their steps.
@immutable
final class TrackAnimation<T extends Object> {
  /// Creates an animation for [track] using [steps].
  TrackAnimation._(
    this.track,
    List<TrackStep<T>> steps, {
    this.from,
    this.withVelocity,
    this.delay = Duration.zero,
  })  : assert(!delay.isNegative, 'delay must not be negative'),
        steps = List.unmodifiable(steps);

  /// The track this animation targets.
  final Track<T> track;

  /// The steps to play for [track].
  final List<TrackStep<T>> steps;

  /// Optional value to jump to before animating.
  final T? from;

  /// Optional starting velocity for the animation.
  final T? withVelocity;

  /// {@template TrackAnimation.delay}
  /// [delay] starts the animation that long after it is played: its
  /// [TrackStep.at] times count from then, and it applies once, not per loop
  /// cycle. While waiting, a track that is moving keeps its motion (a redirect
  /// without `from` or `withVelocity` hands the running motion over), and one
  /// at rest stays put.
  /// {@endtemplate}
  final Duration delay;

  /// Rebuilds target-based steps with [motion] while preserving value types.
  @internal
  TrackAnimation<T> withMotionOverride(Motion motion) => TrackAnimation._(
        track,
        _overrideMotions(steps, motion),
        from: from,
        withVelocity: withVelocity,
        delay: delay,
      );

  static List<TrackStep<S>> _overrideMotions<S extends Object>(
    List<TrackStep<S>> steps,
    Motion motion,
  ) =>
      [
        for (final step in steps)
          switch (step) {
            StepTo<S>(:final value, :final until) => TrackStep.to(
                value,
                motion: motion,
                until: until,
              ),
            StepAt<S>(:final at, :final value) => TrackStep.at(
                at,
                value,
                motion: motion,
              ),
            StepLoop<S>(
              :final steps,
              :final from,
              :final mode,
              :final count,
              :final together,
            ) =>
              TrackStep.loop(
                _overrideMotions(steps, motion),
                from: from,
                mode: mode,
                count: count,
                together: together,
              ),
            _ => step,
          },
      ];

  /// Resolves the value this animation should start from when the controller
  /// has no existing value for [track].
  ///
  /// Resolution order: [from] -> [Track.initial] -> this animation's first
  /// concrete target ([TrackStep.to]/[TrackStep.at]/[TrackStep.loop] `from`)
  /// -> a zero-filled value when [steps] is empty and [Track.converter]
  /// declares [MotionConverter.dimensions]. Throws if none of these can supply
  /// a value.
  @internal
  T resolveStartValue() {
    if (from case final value?) return value;
    if (track.initial case final value?) return value;
    if (_firstTargetValue case final value?) return value;
    if (steps.isEmpty) {
      if (track.converter.dimensions case final dimensions?) {
        return track.converter.denormalize(
          List<double>.filled(dimensions.length, 0),
        );
      }
    }
    throw StateError(
      'Track has no initial value, no `from`, and the animation has no '
      'concrete target (TrackStep.to/TrackStep.at) to infer a starting value from. '
      'Provide Track.initial or a from: value.',
    );
  }

  /// Resolves the start snapshot for [track] given an optional seeded
  /// [initialValue] (from `TrackBuilder.initialValues`), respecting precedence:
  /// [from] > [initialValue] > [Track.initial] > first concrete target
  /// (or zero-filled fallback when [steps] is empty).
  @internal
  TrackValue<T> resolveStartTrackValue(TrackValue? initialValue) {
    final seeded = initialValue is TrackValue<T> ? initialValue : null;
    if (from case final value?) {
      return track.value(value, velocity: seeded?.velocity);
    }
    if (seeded != null) {
      if (seeded.value != null) return seeded;
      return track.value(resolveStartValue(), velocity: seeded.velocity);
    }
    return track.value(resolveStartValue());
  }

  /// Whether [other] has the same track, start/delay settings, and step
  /// structure (targets, holds, sync tokens, loop modes/counts/from/together),
  /// differing at most in step motions.
  @internal
  bool hasSameStructureAs(TrackAnimation other) =>
      other is TrackAnimation<T> &&
      identical(other.track, track) &&
      other.from == from &&
      other.withVelocity == withVelocity &&
      other.delay == delay &&
      _stepsHaveSameStructure(steps, other.steps);

  static bool _stepsHaveSameStructure<S extends Object>(
    List<TrackStep<S>> a,
    List<TrackStep<S>> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final same = switch ((a[i], b[i])) {
        (final StepTo<S> sa, final StepTo<S> sb) =>
          sa.value == sb.value && sa.until == sb.until,
        (final StepAt<S> sa, final StepAt<S> sb) =>
          sa.at == sb.at && sa.value == sb.value,
        (final StepFree<S> sa, final StepFree<S> sb) => sa.until == sb.until,
        (final StepHold<S> sa, final StepHold<S> sb) =>
          sa.duration == sb.duration,
        (final StepSync<S> sa, final StepSync<S> sb) => sa.token == sb.token,
        (final StepLoop<S> sa, final StepLoop<S> sb) => sa.from == sb.from &&
            sa.mode == sb.mode &&
            sa.count == sb.count &&
            sa.together == sb.together &&
            _stepsHaveSameStructure(sa.steps, sb.steps),
        _ => false,
      };
      if (!same) return false;
    }
    return true;
  }

  /// The end value of this animation: its last [TrackStep.to]/[TrackStep.at]
  /// value, or null when no step carries a value.
  @internal
  TrackValue<T>? get endValue => _lastTargetOf(steps);

  TrackValue<T>? _lastTargetOf(List<TrackStep<T>> list) {
    for (final step in list.reversed) {
      switch (step) {
        case StepTo<T>(:final value) || StepAt<T>(:final value):
          return track.value(value);
        case StepLoop<T>(:final steps, :final from):
          if (_lastTargetOf(steps) case final value?) return value;
          if (from != null) return track.value(from);
        default:
          break;
      }
    }
    return null;
  }

  /// The value of this animation's first concrete target, or null when no step
  /// carries a value.
  T? get _firstTargetValue => _firstTargetOf(steps);

  T? _firstTargetOf(List<TrackStep<T>> list) {
    for (final step in list) {
      switch (step) {
        case StepTo<T>(:final value) || StepAt<T>(:final value):
          return value;
        case StepLoop<T>(:final steps, :final from):
          if (from != null) return from;
          if (_firstTargetOf(steps) case final value?) {
            return value;
          }
        default:
          break;
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackAnimation<T> &&
          other.runtimeType == runtimeType &&
          other.track == track &&
          listEquals(other.steps, steps) &&
          other.from == from &&
          other.withVelocity == withVelocity &&
          other.delay == delay;

  @override
  int get hashCode => Object.hash(
        runtimeType,
        track,
        Object.hashAll(steps),
        from,
        withVelocity,
        delay,
      );

  @override
  String toString() =>
      '${objectRuntimeType(this, 'TrackAnimation')}($track, $steps, '
      'from: $from, withVelocity: $withVelocity, delay: $delay)';
}
