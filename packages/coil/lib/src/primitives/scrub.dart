/// @docImport 'package:coil/slider.dart';
/// @docImport 'package:coil/stepper.dart';
library;

import 'dart:async';

import 'package:coil/src/foundation/haptics.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// A hold or a sideways drag on a [CoilScrubSource]: where the finger is,
/// measured from where the scrub began.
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

  /// How wide the scope was when the scrub started, in logical pixels.
  ///
  /// It is the room a control driven by the scrub grows into, so it can
  /// measure the finger's travel against the size it will have, not the one
  /// it has while it grows: [CoilSlider] moves its whole range across a track
  /// this wide.
  double get extent => _extent;
  double _extent = 0;

  /// The kind of pointer that is scrubbing.
  PointerDeviceKind get kind => _kind;
  PointerDeviceKind _kind = PointerDeviceKind.touch;

  /// The source the scrub started on, as its [CoilScrubSource.tag], or null
  /// when it has none or no scrub is active.
  Object? get tag => _tag;
  Object? _tag;

  void _start(
    PointerDeviceKind kind,
    Object? tag,
    double extent,
    double offset,
  ) {
    _active = true;
    _offset = offset;
    _extent = extent;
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
/// Dragging a source sideways, or holding it still for a moment, starts a
/// scrub; dragging then moves [CoilScrub.offset], until the finger lifts.
/// The finger keeps the scrub even when the source leaves the tree, so a
/// scrub can rebuild the layout around it: put the scope above the part
/// that changes.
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
/// Once the scrub wins, no scroll view or button under the finger takes the
/// pointer back, so a scrub inside a list doesn't scroll it.
///
/// The scope's width is the scrub's [CoilScrub.extent]: put it around the
/// room a scrubbed control grows into.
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

  /// Starts a scrub that counts from [origin], with the finger now at [at].
  void _start({
    required int pointer,
    required Offset origin,
    required Offset at,
    required PointerDeviceKind kind,
    required Object? tag,
    required VoidCallback? onEnd,
  }) {
    if (_pointer != null) _finish();
    _pointer = pointer;
    _originX = origin.dx;
    _onEnd = onEnd;
    final box = context.findRenderObject();
    final extent = box is RenderBox && box.hasSize ? box.size.width : 0.0;
    _scrub._start(kind, tag, extent, at.dx - origin.dx);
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

/// What starts a scrub on a [CoilScrubSource].
enum CoilScrubTrigger {
  /// Holding the source still for a moment. A held button doesn't fire.
  hold,

  /// Dragging the source sideways, at once: the scrub counts from where the
  /// finger went down, so the travel that made it a drag moves the value
  /// too. A tap on the source still taps; a vertical drag still scrolls.
  drag,
}

/// Starts a scrub of the nearest [CoilScrubScope] when [child] is dragged
/// sideways or held still for a moment (see [triggers]).
///
/// The scrub wins over the taps and drags inside [child]: a held button
/// doesn't fire, and a scroll view around it doesn't scroll. A hold plays
/// [CoilHapticEvent.longPress] as the scrub starts.
///
/// Text being edited inside [child] keeps its own drags and long press for
/// selecting: neither starts a scrub while it has focus. Turn the source off
/// with [enabled] for any other case where a hold or a drag should do
/// something else.
class CoilScrubSource extends StatefulWidget {
  /// Creates a source of scrubs around [child].
  const CoilScrubSource({
    required this.child,
    super.key,
    this.onScrubStart,
    this.onScrubEnd,
    this.enabled = true,
    this.triggers = const {CoilScrubTrigger.hold, CoilScrubTrigger.drag},
    this.tag,
    this.holdDuration,
  });

  /// What a hold or a drag starts a scrub on.
  final Widget child;

  /// Called when a hold or a drag turns into a scrub.
  ///
  /// Rebuild the layout here, for example to put a slider driven by the
  /// scope's [CoilScrub] where [child] was.
  final VoidCallback? onScrubStart;

  /// Called when the scrubbing finger lifts or is cancelled, even if this
  /// source has left the tree meanwhile.
  final VoidCallback? onScrubEnd;

  /// Whether a hold or a drag starts a scrub.
  final bool enabled;

  /// What starts a scrub: a hold, a sideways drag, or either.
  final Set<CoilScrubTrigger> triggers;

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
  /// The pointer that went down first, which the scrub follows.
  int? _pointer;
  Offset _down = Offset.zero;
  PointerDeviceKind _kind = PointerDeviceKind.touch;

  _CoilScrubScopeState? get _scope {
    final scope = context
        .getInheritedWidgetOfExactType<_ScrubScopeData>()
        ?.scope;
    assert(scope != null, 'A CoilScrubSource needs a CoilScrubScope above.');
    return scope;
  }

  /// Whether text inside [CoilScrubSource.child] is being edited: its
  /// drags and long press select instead.
  bool get _editing {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null || !mounted) return false;
    if (focused.widget is! EditableText &&
        focused.findAncestorWidgetOfExactType<EditableText>() == null) {
      return false;
    }
    var inside = false;
    focused.visitAncestorElements((e) {
      inside = e == context;
      return !inside;
    });
    return inside;
  }

  void _begin(Offset origin, Offset at, {required bool held}) {
    final pointer = _pointer;
    final scope = _scope;
    if (pointer == null || scope == null) return;
    if (held) unawaited(CoilHaptics.play(context, CoilHapticEvent.longPress));
    scope._start(
      pointer: pointer,
      origin: origin,
      at: at,
      kind: _kind,
      tag: widget.tag,
      onEnd: widget.onScrubEnd,
    );
    widget.onScrubStart?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || widget.triggers.isEmpty) return widget.child;
    final duration = widget.holdDuration;
    return Listener(
      onPointerDown: (e) {
        _pointer = e.pointer;
        _down = e.position;
        _kind = e.kind;
      },
      child: RawGestureDetector(
        gestures: {
          if (widget.triggers.contains(CoilScrubTrigger.hold))
            _ScrubHoldRecognizer:
                GestureRecognizerFactoryWithHandlers<_ScrubHoldRecognizer>(
                  () => _ScrubHoldRecognizer(
                    debugOwner: this,
                    duration: duration,
                    editing: () => _editing,
                  ),
                  (recognizer) => recognizer.onLongPressStart = (d) =>
                      _begin(d.globalPosition, d.globalPosition, held: true),
                ),
          if (widget.triggers.contains(CoilScrubTrigger.drag))
            _ScrubDragRecognizer:
                GestureRecognizerFactoryWithHandlers<_ScrubDragRecognizer>(
                  () => _ScrubDragRecognizer(
                    debugOwner: this,
                    editing: () => _editing,
                  ),
                  // Counted from where the finger went down, with the finger
                  // where the drag was won: the travel that made it a drag
                  // counts too.
                  (recognizer) =>
                      recognizer.onStart = (d) =>
                          _begin(_down, d.globalPosition, held: false),
                ),
        },
        child: widget.child,
      ),
    );
  }
}

/// A long press that stays out of text being edited.
class _ScrubHoldRecognizer extends LongPressGestureRecognizer {
  _ScrubHoldRecognizer({
    required this.editing,
    super.debugOwner,
    super.duration,
  });

  final bool Function() editing;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      !editing() && super.isPointerAllowed(event);
}

/// A sideways drag that stays out of text being edited.
class _ScrubDragRecognizer extends HorizontalDragGestureRecognizer {
  _ScrubDragRecognizer({required this.editing, super.debugOwner});

  final bool Function() editing;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      !editing() && super.isPointerAllowed(event);
}
