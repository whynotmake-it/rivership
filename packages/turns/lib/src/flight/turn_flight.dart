import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';
import 'package:turns/src/flight/text_layout.dart';

/// Text that flies to wherever its [id] shows up next.
///
/// When a [TurnFlight] gives up its [id], because it is built with another
/// one or leaves the tree, and a [TurnFlight] with that [id] is built in the
/// same frame or shortly after, the text of the first flies into the second
/// on a Motor spring. Each word flies from where it was laid out to where it
/// is laid out now, so words reflow into their new lines, and its style
/// lerps from one to the other.
///
/// Wrap any editor, and give it the id its text will be sent as:
///
/// ```dart
/// TurnFlight(
///   id: draftId,
///   child: TextField(controller: draft),
/// )
/// ```
///
/// When the message is sent, give it the draft's id and start a new draft,
/// clearing the editor in the same frame:
///
/// ```dart
/// setState(() {
///   messages.add(Message(id: draftId, text: draft.text));
///   draftId = newId();
///   draft.clear();
/// });
/// ```
///
/// And wrap the message's text with the same id. Wrap what flies along with
/// the text, such as its bubble, in a [TurnFlightCarrier]:
///
/// ```dart
/// TurnFlightCarrier.builder(
///   builder: (context, progress, child) => FadeTransition(
///     opacity: progress,
///     child: Bubble(child: child),
///   ),
///   child: TurnFlight(id: message.id, child: Text(message.text)),
/// )
/// ```
///
/// ## What flies
///
/// The text of an editor below the [TurnFlight] that leaves, or else of
/// every paragraph below it at any depth, flies into the paragraphs or
/// editor below the one it lands on. A [TurnFlight] inside another keeps its
/// text to itself. Characters are paired in order, so text that the message
/// renders differently, such as markdown without its syntax, still flies:
/// what only one side has fades. Obscured text never flies.
///
/// While text lands, the [TurnFlight] hides everything it wraps, so wrap
/// only the text. Its decoration either stays where it is laid out, or flies
/// along inside a [TurnFlightCarrier].
///
/// Inside a carrier, the [TurnFlight] also takes the size of the text where
/// it left, and springs from there to the size of its child, each dimension
/// on its own. Its child is laid out as always and only its box changes, so
/// whatever surrounds it in the carrier, such as a bubble, a timestamp below
/// the text or an avatar beside it, follows through its own layout. The
/// size stays within the constraints the [TurnFlight] is given, and its
/// intrinsic dimensions follow it.
///
/// Text only flies when a [TurnFlight] gives up its id. It lands on the
/// newest [TurnFlight] with that id, which may have held it all along, such
/// as a message whose edited text flies back into it, if one is laid out
/// within a few frames, and else fades where it left. Key the items of a
/// list by their ids, so that no [TurnFlight] takes over the id of its
/// neighbor when an item is added.
///
/// ## Where it flies
///
/// The text flies in the nearest [Overlay] of the one it leaves, above
/// everything. It flies inside the frame of the [TurnFlightCarrier] it lands
/// in, or of the [TurnFlight] itself without one: when a list scrolls or a
/// layout moves the destination mid-flight, the words move along with it.
/// Once a word has entered the scroll views around its destination, they
/// clip it, as they clip the destination. While reduced motion is on,
/// nothing flies.
class TurnFlight extends StatefulWidget {
  /// Makes [child]'s text fly to the next [TurnFlight] with [id].
  const TurnFlight({
    required this.id,
    required this.child,
    this.motion = defaultMotion,
    super.key,
  });

  /// The default [motion]: a smooth spring without bounce.
  static const Motion defaultMotion = CupertinoMotion.smooth();

  /// The identity the text flies by, compared with `==`.
  final Object id;

  /// The text, usually a [Text] or an editor.
  final Widget child;

  /// The motion of text landing here.
  final Motion motion;

  @override
  State<TurnFlight> createState() => _TurnFlightState();
}

class _TurnFlightState extends State<TurnFlight> {
  _RenderTurnFlight? _box;
  OverlayState? _overlay;
  _TurnFlightCarrierState? _carrier;
  var _reduceMotion = false;
  var _registered = false;

  /// The flight landing here.
  _Flight? _landing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Read now: a widget that leaves the tree can't look up anymore.
    _overlay = Overlay.maybeOf(context);
    final carrier = context
        .dependOnInheritedWidgetOfExactType<_CarrierScope>()
        ?.state;
    if (!identical(carrier, _carrier)) {
      final landing = _landing;
      _carrier?._end(this);
      _carrier = carrier;
      if (landing != null) carrier?._begin(this, landing);
      _box?.markNeedsLayout();
    }
    // Registered once the carrier is known, as text may land right away.
    if (!_registered) {
      _registered = true;
      _registry.add(widget.id, this);
    }
  }

  @override
  void didUpdateWidget(TurnFlight oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id == widget.id) return;
    _registry.remove(oldWidget.id, this);
    // The editor below hasn't rebuilt yet, as the tree builds from the top:
    // its text is still the one that was painted.
    _depart(oldWidget.id);
    _registry.add(widget.id, this);
  }

  @override
  void deactivate() {
    _registry.remove(widget.id, this);
    // Its text only flies to a TurnFlight that holds or takes its id in this
    // frame: a message that a lazy list drops as it scrolls away goes
    // nowhere. Until the frame ends, its text keeps its layout.
    final id = widget.id;
    if (_registry.siteFor(id) != null) {
      _depart(id);
    } else {
      _registry.hold(id, this, () => _depart(id));
    }
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    // Moved with a global key: it didn't leave.
    _registry
      ..unhold(this)
      ..cancelFrom(this)
      ..add(widget.id, this);
  }

  @override
  void dispose() {
    // The frame it left in is over: nothing took its id.
    _registry.unhold(this);
    _box?.ghost = null;
    super.dispose();
  }

  void _depart(Object id) {
    final box = _box;
    final overlay = _overlay;
    if (box == null || overlay == null || _reduceMotion || !box.hasSize) {
      return;
    }
    final transform = _paintedTransform(box);
    if (transform == null) return;
    final layout = TextLayout.capture(box);
    if (layout.isEmpty) return;
    final flight = _Flight(
      id: id,
      from: layout,
      fromTransform: transform,
      overlay: overlay,
      source: this,
    );
    // Until the flight's overlay entry paints, the text stays where it was:
    // painted by the box it left, or else by the one it lands on.
    if (box.attached) {
      box.ghost = flight;
      flight._sourceGhost = true;
    }
    _registry.depart(flight);
  }

  void _beginLanding(_Flight flight) {
    _landing = flight;
    _box
      ?..hidden = true
      ..markNeedsLayout();
    _carrier?._begin(this, flight);
  }

  void _endLanding(_Flight flight) {
    if (!identical(_landing, flight)) return;
    _landing = null;
    _box
      ?..hidden = false
      ..markNeedsLayout();
    _carrier?._end(this);
  }

  /// The text landing here moved on.
  void _progressed() {
    _carrier?._changed();
    if (_carrier != null) _box?.markNeedsLayout();
  }

  /// The size of the box while text lands in it, or null when it takes its
  /// child's.
  Size? get _landingSize => _landing?._sizeOf(this);

  @override
  Widget build(BuildContext context) {
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return _TurnFlightBox(
      state: this,
      hidden: _landing != null,
      child: widget.child,
    );
  }
}

/// What flies along with the text of the [TurnFlight] below it, such as the
/// bubble of a message.
///
/// While text lands in the [TurnFlight] below it, the carrier is painted
/// away from its place, so that it surrounds the text where the text left,
/// and closes in with the words, while the [TurnFlight] springs from the
/// size of that text to its own. The carrier lays out around it as it
/// grows, so any widget can be the bubble. Hit testing sees the carrier
/// where it is laid out.
///
/// Its child animates in with [TurnFlightCarrier.of], or with the progress
/// that [TurnFlightCarrier.builder] hands its builder. It runs from 0 where
/// the text left to 1 where it landed, and is 1 while nothing lands:
///
/// ```dart
/// TurnFlightCarrier(
///   child: MyBubble(
///     child: TurnFlight(id: message.id, child: Text(message.text)),
///   ),
/// )
///
/// // Deep inside MyBubble:
/// FadeTransition(opacity: TurnFlightCarrier.of(context), child: …)
/// ```
///
/// A carrier carries one [TurnFlight] at a time.
class TurnFlightCarrier extends StatefulWidget {
  /// Carries [child], whose widgets read the progress with
  /// [TurnFlightCarrier.of].
  const TurnFlightCarrier({required Widget this.child, super.key})
    : builder = null;

  /// Carries what [builder] builds around [child], with the progress of the
  /// text landing in it.
  ///
  /// [builder] runs once, not every frame: animate with the progress as an
  /// [Animation], such as with a [FadeTransition] or a [ScaleTransition].
  /// [child] is handed to it as is, and usually holds the [TurnFlight].
  const TurnFlightCarrier.builder({
    required ValueWidgetBuilder<Animation<double>> this.builder,
    this.child,
    super.key,
  });

  /// What flies along, or what [builder] builds around.
  final Widget? child;

  /// Builds what flies along, with the progress of the text landing in it.
  final ValueWidgetBuilder<Animation<double>>? builder;

  /// The progress of the text landing in the nearest [TurnFlightCarrier]
  /// around [context]: 0 where the text left, 1 once it landed, and 1 while
  /// nothing lands.
  ///
  /// It follows a spring, so it can overshoot 1 before it settles; clamp it
  /// where that matters, such as for an opacity.
  ///
  /// Throws when there is no [TurnFlightCarrier] around [context]; see
  /// [maybeOf].
  static Animation<double> of(BuildContext context) {
    final progress = maybeOf(context);
    if (progress != null) return progress;
    throw FlutterError.fromParts([
      ErrorSummary(
        'TurnFlightCarrier.of() was called with a context that has no '
        'TurnFlightCarrier around it.',
      ),
      ErrorHint(
        'Call TurnFlightCarrier.maybeOf() where there may be none. Within '
        'the builder of TurnFlightCarrier.builder, use the progress it is '
        'given instead.',
      ),
      context.describeElement('The context used was'),
    ]);
  }

  /// [of], or null when there is no [TurnFlightCarrier] around [context].
  static Animation<double>? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_CarrierScope>()
      ?.state
      ._progress;

  @override
  State<TurnFlightCarrier> createState() => _TurnFlightCarrierState();
}

class _TurnFlightCarrierState extends State<TurnFlightCarrier> {
  final _progress = _CarrierProgress();
  _RenderCarrier? _box;

  /// The [TurnFlight] text lands in, and its flight.
  _TurnFlightState? _site;
  _Flight? _flight;

  /// Whether the child is hidden until what reads [_progress] has learned
  /// that text lands, which it can't while the tree builds.
  var _hidden = false;
  var _publishScheduled = false;

  void _begin(_TurnFlightState site, _Flight flight) {
    assert(
      _site == null || identical(_site, site) || !_site!.mounted,
      'A TurnFlightCarrier carries one TurnFlight at a time, but text landed '
      'in two TurnFlights below it at once.',
    );
    _site = site;
    _flight = flight;
    _changed();
  }

  void _end(_TurnFlightState site) {
    if (!identical(_site, site)) return;
    _site = null;
    _flight = null;
    _changed();
  }

  /// The progress, or where the carrier is painted, changed.
  void _changed() {
    final box = _box;
    if (box != null && box.attached) box.markNeedsPaint();
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      _publish();
      return;
    }
    // Listeners may rebuild, which they can't while the tree builds: tell
    // them as the next frame begins. Text that starts to land meanwhile is
    // still where it left, so the child just stays hidden for this frame.
    if (_flight != null && _progress.status == AnimationStatus.completed) {
      _hidden = true;
    }
    if (_publishScheduled) return;
    _publishScheduled = true;
    binding.scheduleFrameCallback((_) {
      _publishScheduled = false;
      if (mounted) _publish();
    });
  }

  void _publish() {
    final flight = _flight;
    if (_hidden) {
      _hidden = false;
      final box = _box;
      if (box != null && box.attached) box.markNeedsPaint();
    }
    _progress._set(flight?._carrierProgress ?? 1, landing: flight != null);
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final builder = widget.builder;
    return _CarrierScope(
      state: this,
      child: _CarrierBox(
        state: this,
        child: builder == null
            ? widget.child!
            : builder(context, _progress, widget.child),
      ),
    );
  }
}

class _CarrierScope extends InheritedWidget {
  const _CarrierScope({required this.state, required super.child});

  final _TurnFlightCarrierState state;

  @override
  bool updateShouldNotify(_CarrierScope oldWidget) =>
      !identical(state, oldWidget.state);
}

/// The progress of the text landing in a [TurnFlightCarrier].
class _CarrierProgress extends Animation<double>
    with
        AnimationEagerListenerMixin,
        AnimationLocalListenersMixin,
        AnimationLocalStatusListenersMixin {
  var _value = 1.0;
  var _status = AnimationStatus.completed;

  @override
  double get value => _value;

  @override
  AnimationStatus get status => _status;

  void _set(double value, {required bool landing}) {
    final status = landing
        ? AnimationStatus.forward
        : AnimationStatus.completed;
    if (value != _value) {
      _value = value;
      notifyListeners();
    }
    if (status != _status) {
      _status = status;
      notifyStatusListeners(status);
    }
  }

  @override
  void dispose() {
    clearListeners();
    clearStatusListeners();
    super.dispose();
  }
}

/// The transform from [box] to global coordinates as it was last painted.
///
/// A box that just left the tree has no parent anymore, but the layers
/// it was composited in last frame still lead to the root.
Matrix4? _paintedTransform(_RenderTurnFlight box) {
  if (box.attached) return box.getTransformTo(null);
  final layer = box.compositedLayer;
  if (layer is! OffsetLayer || !layer.attached) return null;
  final chain = <Layer>[];
  for (Layer? node = layer; node != null; node = node.parent) {
    chain.add(node);
  }
  final transform = Matrix4.identity();
  // As getTransformTo(null), leave out the root's transform to physical
  // pixels.
  for (var i = chain.length - 2; i > 0; i--) {
    (chain[i] as ContainerLayer).applyTransform(chain[i - 1], transform);
  }
  return transform..translateByDouble(layer.offset.dx, layer.offset.dy, 0, 1);
}

final _registry = _Registry();

/// The mounted [TurnFlight]s by id, and the flights looking for one.
class _Registry {
  final _sites = <Object, List<_TurnFlightState>>{};
  final _flights = <Object, _Flight>{};

  /// Departures of [TurnFlight]s that left the tree this frame, which fly
  /// once a [TurnFlight] takes their id before the frame ends, when they are
  /// disposed.
  final _held = <Object, (_TurnFlightState, VoidCallback)>{};

  void add(Object id, _TurnFlightState site) {
    (_sites[id] ??= []).add(site);
    if (_held.remove(id) case (_, final depart)?) {
      depart();
      return;
    }
    _flights[id]?._offer(site);
  }

  void hold(Object id, _TurnFlightState source, VoidCallback depart) {
    if (_held.isEmpty) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _held.clear());
    }
    _held[id] = (source, depart);
  }

  void unhold(_TurnFlightState source) =>
      _held.removeWhere((_, held) => identical(held.$1, source));

  void remove(Object id, _TurnFlightState site) {
    final sites = _sites[id];
    if (sites == null) return;
    sites.remove(site);
    if (sites.isEmpty) _sites.remove(id);
    _flights[id]?._lose(site);
  }

  /// The newest site with [id], or null.
  _TurnFlightState? siteFor(Object id) => _sites[id]?.lastOrNull;

  void depart(_Flight flight) {
    _flights.remove(flight.id)?._cancel();
    _flights[flight.id] = flight;
    flight._start();
    if (siteFor(flight.id) case final site?) flight._offer(site);
  }

  void cancelFrom(_TurnFlightState source) {
    for (final flight in _flights.values.toList()) {
      if (identical(flight.source, source)) flight._cancel();
    }
  }

  void finished(_Flight flight) {
    if (identical(_flights[flight.id], flight)) _flights.remove(flight.id);
  }
}

enum _Phase { waiting, flying, fading, done }

final _progress = Track<double>(
  MotionConverter.single,
  initial: 0,
  debugLabel: 'TurnFlight.progress',
);
final _opacity = Track<double>(
  MotionConverter.single,
  initial: 1,
  debugLabel: 'TurnFlight.opacity',
);

/// The size of the destination's box, inside a carrier.
final _size = Track<Size>(
  MotionConverter.size,
  initial: Size.zero,
  debugLabel: 'TurnFlight.size',
);

/// How far from its place the destination's carrier is painted.
final _shift = Track<Offset>(
  MotionConverter.offset,
  initial: Offset.zero,
  debugLabel: 'TurnFlight.shift',
);

/// How long text waits for a place to land after it left.
final _wait = Track<double>(
  MotionConverter.single,
  initial: 0,
  debugLabel: 'TurnFlight.wait',
);
const _waitMotion = Motion.linear(Duration(milliseconds: 300));
const _fadeMotion = CupertinoMotion.smooth(
  duration: Duration(milliseconds: 250),
);

/// One flight of text, from the moment it left until it landed or faded.
///
/// It lives in its own [OverlayEntry], which owns its controller, so it
/// outlives the [TurnFlight] it left.
class _Flight {
  _Flight({
    required this.id,
    required this.from,
    required this.fromTransform,
    required this.overlay,
    required this.source,
  }) : _scene = TextFlightScene.pair(from, null),
       _leftSize = MatrixUtils.transformRect(fromTransform, from.bounds).size;

  final Object id;

  /// The text, in the source's coordinates.
  final TextLayout from;

  /// From the source's coordinates to global ones, as last painted.
  final Matrix4 fromTransform;

  final OverlayState overlay;

  /// The [TurnFlight] it left, while it may still paint the text.
  _TurnFlightState? source;

  /// Whether [source] paints the text until the overlay entry does.
  var _sourceGhost = false;

  /// Where it lands.
  _TurnFlightState? _site;
  TextLayout? _to;
  TextFlightScene _scene;

  /// From the source's coordinates to those of the frame the text flies in,
  /// fixed once the text knows where it lands, so that the place it left
  /// moves along with that frame.
  Matrix4? _fromInFrame;

  /// From the source's coordinates to the destination's, as last seen.
  Matrix4? _fromToSite;

  /// The size of the text where it left, on screen.
  final Size _leftSize;

  /// Whether the size and shift tracks carry the destination's box and its
  /// carrier, which they do once the text knows where it lands in a carrier.
  var _carried = false;

  /// The size of its child that the destination's box springs to.
  Size? _sizeTarget;

  /// The destination's transform to global coordinates when it was last
  /// seen, so a flight whose destination left fades where it was.
  Matrix4? _siteTransform;
  Rect? _viewport;

  var _phase = _Phase.waiting;
  OverlayEntry? _entry;
  _FlightViewState? _view;

  TrackController? get _controller => _view?._controller;

  /// How far the text has come, for the carrier it lands in.
  double get _carrierProgress =>
      _phase == _Phase.flying ? _controller?.value(_progress) ?? 0 : 0;

  void _start() {
    // The overlay can't rebuild while the tree builds: show the flight as
    // the next frame begins, and until then, the text is painted where it
    // left.
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      if (_phase == _Phase.done) return;
      if (!overlay.mounted) return _finish();
      final entry = _entry = OverlayEntry(
        builder: (context) => _FlightView(flight: this),
      );
      overlay.insert(entry);
      _clearGhost();
      final box = _site?._box;
      if (box != null && box.attached) box.markNeedsPaint();
    });
  }

  void _clearGhost() {
    final box = source?._box;
    if (box != null && identical(box.ghost, this)) box.ghost = null;
    source = null;
    _sourceGhost = false;
  }

  /// This flight, while the destination paints its text where it left,
  /// because the box it left is gone and the overlay entry isn't showing
  /// yet.
  _Flight? get _ghostOnSite =>
      _entry == null && _phase != _Phase.done && !_sourceGhost ? this : null;

  void _offer(_TurnFlightState site) {
    if (_phase == _Phase.done || _phase == _Phase.fading) return;
    final current = _site;
    if (identical(current, site)) return;
    if (current != null && current.mounted) return;
    _site = site;
    _to = null;
    _fromInFrame = null;
    _carried = false;
    site._beginLanding(this);
    if (_phase == _Phase.flying) _phase = _Phase.waiting;
  }

  void _lose(_TurnFlightState site) {
    if (!identical(_site, site)) return;
    _site = null;
    _to = null;
    _fromInFrame = null;
    _carried = false;
    site._endLanding(this);
    if (_phase == _Phase.done) return;
    if (_registry.siteFor(id) case final other?) {
      _offer(other);
      return;
    }
    if (_phase == _Phase.flying) _fadeOut();
  }

  void _cancel() {
    _clearGhost();
    _finish();
  }

  void _attach(_FlightViewState view) {
    _view = view;
    view._controller
      ..addListener(_tick)
      ..addStatusListener(_onStatus)
      ..animate([
        _wait([const TrackStep.to(1, motion: _waitMotion)]),
      ]);
    // The destination was usually laid out in the frame the text left.
    _resolve();
  }

  void _detach(_FlightViewState view) {
    if (!identical(_view, view)) return;
    view._controller
      ..removeListener(_tick)
      ..removeStatusListener(_onStatus);
    _view = null;
    // The overlay went away mid-flight.
    _finish();
  }

  void _tick() {
    if (_phase == _Phase.waiting) _resolve();
    _retarget();
    _site?._progressed();
  }

  /// Captures where the text lands, once the destination is laid out, and
  /// flies there.
  void _resolve() {
    final site = _site;
    final box = site?._box;
    final controller = _controller;
    if (site == null || box == null || controller == null) return;
    if (!box.attached || !box.hasSize) return;
    final to = TextLayout.capture(box);
    if (to.isEmpty) return;
    _to = to;
    _fromInFrameNow();
    _scene.dispose();
    _scene = TextFlightScene.pair(from, to);
    _phase = _Phase.flying;
    final motion = site.widget.motion;
    final carrier = _laidOut(site._carrier?._box);
    final toSite = Matrix4.tryInvert(box.getTransformTo(null));
    if (carrier != null && toSite != null) {
      // The box starts around the text where it left, in its own
      // coordinates, and its carrier where that box is.
      final left = MatrixUtils.transformRect(
        toSite.multiplied(fromTransform),
        from.bounds,
      );
      _carried = true;
      _sizeTarget = box.naturalSize;
      controller
        ..set([
          _size.value(left.size),
          _shift.value(_leftShift(box, carrier)),
        ])
        ..animate([
          _progress([TrackStep.to(1, motion: motion)]),
          _size([TrackStep.to(_sizeTarget!, motion: motion)]),
          _shift([TrackStep.to(Offset.zero, motion: motion)]),
        ]);
    } else {
      controller.animate([
        _progress([TrackStep.to(1, motion: motion)]),
      ]);
    }
  }

  /// Springs the destination's box to the size of its child anew when that
  /// changed, keeping its velocity.
  void _retarget() {
    final box = _laidOut(_site?._box);
    final controller = _controller;
    if (!_carried || box == null || controller == null) return;
    final target = box.naturalSize;
    if (target == _sizeTarget) return;
    _sizeTarget = target;
    controller.animate([
      _size([TrackStep.to(target, motion: _site!.widget.motion)]),
    ]);
  }

  /// The size of [site]'s box while text lands in it, or null when it takes
  /// its child's.
  Size? _sizeOf(_TurnFlightState site) {
    if (!identical(site, _site) || site._carrier == null) return null;
    if (_phase != _Phase.waiting && _phase != _Phase.flying) return null;
    final controller = _controller;
    if (_carried && controller != null) return controller.value(_size);
    // Until it knows where it lands: the size of the text where it left.
    return _leftSize;
  }

  void _onStatus(AnimationStatus status) {
    final controller = _controller;
    if (controller == null || controller.status.isAnimating) return;
    switch (_phase) {
      case _Phase.waiting:
        _fadeOut();
      case _Phase.flying:
        _finish();
      case _Phase.fading:
        _finish();
      case _Phase.done:
        break;
    }
  }

  void _fadeOut() {
    _phase = _Phase.fading;
    final site = _site;
    _site = null;
    site?._endLanding(this);
    _controller?.animate([
      _opacity([const TrackStep.to(0, motion: _fadeMotion)]),
    ]);
  }

  void _finish() {
    if (_phase == _Phase.done) return;
    _phase = _Phase.done;
    _registry.finished(this);
    _clearGhost();
    final site = _site;
    _site = null;
    site?._endLanding(this);
    final entry = _entry;
    _entry = null;
    if (entry != null) {
      // Not while the tree builds, which may be why the flight ends.
      final binding = SchedulerBinding.instance;
      if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
        binding.addPostFrameCallback((_) => _remove(entry));
      } else {
        _remove(entry);
      }
    } else {
      _scene.dispose();
    }
  }

  void _remove(OverlayEntry entry) {
    entry
      ..remove()
      ..dispose();
    _scene.dispose();
  }

  static B? _laidOut<B extends RenderBox>(B? box) =>
      box != null && box.attached && box.hasSize ? box : null;

  /// The box whose frame the text flies in: the destination's carrier, or
  /// else the destination.
  RenderBox? get _frame {
    final site = _site;
    return _laidOut(site?._carrier?._box) ?? _laidOut(site?._box);
  }

  /// [_fromInFrame], fixed now if it isn't yet.
  Matrix4? _fromInFrameNow() {
    if (_fromInFrame case final fixed?) return fixed;
    final frame = _frame;
    if (frame == null) return null;
    final toFrame = Matrix4.tryInvert(frame.getTransformTo(null));
    if (toFrame == null) return null;
    return _fromInFrame = toFrame.multiplied(fromTransform);
  }

  /// How far from its place the carrier of the destination [site] is
  /// painted: from around the text where it left, to its place.
  Offset _carrierOffset(_TurnFlightState site, RenderBox carrier) {
    if (!identical(site, _site)) return Offset.zero;
    final controller = _controller;
    if (_carried && controller != null) return controller.value(_shift);
    final box = _laidOut(site._box);
    return box == null ? Offset.zero : _leftShift(box, carrier);
  }

  /// How far the [carrier] is moved so that the destination's [box] in it is
  /// centered on the text where it left.
  Offset _leftShift(RenderBox box, RenderBox carrier) {
    final fromInFrame = _fromInFrameNow();
    if (fromInFrame == null) return Offset.zero;
    final left = MatrixUtils.transformRect(fromInFrame, from.bounds);
    final lands = MatrixUtils.transformRect(
      box.getTransformTo(carrier),
      Offset.zero & box.size,
    );
    return left.center - lands.center;
  }

  /// From the destination's coordinates to global ones, now, or as last
  /// seen while it can't be measured. Null until the text knows where it
  /// lands.
  Matrix4? _siteTransformNow() {
    if (_to == null) return _siteTransform;
    return _siteTransform =
        _laidOut(_site?._box)?.getTransformTo(null) ?? _siteTransform;
  }

  /// From the source's coordinates to the destination's, now, or as last
  /// seen.
  Matrix4 _fromToSiteNow(Matrix4 siteInverse) {
    final frame = _frame;
    final fromInFrame = _fromInFrameNow();
    if (frame != null && fromInFrame != null && _laidOut(_site?._box) != null) {
      return _fromToSite = siteInverse
          .multiplied(frame.getTransformTo(null))
          .multiplied(fromInFrame);
    }
    return _fromToSite ?? siteInverse.multiplied(fromTransform);
  }

  void _paint(Canvas canvas) {
    final controller = _controller;
    final overlayBox = overlay.context.findRenderObject();
    if (controller == null || overlayBox is! RenderBox) return;
    final toOverlay = Matrix4.tryInvert(overlayBox.getTransformTo(null));
    if (toOverlay == null) return;
    final opacity = controller.value(_opacity);
    final siteTransform = _siteTransformNow();
    final siteInverse = siteTransform == null
        ? null
        : Matrix4.tryInvert(siteTransform);
    canvas.save();
    if (siteTransform == null || siteInverse == null) {
      canvas.transform(toOverlay.multiplied(fromTransform).storage);
      _scene.paint(canvas, t: 0, opacity: opacity);
    } else {
      _matchSize();
      final fromToSite = _fromToSiteNow(siteInverse);
      canvas.transform(toOverlay.multiplied(siteTransform).storage);
      _scene.paint(
        canvas,
        t: controller.value(_progress),
        fromToCanvas: fromToSite,
        fromScale: fromToSite.getMaxScaleOnAxis(),
        opacity: opacity,
        viewport: _viewportNow(siteInverse),
      );
    }
    canvas.restore();
  }

  /// Where the destination can be seen through the scroll views around it,
  /// in its coordinates, or as last seen once it is gone.
  Rect? _viewportNow(Matrix4 siteInverse) {
    final box = _site?._box;
    if (box == null || !box.attached) return _viewport;
    Rect? visible;
    for (var node = box.parent; node != null; node = node.parent) {
      if (node is RenderAbstractViewport && node is RenderBox) {
        final viewport = node as RenderBox;
        final rect = MatrixUtils.transformRect(
          viewport.getTransformTo(null),
          Offset.zero & viewport.size,
        );
        visible = visible?.intersect(rect) ?? rect;
      }
    }
    return _viewport = visible == null
        ? null
        : MatrixUtils.transformRect(siteInverse, visible);
  }

  /// Captures the destination again when its size changed, as its text may
  /// have wrapped anew.
  void _matchSize() {
    final box = _laidOut(_site?._box);
    final to = _to;
    if (box == null || to == null || box.naturalSize == to.size) return;
    final next = TextLayout.capture(box);
    if (next.isEmpty) return;
    _to = next;
    _scene.dispose();
    _scene = TextFlightScene.pair(from, next);
  }

  /// Paints the text where it left, on the canvas of [box], until the
  /// overlay entry takes over.
  void _paintGhost(Canvas canvas, Offset offset, RenderBox box) {
    final toBox = Matrix4.tryInvert(box.getTransformTo(null));
    if (toBox == null) return;
    canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..transform(toBox.multiplied(fromTransform).storage);
    _scene.paint(canvas, t: 0);
    canvas.restore();
  }
}

class _FlightView extends StatefulWidget {
  const _FlightView({required this.flight});

  final _Flight flight;

  @override
  State<_FlightView> createState() => _FlightViewState();
}

class _FlightViewState extends State<_FlightView>
    with SingleFixedTickerProviderStateMixin {
  late final TrackController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TrackController(
      vsync: this,
      initialValues: [
        _progress.value(0),
        _opacity.value(1),
        _wait.value(0),
        _size.value(Size.zero),
        _shift.value(Offset.zero),
      ],
      debugLabel: 'TurnFlight',
    );
    widget.flight._attach(this);
  }

  @override
  void dispose() {
    widget.flight._detach(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: ExcludeSemantics(
        child: CustomPaint(
          painter: _FlightPainter(widget.flight, _controller),
        ),
      ),
    ),
  );
}

class _FlightPainter extends CustomPainter {
  _FlightPainter(this.flight, Listenable repaint) : super(repaint: repaint);

  final _Flight flight;

  @override
  void paint(Canvas canvas, Size size) => flight._paint(canvas);

  @override
  bool shouldRepaint(_FlightPainter oldDelegate) =>
      !identical(oldDelegate.flight, flight);
}

class _CarrierBox extends SingleChildRenderObjectWidget {
  const _CarrierBox({required this.state, required super.child});

  final _TurnFlightCarrierState state;

  @override
  _RenderCarrier createRenderObject(BuildContext context) =>
      state._box = _RenderCarrier(state);

  @override
  void updateRenderObject(BuildContext context, _RenderCarrier renderObject) {
    state._box = renderObject;
  }
}

/// Paints the carrier away from its place while text lands in it, which
/// layout, hit testing and transforms leave out.
class _RenderCarrier extends RenderProxyBox {
  _RenderCarrier(this.state);

  final _TurnFlightCarrierState state;

  @override
  void paint(PaintingContext context, Offset offset) {
    final flight = state._flight;
    final site = state._site;
    if (flight == null || site == null) return super.paint(context, offset);
    if (state._hidden) {
      flight._ghostOnSite?._paintGhost(context.canvas, offset, this);
      return;
    }
    super.paint(context, offset + flight._carrierOffset(site, this));
  }
}

class _TurnFlightBox extends SingleChildRenderObjectWidget {
  const _TurnFlightBox({
    required this.state,
    required this.hidden,
    required super.child,
  });

  final _TurnFlightState state;
  final bool hidden;

  @override
  _RenderTurnFlight createRenderObject(BuildContext context) =>
      state._box = _RenderTurnFlight(state: state, hidden: hidden);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTurnFlight renderObject,
  ) {
    state._box = renderObject..hidden = hidden;
  }
}

/// The text of a [TurnFlight]: hidden while text lands on it, and composited
/// in its own layer, so it can tell where it was painted after it left.
class _RenderTurnFlight extends RenderProxyBox implements TextLayoutBoundary {
  _RenderTurnFlight({required this.state, required bool hidden})
    : _hidden = hidden;

  final _TurnFlightState state;

  bool get hidden => _hidden;
  bool _hidden;
  set hidden(bool value) {
    if (value == _hidden) return;
    _hidden = value;
    markNeedsPaint();
  }

  _Flight? get ghost => _ghost;
  _Flight? _ghost;
  set ghost(_Flight? value) {
    if (identical(value, _ghost)) return;
    _ghost = value;
    if (attached) markNeedsPaint();
  }

  /// The layer this box was last composited in.
  ContainerLayer? get compositedLayer => layer;

  /// The size of its child, which this box takes unless text lands in it.
  Size get naturalSize {
    final child = this.child;
    return child != null && child.hasSize ? child.size : size;
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void performLayout() {
    final child = this.child;
    final landing = state._landingSize;
    if (child == null) {
      size = constraints.constrain(landing ?? Size.zero);
      return;
    }
    // The child is laid out as always: only the box takes another size.
    child.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(landing ?? child.size);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final landing = state._landingSize;
    if (landing != null) return constraints.constrain(landing);
    return super.computeDryLayout(constraints);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      state._landingSize?.width ?? super.computeMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      state._landingSize?.width ?? super.computeMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      state._landingSize?.height ?? super.computeMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      state._landingSize?.height ?? super.computeMaxIntrinsicHeight(width);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_hidden) super.paint(context, offset);
    (_ghost ?? state._landing?._ghostOnSite)?._paintGhost(
      context.canvas,
      offset,
      this,
    );
  }
}
