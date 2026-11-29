/// @docImport 'package:coil/slider.dart';
/// @docImport 'package:coil/stepper.dart';
library;

import 'dart:async';

import 'package:coil/src/foundation/haptics.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// A hold that turned into a horizontal drag: where the finger is, measured
/// from where it was when the hold began.
///
/// A [CoilScrubScope] owns one and changes it; read it with
/// [CoilScrubScope.of] and hand it to whatever the drag should move, such as
/// [CoilSlider.scrub]. It notifies when a scrub starts, when the finger
/// moves, and when the scrub ends.
class CoilScrub extends ChangeNotifier {
  CoilScrub._();

  /// Whether a hold is being dragged right now.
  bool get active => _active;
  bool _active = false;

  /// How far the finger has moved sideways since the hold began, in logical
  /// pixels: positive to the right, whatever the reading direction.
  ///
  /// It is 0 when the scrub starts and changes only when the finger moves, so
  /// a layout that changes under the finger (a stepper growing into a
  /// slider) doesn't move what the scrub drives.
  double get offset => _offset;
  double _offset = 0;

  /// The kind of pointer that is scrubbing.
  PointerDeviceKind get kind => _kind;
  PointerDeviceKind _kind = PointerDeviceKind.touch;

  /// The source the scrub started on, as its [CoilScrubSource.tag], or null
  /// when it has none or no scrub is active.
  Object? get tag => _tag;
  Object? _tag;

  void _start(PointerDeviceKind kind, Object? tag) {
    _active = true;
    _offset = 0;
    _kind = kind;
    _tag = tag;
    notifyListeners();
  }

  void _move(double offset) {
    if (offset == _offset) return;
    _offset = offset;
    notifyListeners();
  }

  void _end() {
    _active = false;
    _tag = null;
    notifyListeners();
  }
}

/// Owns the scrubs started by the [CoilScrubSource]s below it, and keeps
/// following a scrub's finger while the tree under it changes.
///
/// Holding a source still for a moment starts a scrub; dragging then moves
/// [CoilScrub.offset], until the finger lifts. The finger keeps the scrub even
/// when the source leaves the tree, so a hold can rebuild the layout around
/// it: put the scope above the part that changes.
///
/// ```dart
/// CoilScrubScope(
///   child: Builder(
///     builder: (context) => scrubbing
///         ? CoilSlider(
///             value: weight,
///             onChanged: setWeight,
///             steps: weights,
///             scrub: CoilScrubScope.of(context),
///           )
///         : CoilScrubSource(
///             onScrubStart: () => setState(() => scrubbing = true),
///             onScrubEnd: () => setState(() => scrubbing = false),
///             child: CoilStepper(value: weight, onChanged: setWeight),
///           ),
///   ),
/// )
/// ```
///
/// Once the hold wins, no scroll view or button under the finger takes the
/// pointer back, so a scrub inside a list doesn't scroll it.
class CoilScrubScope extends StatefulWidget {
  /// Creates a scope for the scrubs started below it.
  const CoilScrubScope({required this.child, super.key});

  /// The subtree, with the sources and what they drive.
  final Widget child;

  /// The scrub of the nearest scope.
  ///
  /// Reading it doesn't rebuild on moves; listen to it instead.
  static CoilScrub of(BuildContext context) {
    final scrub = maybeOf(context);
    assert(scrub != null, 'No CoilScrubScope above this widget.');
    return scrub!;
  }

  /// The scrub of the nearest scope, or null without one.
  static CoilScrub? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ScrubScopeData>()?.scope._scrub;

  @override
  State<CoilScrubScope> createState() => _CoilScrubScopeState();
}

class _CoilScrubScopeState extends State<CoilScrubScope> {
  final _scrub = CoilScrub._();

  /// The pointer that scrubs, null while none does.
  int? _pointer;
  double _originX = 0;

  /// What the source that started the scrub wants to hear when it ends.
  VoidCallback? _onEnd;

  void _start({
    required int pointer,
    required Offset at,
    required PointerDeviceKind kind,
    required Object? tag,
    required VoidCallback? onEnd,
  }) {
    if (_pointer != null) _finish();
    _pointer = pointer;
    _originX = at.dx;
    _onEnd = onEnd;
    _scrub._start(kind, tag);
  }

  void _finish() {
    if (_pointer == null) return;
    _pointer = null;
    final onEnd = _onEnd;
    _onEnd = null;
    _scrub._end();
    onEnd?.call();
  }

  @override
  void dispose() {
    _pointer = null;
    _scrub.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    // The scope sees every pointer that went down inside it for as long as
    // it is pressed, whatever is built under it meanwhile: pointer events
    // follow the hit test of their down.
    onPointerMove: (e) {
      if (e.pointer == _pointer) _scrub._move(e.position.dx - _originX);
    },
    onPointerUp: (e) {
      if (e.pointer == _pointer) _finish();
    },
    onPointerCancel: (e) {
      if (e.pointer == _pointer) _finish();
    },
    child: _ScrubScopeData(scope: this, child: widget.child),
  );
}

class _ScrubScopeData extends InheritedWidget {
  const _ScrubScopeData({required this.scope, required super.child});

  final _CoilScrubScopeState scope;

  @override
  bool updateShouldNotify(_ScrubScopeData old) => old.scope != scope;
}

/// Starts a scrub of the nearest [CoilScrubScope] when [child] is held still
/// for a moment.
///
/// The hold wins over the taps and drags inside [child]: a held button
/// doesn't fire, and a scroll view around it doesn't scroll. It plays
/// [CoilHapticEvent.longPress] as the scrub starts.
///
/// Text being edited inside [child] keeps its own long press for selecting.
/// Turn the source off with [enabled] for any other case where a hold should
/// do something else.
class CoilScrubSource extends StatefulWidget {
  /// Creates a source of scrubs around [child].
  const CoilScrubSource({
    required this.child,
    super.key,
    this.onScrubStart,
    this.onScrubEnd,
    this.enabled = true,
    this.tag,
    this.holdDuration,
  });

  /// What holding starts a scrub on.
  final Widget child;

  /// Called when a hold turns into a scrub, before any movement counts.
  ///
  /// Rebuild the layout here, for example to put a slider driven by the
  /// scope's [CoilScrub] where [child] was.
  final VoidCallback? onScrubStart;

  /// Called when the scrubbing finger lifts or is cancelled, even if this
  /// source has left the tree meanwhile.
  final VoidCallback? onScrubEnd;

  /// Whether a hold starts a scrub.
  final bool enabled;

  /// Tells this source's scrubs apart from other sources' in the same
  /// scope, as [CoilScrub.tag].
  final Object? tag;

  /// How long the finger has to stay still; the platform's long press
  /// duration when null.
  final Duration? holdDuration;

  @override
  State<CoilScrubSource> createState() => _CoilScrubSourceState();
}

class _CoilScrubSourceState extends State<CoilScrubSource> {
  /// The pointer that went down first, which the hold follows.
  int? _pointer;
  PointerDeviceKind _kind = PointerDeviceKind.touch;

  void _start(LongPressStartDetails details) {
    final pointer = _pointer;
    final scope = context
        .getInheritedWidgetOfExactType<_ScrubScopeData>()
        ?.scope;
    assert(scope != null, 'A CoilScrubSource needs a CoilScrubScope above.');
    if (pointer == null || scope == null) return;
    unawaited(CoilHaptics.play(context, CoilHapticEvent.longPress));
    scope._start(
      pointer: pointer,
      at: details.globalPosition,
      kind: _kind,
      tag: widget.tag,
      onEnd: widget.onScrubEnd,
    );
    widget.onScrubStart?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final duration = widget.holdDuration;
    return Listener(
      onPointerDown: (e) {
        _pointer = e.pointer;
        _kind = e.kind;
      },
      child: RawGestureDetector(
        gestures: {
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(
                  debugOwner: this,
                  duration: duration,
                ),
                (recognizer) => recognizer.onLongPressStart = _start,
              ),
        },
        child: widget.child,
      ),
    );
  }
}
