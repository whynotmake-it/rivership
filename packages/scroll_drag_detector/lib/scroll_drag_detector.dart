// ignore_for_file: avoid_positional_boolean_parameters

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Works like [GestureDragStartCallback] but also tells whether the scrollable
/// did scroll before the drag started.
typedef ScrollDragStartCallback = void Function(
  DragStartDetails details,
  bool didScroll,
);

/// Works like [GestureDragUpdateCallback] but also tells whether the drag would
/// have been a scroll.
typedef ScrollDragUpdateCallback = void Function(
  DragUpdateDetails details,
  bool wouldScroll,
);

/// Works like [GestureDragEndCallback] but also tells whether the scrollable
/// will start scrolling after the drag ended.
typedef ScrollDragEndCallback = void Function(
  DragEndDetails details,
  bool willScroll,
);

/// When a descendant scrollable hands a gesture to a [ScrollDragDetector] that
/// pulls what the detector drags away from rest.
///
/// The scrollable always scrolls first. This decides whether the detector
/// takes over once the scrollable is at its edge.
enum ScrollDragHandoff {
  /// The detector takes over at the scrollable's edge only when the gesture
  /// also began at that edge.
  ///
  /// A gesture that scrolls to the edge stays with the scrollable, the way a
  /// list in an iOS sheet has to be at its top before a drag moves the sheet.
  gestureStart,

  /// The detector takes over as soon as the scrollable reaches its edge, in
  /// the middle of a gesture too.
  continuous,
}

/// {@template scroll_drag_detector}
/// A widget similar to [GestureDetector] that coordinates dragging with nested
/// scroll views.
///
/// A drag that starts outside a scrollable behaves like a [GestureDetector]'s.
/// A drag that starts on a scrollable child is shared with it: the detector
/// fires its drag callbacks instead of letting the child scroll, and keeps the
/// child still while it does.
///
/// This is useful when a scroll view sits in something that is dragged, such
/// as a sheet, a drawer, or a route that is swiped away.
///
/// ## Rest
///
/// What the detector drags rests somewhere: a sheet fully open, a drawer
/// closed. At rest a scrollable child keeps the gesture, and three rules
/// decide when the detector gets it:
///
///  * [up], [down], [left] and [right] name the directions a gesture on a
///    scrollable can pull the dragged widget away from rest in, and when the
///    scrollable hands over ([ScrollDragHandoff]). A sheet that is dragged
///    down to dismiss sets only [down]. A direction left null stays with the
///    scrollable.
///  * Coming back is not configured. While the dragged widget is away from
///    rest, movement toward rest drags it before the scrollable moves, and
///    once it is back the scrollable takes over again within the same gesture.
///  * [verticalOffsetFromRest] and [horizontalOffsetFromRest] say where the
///    dragged widget is. Without them the detector assumes it follows the
///    pointer and rests where the drag found it.
///
/// ```dart
/// ScrollDragDetector(
///   down: ScrollDragHandoff.gestureStart,
///   verticalOffsetFromRest: () => sheetTop - openSheetTop,
///   onVerticalDragUpdate: (details, wouldScroll) => moveSheet(details),
///   onVerticalDragEnd: (details, willScroll) {
///     if (!willScroll) settleSheet(details);
///   },
///   child: ListView(children: items),
/// )
/// ```
///
/// Descendants that override their [ScrollBehavior] must wrap that behavior in
/// [ScrollDragBehavior] to preserve drag handoff.
/// {@endtemplate}
class ScrollDragDetector extends StatefulWidget {
  /// {@macro scroll_drag_detector}
  const ScrollDragDetector({
    required this.child,
    this.up,
    this.down,
    this.left,
    this.right,
    this.verticalOffsetFromRest,
    this.horizontalOffsetFromRest,
    this.onVerticalDragDown,
    this.onVerticalDragStart,
    this.onVerticalDragUpdate,
    this.onVerticalDragEnd,
    this.onVerticalDragCancel,
    this.onHorizontalDragDown,
    this.onHorizontalDragStart,
    this.onHorizontalDragUpdate,
    this.onHorizontalDragEnd,
    this.onHorizontalDragCancel,
    super.key,
  });

  /// The widget below this widget in the tree.
  final Widget child;

  /// When a gesture on a scrollable child may pull the dragged widget up,
  /// away from rest.
  ///
  /// Null if it can't be pulled up from rest: upward movement at rest then
  /// stays with the scrollable. Movement back up toward rest is dragged
  /// whatever this is.
  ///
  /// Ignored unless a vertical drag callback is set.
  final ScrollDragHandoff? up;

  /// When a gesture on a scrollable child may pull the dragged widget down,
  /// away from rest.
  ///
  /// Null if it can't be pulled down from rest: downward movement at rest then
  /// stays with the scrollable. Movement back down toward rest is dragged
  /// whatever this is.
  ///
  /// Ignored unless a vertical drag callback is set.
  final ScrollDragHandoff? down;

  /// When a gesture on a scrollable child may pull the dragged widget left,
  /// away from rest.
  ///
  /// Null if it can't be pulled left from rest: leftward movement at rest then
  /// stays with the scrollable. Movement back left toward rest is dragged
  /// whatever this is.
  ///
  /// Ignored unless a horizontal drag callback is set.
  final ScrollDragHandoff? left;

  /// When a gesture on a scrollable child may pull the dragged widget right,
  /// away from rest.
  ///
  /// Null if it can't be pulled right from rest: rightward movement at rest
  /// then stays with the scrollable. Movement back right toward rest is
  /// dragged whatever this is.
  ///
  /// Ignored unless a horizontal drag callback is set.
  final ScrollDragHandoff? right;

  /// How far the dragged widget is from rest vertically: positive below rest,
  /// negative above it, zero at rest.
  ///
  /// Only the sign is read, so any unit works. The detector calls this on
  /// every pointer move, so it needs no rebuild when the answer changes.
  ///
  /// Set this when the dragged widget doesn't follow the pointer one to one
  /// (it resists, clamps or snaps), or can be away from rest when a gesture
  /// starts (a sheet at half height, or one caught while it settles). While
  /// it is away from rest, movement toward rest drags it before a scrollable
  /// child moves, and the scrollable takes over when this returns zero.
  ///
  /// The dragged widget must not move past rest on a drag update whose
  /// `wouldScroll` is true, unless that direction has a handoff too.
  ///
  /// If null, the detector adds up the movement of the drag it took from a
  /// scrollable, and counts the dragged widget as back at rest once the
  /// pointer is back where that drag began.
  ///
  /// Ignored unless a vertical drag callback is set.
  final ValueGetter<double>? verticalOffsetFromRest;

  /// How far the dragged widget is from rest horizontally: positive right of
  /// rest, negative left of it, zero at rest.
  ///
  /// Works like [verticalOffsetFromRest].
  ///
  /// Ignored unless a horizontal drag callback is set.
  final ValueGetter<double>? horizontalOffsetFromRest;

  /// A pointer has contacted the screen with a primary button and might begin
  /// to move vertically.
  ///
  /// See also:
  ///
  ///  * [kPrimaryButton], the button this callback responds to.
  final GestureDragDownCallback? onVerticalDragDown;

  /// A pointer has contacted the screen with a primary button and has begun to
  /// move vertically.
  ///
  /// See also:
  ///
  ///  * [kPrimaryButton], the button this callback responds to.
  final ScrollDragStartCallback? onVerticalDragStart;

  /// A pointer that is in contact with the screen with a primary button and
  /// moving vertically has moved in the vertical direction.
  ///
  /// See also:
  ///
  ///  * [kPrimaryButton], the button this callback responds to.
  final ScrollDragUpdateCallback? onVerticalDragUpdate;

  /// A pointer that was previously in contact with the screen with a primary
  /// button and moving vertically is no longer in contact with the screen and
  /// was moving at a specific velocity when it stopped contacting the screen.
  ///
  /// See also:
  ///
  ///  * [kPrimaryButton], the button this callback responds to.
  final ScrollDragEndCallback? onVerticalDragEnd;

  /// The pointer that previously triggered [onVerticalDragDown] did not
  /// complete.
  ///
  /// See also:
  ///
  ///  * [kPrimaryButton], the button this callback responds to.
  final GestureDragCancelCallback? onVerticalDragCancel;

  /// A pointer has contacted the screen with a primary button and might begin
  /// to move horizontally.
  ///
  /// See also:
  ///
  ///  * [kPrimaryButton], the button this callback responds to.
  final GestureDragDownCallback? onHorizontalDragDown;

  /// A pointer has contacted the screen with a primary button and has begun to
  /// move horizontally.
  ///
  /// See also:
  ///
  ///  * [kPrimaryButton], the button this callback responds to.
  final ScrollDragStartCallback? onHorizontalDragStart;

  /// A pointer that is in contact with the screen with a primary button and
  /// moving horizontally has moved in the horizontal direction.
  ///
  /// See also:
  ///
  ///  * [kPrimaryButton], the button this callback responds to.
  final ScrollDragUpdateCallback? onHorizontalDragUpdate;

  /// A pointer that was previously in contact with the screen with a primary
  /// button and moving horizontally is no longer in contact with the screen and
  /// was moving at a specific velocity when it stopped contacting the screen.
  ///
  /// See also:
  ///
  ///  * [kPrimaryButton], the button this callback responds to.
  final ScrollDragEndCallback? onHorizontalDragEnd;

  /// The pointer that previously triggered [onHorizontalDragDown] did not
  /// complete.
  ///
  /// See also:
  ///
  ///  * [kPrimaryButton], the button this callback responds to.
  final GestureDragCancelCallback? onHorizontalDragCancel;

  @override
  State<ScrollDragDetector> createState() => _ScrollDragDetectorState();
}

class _ScrollDragDetectorState extends State<ScrollDragDetector> {
  /// Bumped whenever the directions descendant scrollables are kept from
  /// moving in differ from [_builtBlockedDirections], to rebuild them.
  final _routing = ValueNotifier(0);

  /// The directions the last build kept descendant scrollables from moving
  /// in.
  Set<AxisDirection> _builtBlockedDirections = const {};

  /// Pointers that went down inside an [ExcludeScrollDrag], with the axes it
  /// excludes them from. The exclusion fills this before this detector's
  /// recognizers see the down, and clears it once the pointer is up or
  /// cancelled, or the exclusion is gone.
  ///
  /// Kept per exclusion, so one exclusion releasing a pointer never drops the
  /// axes another one still excludes it from.
  final _excludedPointers = <int, Map<Object, Set<Axis>>>{};

  List<_ScrollDragDetectorState> _detectors = const [];

  void _excludePointer(int pointer, Object exclusion, Set<Axis> axes) {
    (_excludedPointers[pointer] ??= {})[exclusion] = axes;
  }

  void _releasePointer(int pointer, Object exclusion) {
    final exclusions = _excludedPointers[pointer];
    if (exclusions == null) return;
    exclusions.remove(exclusion);
    if (exclusions.isEmpty) _excludedPointers.remove(pointer);
  }

  bool _isExcluded(int pointer, Axis axis) =>
      _excludedPointers[pointer]?.values.any((axes) => axes.contains(axis)) ??
      false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _detectors = [this, ..._ScrollDragDetectorScope.of(context)];
  }

  final _axisStates = <Axis, _AxisDragState>{
    Axis.vertical: _AxisDragState(),
    Axis.horizontal: _AxisDragState(),
  };

  bool get hasVertical =>
      widget.onVerticalDragStart != null ||
      widget.onVerticalDragUpdate != null ||
      widget.onVerticalDragEnd != null ||
      widget.onVerticalDragCancel != null;

  bool get hasHorizontal =>
      widget.onHorizontalDragStart != null ||
      widget.onHorizontalDragUpdate != null ||
      widget.onHorizontalDragEnd != null ||
      widget.onHorizontalDragCancel != null;

  Set<Axis> get dragAxes {
    return <Axis>{
      if (hasVertical) Axis.vertical,
      if (hasHorizontal) Axis.horizontal,
    };
  }

  ScrollDragHandoff? _handoffFor(AxisDirection direction) {
    return switch (direction) {
      AxisDirection.up => widget.up,
      AxisDirection.down => widget.down,
      AxisDirection.left => widget.left,
      AxisDirection.right => widget.right,
    };
  }

  ValueGetter<double>? _offsetGetterFor(Axis axis) {
    return switch (axis) {
      Axis.vertical => widget.verticalOffsetFromRest,
      Axis.horizontal => widget.horizontalOffsetFromRest,
    };
  }

  /// How far the dragged widget is from rest on [axis]: positive down or
  /// right. Without a getter, how far the handed-off drag has moved it.
  double _offsetFromRest(Axis axis) {
    final offset = _offsetGetterFor(axis)?.call() ?? _axisStates[axis]!.travel;
    return offset.abs() < precisionErrorTolerance ? 0 : offset;
  }

  /// Whether movement in [direction] brings the dragged widget back toward
  /// rest. Such movement is dragged before a scrollable moves.
  bool _returnsToRest(AxisDirection direction) {
    final offset = _offsetFromRest(_axisFor(direction));
    return switch (direction) {
      AxisDirection.up || AxisDirection.left => offset > 0,
      AxisDirection.down || AxisDirection.right => offset < 0,
    };
  }

  /// The directions descendant scrollables can't move in now: both ways on an
  /// axis whose drag this detector holds, and toward rest otherwise.
  Set<AxisDirection> _blockedDirections() {
    final axes = dragAxes;
    return {
      for (final direction in AxisDirection.values)
        if (axes.contains(_axisFor(direction)) &&
            (_axisStates[_axisFor(direction)]!.isDragging ||
                _returnsToRest(direction)))
          direction,
    };
  }

  @override
  void dispose() {
    _routing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gestureSettings = MediaQuery.maybeGestureSettingsOf(context);
    final multitouchDragStrategy =
        ScrollConfiguration.of(context).getMultitouchDragStrategy(context);

    // A GestureDetector with the same two drag recognizers, except they skip
    // pointers that went down inside an ExcludeScrollDrag.
    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      // The dragged widget can have moved since the last gesture: route the
      // new one by where it is now, before a scrollable sees its first move.
      child: Listener(
        onPointerDown: (_) => _updateRouting(),
        onPointerPanZoomStart: (_) => _updateRouting(),
        child: RawGestureDetector(
          gestures: {
            if (hasVertical || widget.onVerticalDragDown != null)
              _VerticalDragRecognizer:
                  GestureRecognizerFactoryWithHandlers<_VerticalDragRecognizer>(
                () => _VerticalDragRecognizer(
                  isExcluded: (pointer) => _isExcluded(pointer, Axis.vertical),
                  debugOwner: this,
                ),
                (instance) => instance
                  ..onDown = widget.onVerticalDragDown
                  ..onStart = switch (widget.onVerticalDragStart) {
                    final callback? => (details) => callback(details, false),
                    null => null,
                  }
                  ..onUpdate = switch (widget.onVerticalDragUpdate) {
                    final callback? => (details) => callback(details, false),
                    null => null,
                  }
                  ..onEnd = switch (widget.onVerticalDragEnd) {
                    final callback? => (details) => callback(details, false),
                    null => null,
                  }
                  ..onCancel = widget.onVerticalDragCancel
                  ..multitouchDragStrategy = multitouchDragStrategy
                  ..gestureSettings = gestureSettings,
              ),
            if (hasHorizontal || widget.onHorizontalDragDown != null)
              _HorizontalDragRecognizer: GestureRecognizerFactoryWithHandlers<
                  _HorizontalDragRecognizer>(
                () => _HorizontalDragRecognizer(
                  isExcluded: (pointer) =>
                      _isExcluded(pointer, Axis.horizontal),
                  debugOwner: this,
                ),
                (instance) => instance
                  ..onDown = widget.onHorizontalDragDown
                  ..onStart = switch (widget.onHorizontalDragStart) {
                    final callback? => (details) => callback(details, false),
                    null => null,
                  }
                  ..onUpdate = switch (widget.onHorizontalDragUpdate) {
                    final callback? => (details) => callback(details, false),
                    null => null,
                  }
                  ..onEnd = switch (widget.onHorizontalDragEnd) {
                    final callback? => (details) => callback(details, false),
                    null => null,
                  }
                  ..onCancel = widget.onHorizontalDragCancel
                  ..multitouchDragStrategy = multitouchDragStrategy
                  ..gestureSettings = gestureSettings,
              ),
          },
          child: ValueListenableBuilder<int>(
            valueListenable: _routing,
            builder: (context, _, child) {
              // Read here, not carried by the notifier, so a rebuild from above
              // picks up a dragged widget that moved as well.
              final blockedDirections =
                  _builtBlockedDirections = _blockedDirections();
              final blockedAxes = blockedDirections.map(_axisFor).toSet();

              final parent = ScrollConfiguration.of(context);
              // Always a ScrollDragBehavior, even with nothing blocked: a
              // descendant that copies it (a text field's own scrollable)
              // would otherwise swap between it and the parent's type as a
              // drag starts and ends, and Flutter's wrapped behavior can't
              // compare itself to a different type.
              final behavior = ScrollDragBehavior._(
                parent: parent,
                axes: blockedAxes,
                blockedDirections: blockedDirections,
                owner: this,
              );
              return _ScrollDragBehaviorScope(
                behaviors: [
                  if (blockedDirections.isNotEmpty) behavior,
                  ..._ScrollDragBehaviorScope.of(context),
                ],
                child: ScrollConfiguration(
                  behavior: behavior,
                  child: child!,
                ),
              );
            },
            child: _ScrollDragDetectorScope(
              detectors: _detectors,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }

  bool _onScrollNotification(ScrollNotification notification) {
    // Another axis is for detectors above, if any.
    if (!dragAxes.contains(notification.metrics.axis)) return false;
    // A scrollable inside an ExcludeScrollDrag never hands off to us.
    if (_ScrollDragExclusionScope.excludedAxes(notification.context, this)
        .contains(notification.metrics.axis)) {
      return true;
    }

    switch (notification) {
      case ScrollStartNotification(:final dragDetails, :final metrics):
        final state = _axisStates[metrics.axis]!
          ..scrolling.removeWhere((context) => !context.mounted);
        final leading = metrics.extentBefore <= kTouchSlop;
        final trailing = metrics.extentAfter <= kTouchSlop;
        // Nested scrollables (a NestedScrollView's outer and inner ones)
        // start together: the gesture is at an edge only if all of them are.
        final joining = state.scrolling.isNotEmpty;
        state
          ..scrollStartedAtLeadingEdge =
              leading && (!joining || state.scrollStartedAtLeadingEdge)
          ..scrollStartedAtTrailingEdge =
              trailing && (!joining || state.scrollStartedAtTrailingEdge)
          ..dragStartDetails = dragDetails;
        if (notification.context case final context?) {
          state.scrolling.add(context);
        }
      case ScrollUpdateNotification(
          :final metrics,
          :final dragDetails,
        ):
        final isScrollActuallyDrag =
            dragDetails != null && _isScrollActuallyDrag(metrics, dragDetails);
        if (isScrollActuallyDrag) {
          if (!_axisStates[metrics.axis]!.isDragging) {
            _startDrag(metrics.axis);
          } else {
            _continueDrag(metrics, dragDetails);
          }
        } else if (_axisStates[metrics.axis]!.isDragging &&
            dragDetails != null) {
          // The scrollable has resumed scrolling. End the parent drag while
          // keeping the pointer gesture active.
          _endDrag(metrics.axis);
          _handleDragEnd(metrics.axis, DragEndDetails(), true);
        }
      case OverscrollNotification(
          :final metrics,
          :final dragDetails,
          :final velocity,
        ):
        final isScrollActuallyDrag =
            dragDetails != null && _isScrollActuallyDrag(metrics, dragDetails);
        if (isScrollActuallyDrag) {
          if (!_axisStates[metrics.axis]!.isDragging) {
            _startDrag(metrics.axis);
          } else {
            _continueDrag(metrics, dragDetails);
          }
        } else {
          if (_axisStates[metrics.axis]!.isDragging) {
            // Either the user let go, or the overscroll is part of normal
            // scrolling, not dragging.
            // In both cases, we end the drag, and if the user's gesture is
            // still active, we notify that we will continue scrolling.
            final gestureActive = dragDetails != null;
            _endDrag(metrics.axis);
            _handleDragEnd(
              metrics.axis,
              _dragEndDetails(metrics, velocity),
              gestureActive,
            );
          }
        }

      case final ScrollEndNotification n:
        final axis = n.metrics.axis;
        _axisStates[axis]!.scrolling.remove(n.context);
        if (_axisStates[axis]!.isDragging) {
          _endDrag(axis);
          final state = _axisStates[axis]!;
          final dragSegment = state.dragSegment;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted &&
                !state.isDragging &&
                state.dragSegment == dragSegment) {
              // The user stopped scrolling, so we also end the drag.
              _handleDragEnd(
                axis,
                n.dragDetails ?? DragEndDetails(),
                false,
              );
            }
          });
        }
    }
    // The move may have brought the dragged widget to rest, or away from it.
    _updateRouting();
    return true;
  }

  void _startDrag(Axis axis) {
    _axisStates[axis]!
      ..isDragging = true
      ..travel = 0
      ..dragSegment += 1;
    _updateRouting();
    _handleDragStart(axis);
  }

  void _endDrag(Axis axis) {
    _axisStates[axis]!
      ..isDragging = false
      ..travel = 0
      ..dragSegment += 1;
    _updateRouting();
  }

  /// Passes a move of the handed-off drag on, and gives the gesture back to
  /// the scrollable once the move has brought the dragged widget to rest.
  void _continueDrag(ScrollMetrics metrics, DragUpdateDetails details) {
    final axis = metrics.axis;
    final state = _axisStates[axis]!;
    final delta = details.primaryDelta!;
    final direction = _physicalDirection(axis, delta);
    // Whether this move ends at rest: it heads there, and a gesture on the
    // scrollable can't pull the dragged widget out the other side.
    final stopsAtRest =
        _returnsToRest(direction) && !_leavesRest(metrics, direction);

    var update = details;
    if (_offsetGetterFor(axis) == null) {
      final travel = state.travel + delta;
      if (stopsAtRest && travel.sign == delta.sign) {
        // The pointer went past where the drag began. Stop there, so the
        // dragged widget doesn't overshoot its rest.
        update = _withPrimaryDelta(details, axis, -state.travel);
        state.travel = 0;
      } else {
        state.travel = travel;
      }
    }
    _handleDragUpdate(axis, update);

    if (stopsAtRest && state.isDragging && !_returnsToRest(direction)) {
      _endDrag(axis);
      _handleDragEnd(axis, DragEndDetails(), true);
    }
  }

  static DragUpdateDetails _withPrimaryDelta(
    DragUpdateDetails details,
    Axis axis,
    double primaryDelta,
  ) {
    return DragUpdateDetails(
      sourceTimeStamp: details.sourceTimeStamp,
      delta: switch (axis) {
        Axis.vertical => Offset(0, primaryDelta),
        Axis.horizontal => Offset(primaryDelta, 0),
      },
      primaryDelta: primaryDelta,
      globalPosition: details.globalPosition,
      localPosition: details.localPosition,
      kind: details.kind,
    );
  }

  /// Rebuilds descendant scrollables when the directions they are kept from
  /// moving in have changed.
  void _updateRouting() {
    void update() {
      if (!mounted) return;
      if (!setEquals(_blockedDirections(), _builtBlockedDirections)) {
        _routing.value += 1;
      }
    }

    // Scroll notifications can arrive during layout. Keep routing synchronous,
    // but only notify the builder when the widget tree can be marked dirty.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => update());
    } else {
      update();
    }
  }

  static DragEndDetails _dragEndDetails(
    ScrollMetrics metrics,
    double velocity,
  ) {
    final primaryVelocity = switch (metrics.axisDirection) {
      AxisDirection.up || AxisDirection.left => velocity,
      AxisDirection.down || AxisDirection.right => -velocity,
    };
    final pixelsPerSecond = switch (metrics.axis) {
      Axis.vertical => Offset(0, primaryVelocity),
      Axis.horizontal => Offset(primaryVelocity, 0),
    };

    return DragEndDetails(
      primaryVelocity: primaryVelocity,
      velocity: Velocity(pixelsPerSecond: pixelsPerSecond),
    );
  }

  /// Whether the given scroll metrics and drag details indicate that the user
  /// is trying to drag instead of scroll.
  bool _isScrollActuallyDrag(ScrollMetrics metrics, DragUpdateDetails details) {
    final primaryDelta = details.primaryDelta;
    if (primaryDelta == null || primaryDelta == 0) return false;

    final direction = _physicalDirection(metrics.axis, primaryDelta);
    return _returnsToRest(direction) || _leavesRest(metrics, direction);
  }

  /// Whether a scrollable with [metrics] hands movement in [direction] over,
  /// to pull the dragged widget away from rest.
  bool _leavesRest(ScrollMetrics metrics, AxisDirection direction) {
    final handoff = _handoffFor(direction);
    if (handoff == null) return false;

    // Moving the pointer the way the scrollable's axis runs scrolls it back
    // toward its leading edge.
    final isLeading = direction == metrics.axisDirection;
    final atBoundary =
        isLeading ? metrics.extentBefore == 0 : metrics.extentAfter == 0;
    if (!atBoundary) return false;

    final state = _axisStates[metrics.axis]!;
    return switch (handoff) {
      ScrollDragHandoff.gestureStart => isLeading
          ? state.scrollStartedAtLeadingEdge
          : state.scrollStartedAtTrailingEdge,
      ScrollDragHandoff.continuous => true,
    };
  }

  static AxisDirection _physicalDirection(Axis axis, double primaryDelta) {
    return switch ((axis, primaryDelta < 0)) {
      (Axis.vertical, true) => AxisDirection.up,
      (Axis.vertical, false) => AxisDirection.down,
      (Axis.horizontal, true) => AxisDirection.left,
      (Axis.horizontal, false) => AxisDirection.right,
    };
  }

  static Axis _axisFor(AxisDirection direction) {
    return switch (direction) {
      AxisDirection.up || AxisDirection.down => Axis.vertical,
      AxisDirection.left || AxisDirection.right => Axis.horizontal,
    };
  }

  void _handleDragStart(Axis axis) {
    if (_axisStates[axis]!.dragStartDetails case final details?) {
      if (axis == Axis.vertical) {
        widget.onVerticalDragStart?.call(details, true);
      } else {
        widget.onHorizontalDragStart?.call(details, true);
      }
    }
  }

  void _handleDragUpdate(Axis axis, DragUpdateDetails details) {
    if (axis == Axis.vertical) {
      widget.onVerticalDragUpdate?.call(details, true);
    } else {
      widget.onHorizontalDragUpdate?.call(details, true);
    }
  }

  void _handleDragEnd(Axis axis, DragEndDetails details, bool willScroll) {
    if (axis == Axis.vertical) {
      widget.onVerticalDragEnd?.call(details, willScroll);
    } else {
      widget.onHorizontalDragEnd?.call(details, willScroll);
    }
  }
}

class _AxisDragState {
  bool isDragging = false;
  bool scrollStartedAtLeadingEdge = false;
  bool scrollStartedAtTrailingEdge = false;

  /// How far the handed-off drag has moved the pointer since it began:
  /// positive down or right. Stands in for the dragged widget's offset from
  /// rest when the detector isn't told it.
  double travel = 0;
  int dragSegment = 0;
  DragStartDetails? dragStartDetails;

  /// The scrollables on this axis that have started and not yet ended.
  final scrolling = <BuildContext>{};
}

/// Preserves [ScrollDragDetector] handoff when overriding scroll behavior.
///
/// Use this wrapper when a descendant installs its own [ScrollConfiguration]
/// or passes a behavior directly to a scrollable, such as
/// [CustomScrollView.scrollBehavior]. An unwrapped override can hide the
/// detector's physics and allow its content to keep scrolling during a drag.
///
/// ```dart
/// ScrollConfiguration(
///   behavior: ScrollDragBehavior(
///     parent: const ScrollBehavior().copyWith(scrollbars: false),
///   ),
///   child: ListView.builder(itemBuilder: buildItem),
/// )
/// ```
///
/// Ancestor detectors' drag constraints are applied on top of [parent]'s
/// physics. Other behavior settings are delegated to [parent], except scroll
/// decorations are suppressed on axes currently controlled by a detector.
/// Outside a detector, this delegates to [parent] unchanged. [copyWith] retains
/// this wrapper, including when overriding physics.
class ScrollDragBehavior extends ScrollBehavior {
  /// Wraps [parent] while preserving ancestor detectors' drag constraints.
  const ScrollDragBehavior({required this.parent})
      : _axes = null,
        _blockedDirections = null,
        _owner = null;

  const ScrollDragBehavior._({
    required this.parent,
    required Set<Axis>? axes,
    required Set<AxisDirection>? blockedDirections,
    required _ScrollDragDetectorState? owner,
  })  : _axes = axes,
        _blockedDirections = blockedDirections,
        _owner = owner;

  /// The consumer's scroll behavior, including its physics and input settings.
  final ScrollBehavior parent;

  final Set<Axis>? _axes;
  final Set<AxisDirection>? _blockedDirections;
  final _ScrollDragDetectorState? _owner;

  List<ScrollDragBehavior> _behaviorsOf(BuildContext context) =>
      _axes != null ? [this] : _ScrollDragBehaviorScope.of(context);

  /// The axes this detector's behavior controls for a scrollable at
  /// [context], leaving out those an [ExcludeScrollDrag] in between excludes.
  Set<Axis> _axesAt(BuildContext context) => _axes!.difference(
        _ScrollDragExclusionScope.excludedAxes(
          context,
          _owner,
          listen: true,
        ),
      );

  bool _doesApplyToDetails(BuildContext context, ScrollableDetails details) =>
      _behaviorsOf(context).any(
        (behavior) => behavior
            ._axesAt(context)
            .contains(axisDirectionToAxis(details.direction)),
      );

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    var physics = parent.getScrollPhysics(context);
    for (final behavior in _behaviorsOf(context).reversed) {
      final axes = behavior._axesAt(context);
      if (axes.isEmpty) continue;
      physics = _OverscrollScrollPhysics(
        axes: axes,
        blockedDirections: behavior._blockedDirections!,
        parent: physics,
      );
    }
    return physics;
  }

  @override
  ScrollDragBehavior copyWith({
    bool? scrollbars,
    bool? overscroll,
    Set<PointerDeviceKind>? dragDevices,
    MultitouchDragStrategy? multitouchDragStrategy,
    Set<LogicalKeyboardKey>? pointerAxisModifiers,
    ScrollPhysics? physics,
    TargetPlatform? platform,
    ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior,
  }) =>
      ScrollDragBehavior._(
        parent: parent.copyWith(
          scrollbars: scrollbars,
          overscroll: overscroll,
          dragDevices: dragDevices,
          multitouchDragStrategy: multitouchDragStrategy,
          pointerAxisModifiers: pointerAxisModifiers,
          physics: physics,
          platform: platform,
          keyboardDismissBehavior: keyboardDismissBehavior,
        ),
        axes: _axes,
        blockedDirections: _blockedDirections,
        owner: _owner,
      );

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      _doesApplyToDetails(context, details)
          ? child
          : parent.buildOverscrollIndicator(context, child, details);

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      _doesApplyToDetails(context, details)
          ? child
          : parent.buildScrollbar(context, child, details);

  @override
  Set<PointerDeviceKind> get dragDevices => parent.dragDevices;

  @override
  ScrollViewKeyboardDismissBehavior getKeyboardDismissBehavior(
    BuildContext context,
  ) =>
      parent.getKeyboardDismissBehavior(context);

  @override
  MultitouchDragStrategy getMultitouchDragStrategy(BuildContext context) =>
      parent.getMultitouchDragStrategy(context);

  @override
  TargetPlatform getPlatform(BuildContext context) =>
      parent.getPlatform(context);

  @override
  Set<LogicalKeyboardKey> get pointerAxisModifiers =>
      parent.pointerAxisModifiers;

  @override
  GestureVelocityTrackerBuilder velocityTrackerBuilder(BuildContext context) =>
      parent.velocityTrackerBuilder(context);

  @override
  bool shouldNotify(covariant ScrollBehavior oldDelegate) =>
      oldDelegate is! ScrollDragBehavior ||
      parent.runtimeType != oldDelegate.parent.runtimeType ||
      parent.shouldNotify(oldDelegate.parent) ||
      !setEquals(oldDelegate._axes, _axes) ||
      !setEquals(oldDelegate._blockedDirections, _blockedDirections) ||
      oldDelegate._owner != _owner;
}

class _ScrollDragBehaviorScope extends InheritedWidget {
  const _ScrollDragBehaviorScope({
    required this.behaviors,
    required super.child,
  });

  final List<ScrollDragBehavior> behaviors;

  static List<ScrollDragBehavior> of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_ScrollDragBehaviorScope>()
          ?.behaviors ??
      const [];

  @override
  bool updateShouldNotify(_ScrollDragBehaviorScope oldWidget) =>
      behaviors != oldWidget.behaviors;
}

/// Scroll physics that don't allow moving from the current position and just
/// always send an overscroll notification.
class _OverscrollScrollPhysics extends ScrollPhysics {
  const _OverscrollScrollPhysics({
    required this.axes,
    required this.blockedDirections,
    super.parent,
  });

  final Set<Axis> axes;

  final Set<AxisDirection> blockedDirections;

  @override
  _OverscrollScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _OverscrollScrollPhysics(
      axes: axes,
      blockedDirections: blockedDirections,
      parent: buildParent(ancestor),
    );
  }

  @override
  double applyBoundaryConditions(
    ScrollMetrics position,
    double value,
  ) {
    if (!axes.contains(position.axis)) {
      return super.applyBoundaryConditions(position, value);
    }

    final isRecoveringFromOutOfRangePosition = (position.pixels <
                position.minScrollExtent &&
            value > position.pixels) ||
        (position.pixels > position.maxScrollExtent && value < position.pixels);
    if (isRecoveringFromOutOfRangePosition) {
      return super.applyBoundaryConditions(position, value);
    }

    final direction = value < position.pixels
        ? position.axisDirection
        : flipAxisDirection(position.axisDirection);
    if (!blockedDirections.contains(direction)) {
      return super.applyBoundaryConditions(position, value);
    }

    return value - position.pixels;
  }
}

// Both recognizers skip pointers an ExcludeScrollDrag below marked. There is
// no race with that mark: GestureBinding.dispatchEvent hands a pointer down to
// the cached hit-test path synchronously and deepest first, so the
// exclusion's Listener, being below the detector, has marked the pointer
// before the detector's RawGestureDetector calls addPointer, which asks
// isPointerAllowed (or isPointerPanZoomAllowed for a trackpad). The decision
// is made once, on the down.
class _VerticalDragRecognizer extends VerticalDragGestureRecognizer {
  _VerticalDragRecognizer({required this.isExcluded, super.debugOwner});

  final bool Function(int pointer) isExcluded;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      !isExcluded(event.pointer) && super.isPointerAllowed(event);

  @override
  bool isPointerPanZoomAllowed(PointerPanZoomStartEvent event) =>
      !isExcluded(event.pointer) && super.isPointerPanZoomAllowed(event);
}

class _HorizontalDragRecognizer extends HorizontalDragGestureRecognizer {
  _HorizontalDragRecognizer({required this.isExcluded, super.debugOwner});

  final bool Function(int pointer) isExcluded;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      !isExcluded(event.pointer) && super.isPointerAllowed(event);

  @override
  bool isPointerPanZoomAllowed(PointerPanZoomStartEvent event) =>
      !isExcluded(event.pointer) && super.isPointerPanZoomAllowed(event);
}

/// The [ScrollDragDetector]s above a point in the tree, nearest first.
class _ScrollDragDetectorScope extends InheritedWidget {
  const _ScrollDragDetectorScope({
    required this.detectors,
    required super.child,
  });

  final List<_ScrollDragDetectorState> detectors;

  static List<_ScrollDragDetectorState> of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_ScrollDragDetectorScope>()
          ?.detectors ??
      const [];

  @override
  bool updateShouldNotify(_ScrollDragDetectorScope oldWidget) =>
      !listEquals(detectors, oldWidget.detectors);
}

/// {@template exclude_scroll_drag}
/// Keeps the [ScrollDragDetector]s above it out of drags that start inside
/// [child], so [child] gets them as if no detector were there.
///
/// A [ScrollDragDetector] competes for drags like any [GestureDetector], and
/// its drag usually wins against a pan or drag of its content. Wrap content
/// that needs its own drags in [ExcludeScrollDrag], such as a map or canvas in
/// a sheet, a draggable card on a drawer page, or any content of a route that
/// can be swiped back from anywhere:
///
/// ```dart
/// ScrollDragDetector(
///   // ...
///   child: Column(
///     children: [
///       const SheetHeader(),
///       Expanded(child: ExcludeScrollDrag(child: MapView())),
///     ],
///   ),
/// )
/// ```
///
/// A pointer that goes down inside [child] is never taken by an ancestor
/// [ScrollDragDetector] on the excluded [axes]: neither as its own drag, nor
/// through the handoff of a scrollable inside [child]. Such a scrollable
/// scrolls and overscrolls as if no detector were above it.
///
/// A drag counts as starting inside [child] where [child] is hit, the same
/// way a [GestureDetector] decides: a transparent gap in [child] that doesn't
/// hit-test is not excluded. Give such content a background, or wrap it in a
/// widget that hit-tests its whole area, to exclude all of it.
///
/// It applies to every [ScrollDragDetector] above it, so a drawer page inside
/// a sheet keeps both out. Detectors inside [child] work as usual. Drags that
/// start outside [child] are not affected.
/// {@endtemplate}
class ExcludeScrollDrag extends StatefulWidget {
  /// {@macro exclude_scroll_drag}
  const ExcludeScrollDrag({
    required this.child,
    this.axes = const {Axis.horizontal, Axis.vertical},
    this.excluding = true,
    super.key,
  });

  /// The widget below this widget in the tree.
  final Widget child;

  /// The drag axes ancestor detectors stay out of.
  ///
  /// Exclude only [Axis.horizontal] to keep a horizontally draggable child
  /// while a sheet above it can still be dragged down from it.
  final Set<Axis> axes;

  /// Whether the exclusion applies.
  ///
  /// When false, ancestor detectors treat [child] like any other content.
  final bool excluding;

  @override
  State<ExcludeScrollDrag> createState() => _ExcludeScrollDragState();
}

class _ExcludeScrollDragState extends State<ExcludeScrollDrag> {
  List<_ScrollDragDetectorState> _detectors = const [];

  /// The pointers this exclusion handed to [_detectors], with those detectors.
  final _pointers = <int, List<_ScrollDragDetectorState>>{};

  Set<Axis> get _axes => widget.excluding ? widget.axes : const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _detectors = _ScrollDragDetectorScope.of(context);
  }

  // Not a race: GestureBinding.dispatchEvent delivers a pointer down to the
  // cached hit-test path synchronously, deepest entry first. This Listener is
  // below every detector in _detectors, so it marks the pointer before any of
  // their recognizers is offered it (addPointer -> isPointerAllowed). Moves,
  // ups and cancels follow the same cached path, so _onPointerEnd always sees
  // the end of a pointer marked here, and dispose releases the rest.
  void _onPointerDown(PointerEvent event) {
    final axes = _axes;
    if (axes.isEmpty) return;
    _pointers[event.pointer] = _detectors;
    for (final detector in _detectors) {
      detector._excludePointer(event.pointer, this, axes);
    }
  }

  void _onPointerEnd(PointerEvent event) => _release(event.pointer);

  void _release(int pointer) {
    for (final detector
        in _pointers.remove(pointer) ?? const <_ScrollDragDetectorState>[]) {
      detector._releasePointer(pointer, this);
    }
  }

  @override
  void dispose() {
    _pointers.keys.toList().forEach(_release);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final outer = _ScrollDragExclusionScope.maybeOf(context);
    final axes = _axes;
    final excluded = <_ScrollDragDetectorState, Set<Axis>>{
      ...?outer?.excluded,
      if (axes.isNotEmpty)
        for (final detector in _detectors)
          detector: {...?outer?.excluded[detector], ...axes},
    };
    return Listener(
      onPointerDown: _onPointerDown,
      onPointerPanZoomStart: _onPointerDown,
      onPointerUp: _onPointerEnd,
      onPointerCancel: _onPointerEnd,
      onPointerPanZoomEnd: _onPointerEnd,
      child: _ScrollDragExclusionScope(
        excluded: excluded,
        child: widget.child,
      ),
    );
  }
}

/// Which ancestor detectors are excluded below an [ExcludeScrollDrag], and on
/// which axes.
class _ScrollDragExclusionScope extends InheritedWidget {
  const _ScrollDragExclusionScope({
    required this.excluded,
    required super.child,
  });

  final Map<_ScrollDragDetectorState, Set<Axis>> excluded;

  static _ScrollDragExclusionScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ScrollDragExclusionScope>();

  /// The axes on which [detector] is excluded for content at [context].
  static Set<Axis> excludedAxes(
    BuildContext? context,
    _ScrollDragDetectorState? detector, {
    bool listen = false,
  }) {
    if (context == null || detector == null) return const {};
    final scope = listen
        ? maybeOf(context)
        : context.getInheritedWidgetOfExactType<_ScrollDragExclusionScope>();
    return scope?.excluded[detector] ?? const {};
  }

  @override
  bool updateShouldNotify(_ScrollDragExclusionScope oldWidget) =>
      !_sameExclusions(excluded, oldWidget.excluded);

  static bool _sameExclusions(
    Map<_ScrollDragDetectorState, Set<Axis>> a,
    Map<_ScrollDragDetectorState, Set<Axis>> b,
  ) =>
      a.length == b.length &&
      a.entries.every((entry) => setEquals(b[entry.key], entry.value));
}
