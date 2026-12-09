import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';
import 'package:turns/src/flight/text_layout.dart';

/// Builds what flies from one [TurnFlight] to another.
///
/// [from] paints the text as it left, and [to] the text as it lands. Both
/// fill the box the text flies in and paint their text from its top corner
/// on the side the lines start, each growing or shrinking toward the font
/// size of the other, so that the two line up. Compose them however the
/// text should turn from one into the other, such as fading [from] out while
/// [to] fades in.
///
/// [animation] is the progress of the flight: 0 where the text left and 1
/// where it lands. It follows the [TurnFlight.motion] of the destination, so
/// a bouncy motion takes it past 1 before it settles. Clamp it before a
/// curve such as an [Interval], which only takes values from 0 to 1. The
/// [TurnFlightCarrier] the text lands in gets the same progress, so both
/// can time their parts of the flight against each other.
///
/// The builder runs when the text starts to fly toward a [TurnFlight], not
/// every frame: animate with [animation], such as with a [FadeTransition].
typedef TurnFlightShuttleBuilder =
    Widget Function(
      BuildContext flightContext,
      Animation<double> animation,
      Widget from,
      Widget to,
    );

/// Text that flies to wherever its [id] shows up next.
///
/// When a [TurnFlight] gives up its [id], because it is built with another
/// one or leaves the tree, and a [TurnFlight] with that [id] is built in the
/// same frame or shortly after, the text of the first flies into the second
/// on a Motor spring. The text flies as one block, and [shuttleBuilder]
/// decides how it turns from the layout it left in into the one it lands in.
/// By default, one fades out while the other fades in.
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
/// TurnFlightCarrier(
///   child: Bubble(
///     child: TurnFlight(id: message.id, child: Text(message.text)),
///   ),
/// )
/// ```
///
/// ## What flies
///
/// The text of an editor below the [TurnFlight] that leaves, or else of
/// every paragraph below it at any depth, flies into the paragraphs or
/// editor below the one it lands on. A [TurnFlight] inside another keeps its
/// text to itself. Obscured text never flies.
///
/// The text flies in a box that springs from the bounds of the text where it
/// left to the bounds of the text where it lands, with its top corner on the
/// side the lines start leading the way. What [shuttleBuilder] builds fills
/// that box.
///
/// While text lands, the [TurnFlight] it lands on is hidden, at the size of
/// its child. Inside a [TurnFlightCarrier], the whole carrier is hidden, and
/// a copy of it flies with the text instead, as a [Hero] flies a copy of its
/// child. In the copy, the [TurnFlight] takes the size of the text where it
/// left, and springs from there to the size of its child, each dimension on
/// its own, so whatever surrounds it, such as a bubble, a timestamp below
/// the text or an avatar beside it, follows through its own layout.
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
/// The text, and the copy of its carrier, fly in the nearest [Overlay] of
/// the [TurnFlight] they land on, right above the route it is in: they cover
/// what the route shows, such as the editor the text left, and stay below
/// what is shown above the route, such as a dialog. They fly in the frame of
/// the [TurnFlightCarrier] they land in, or of the [TurnFlight] without one:
/// when a list scrolls or a layout moves the destination mid-flight, they
/// move along with it. Where the scroll views around the destination cut it
/// off, such as at the top of a list it has scrolled under, they cut off
/// what flies too. While reduced motion is on, nothing flies.
class TurnFlight extends StatefulWidget {
  /// Makes [child]'s text fly to the next [TurnFlight] with [id].
  const TurnFlight({
    required this.id,
    required this.child,
    this.motion = defaultMotion,
    this.shuttleBuilder,
    super.key,
  });

  /// The default [motion]: a smooth spring without bounce.
  static const Motion defaultMotion = CupertinoMotion.smooth();

  /// The [shuttleBuilder] of a [TurnFlight] without one: the text as it left
  /// fades out over the first 40% of the flight, while the text as it lands
  /// fades in from 10% to 50%. Both are clipped to the box they fly in, so
  /// they stay inside a bubble that grows or shrinks around them.
  static Widget defaultShuttleBuilder(
    BuildContext flightContext,
    Animation<double> animation,
    Widget from,
    Widget to,
  ) => ClipRect(
    child: Stack(
      children: [
        FadeTransition(
          opacity: ReverseAnimation(
            animation.drive(CurveTween(curve: const _Window(0, .4))),
          ),
          child: from,
        ),
        FadeTransition(
          opacity: animation.drive(CurveTween(curve: const _Window(.1, .5))),
          child: to,
        ),
      ],
    ),
  );

  /// The identity the text flies by, compared with `==`.
  final Object id;

  /// The text, usually a [Text] or an editor.
  final Widget child;

  /// The motion of text landing here.
  final Motion motion;

  /// Builds what flies, for text landing here, or for text leaving here when
  /// the [TurnFlight] it lands on has none.
  ///
  /// Defaults to [defaultShuttleBuilder].
  final TurnFlightShuttleBuilder? shuttleBuilder;

  @override
  State<TurnFlight> createState() => _TurnFlightState();
}

/// Eases from 0 at [begin] to 1 at [end], and holds before and after, also
/// beyond 0 and 1, where a spring may take the progress of a flight.
class _Window extends Curve {
  const _Window(this.begin, this.end);

  final double begin;
  final double end;

  @override
  double transform(double t) => Curves.easeInOut.transform(
    ((t - begin) / (end - begin)).clamp(0.0, 1.0),
  );
}

/// Runs [callback] now, or, while the tree builds, as the next frame begins,
/// when widgets may rebuild again.
void _whenBuildable(VoidCallback callback) {
  final binding = SchedulerBinding.instance;
  if (binding.schedulerPhase != SchedulerPhase.persistentCallbacks) {
    return callback();
  }
  binding.scheduleFrameCallback((_) => callback());
}

/// Marks the copy of a [TurnFlightCarrier] that flies with [flight]: the
/// [TurnFlight]s in it are copies too, which never take part in a flight
/// of their own.
class _FlyingCopy extends InheritedWidget {
  const _FlyingCopy({required this.flight, required super.child});

  final _Flight flight;

  @override
  bool updateShouldNotify(_FlyingCopy oldWidget) =>
      !identical(flight, oldWidget.flight);
}

class _TurnFlightState extends State<TurnFlight> {
  _RenderTurnFlight? _box;
  OverlayState? _overlay;
  _TurnFlightCarrierState? _carrier;
  var _reduceMotion = false;
  var _registered = false;
  var _direction = TextDirection.ltr;
  final _portal = OverlayPortalController(debugLabel: 'TurnFlight');

  /// Whether this is a copy inside a flying [TurnFlightCarrier].
  var _copy = false;

  /// The flight landing here.
  _Flight? _landing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _copy = context.getInheritedWidgetOfExactType<_FlyingCopy>() != null;
    if (_copy) return;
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
      _syncPortal();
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
    if (_copy || oldWidget.id == widget.id) return;
    _registry.remove(oldWidget.id, this);
    // The editor below hasn't rebuilt yet, as the tree builds from the top:
    // its text is still the one that was painted.
    _depart(oldWidget.id, oldWidget.shuttleBuilder);
    _registry.add(widget.id, this);
  }

  @override
  void deactivate() {
    if (!_copy) {
      _registry.remove(widget.id, this);
      // Its text only flies to a TurnFlight that holds or takes its id in
      // this frame: a message that a lazy list drops as it scrolls away
      // goes nowhere. Until the frame ends, its text keeps its layout.
      final id = widget.id;
      final builder = widget.shuttleBuilder;
      if (_registry.siteFor(id) != null) {
        _depart(id, builder);
      } else {
        _registry.hold(id, this, () => _depart(id, builder));
      }
    }
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    if (_copy) return;
    // Moved with a global key: it didn't leave.
    _registry
      ..unhold(this)
      ..cancelFrom(this)
      ..add(widget.id, this);
  }

  @override
  void dispose() {
    // The frame it left in is over: nothing took its id.
    if (!_copy) _registry.unhold(this);
    _box?.ghost = null;
    super.dispose();
  }

  void _depart(Object id, TurnFlightShuttleBuilder? builder) {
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
      direction: _direction,
      builder: builder,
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
    _box?.hidden = true;
    _carrier?._begin(this, flight);
    _syncPortal();
  }

  void _endLanding(_Flight flight) {
    if (!identical(_landing, flight)) return;
    _landing = null;
    _box?.hidden = false;
    _carrier?._end(this);
    _syncPortal();
  }

  /// Shows the text landing here in the overlay, unless the carrier around
  /// it flies it in its copy.
  void _syncPortal() {
    bool shows() => _landing != null && _carrier == null;
    if (shows() == _portal.isShowing) return;
    _whenBuildable(() {
      if (!mounted || shows() == _portal.isShowing) return;
      shows() ? _portal.show() : _portal.hide();
    });
  }

  /// The text landing here moved on.
  void _progressed() => _carrier?._changed();

  Widget _buildFlying(BuildContext context) {
    final flight = _landing;
    if (flight == null || _carrier != null) return const SizedBox.shrink();
    return _FlightPlacement(
      flight: flight,
      frame: () => _box,
      child: ExcludeSemantics(child: _FlyingSite(flight: flight)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_copy) {
      final flight = context.getInheritedWidgetOfExactType<_FlyingCopy>()!;
      if (flight.flight.id == widget.id) {
        return _FlyingSite(flight: flight.flight);
      }
      return widget.child;
    }
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _buildFlying,
      child: _TurnFlightBox(
        state: this,
        hidden: _landing != null,
        child: widget.child,
      ),
    );
  }
}

/// What flies along with the text of the [TurnFlight] below it, such as the
/// bubble of a message.
///
/// While text lands in the [TurnFlight] below it, the carrier is hidden at
/// its place, and a copy of it, built from the same widgets in the same
/// context, flies with the text in the overlay, from around the text where
/// it left to its place. In the copy, the [TurnFlight] springs from the size
/// of that text to its own, and the copy lays out around it as it grows, so
/// any widget can be the bubble.
///
/// The widgets of the carrier are built twice while text flies, and the copy
/// shares no state with them: build it from what the message holds, and give
/// nothing in it a [GlobalKey].
///
/// Its child animates in with [TurnFlightCarrier.of], or with the progress
/// that [TurnFlightCarrier.builder] hands its builder. It runs from 0 where
/// the text left to 1 where it landed, and is 1 while nothing lands. The
/// text flies inside the copy, so what the carrier does to its child, it
/// does to the text: fade in the bubble's decoration, not the bubble.
///
/// ```dart
/// TurnFlightCarrier.builder(
///   builder: (context, progress, child) => AnimatedBuilder(
///     animation: progress,
///     builder: (context, child) => DecoratedBox(
///       decoration: BoxDecoration(
///         color: color.withValues(alpha: progress.value.clamp(0.0, 1.0)),
///       ),
///       child: child,
///     ),
///     child: child,
///   ),
///   child: TurnFlight(id: message.id, child: Text(message.text)),
/// )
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
  /// nothing lands. The [TurnFlight.shuttleBuilder] of the flight gets the
  /// same progress.
  ///
  /// It follows a spring, so it can overshoot 1 before it settles; clamp it
  /// where that matters, such as before a curve.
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
  final _portal = OverlayPortalController(debugLabel: 'TurnFlightCarrier');
  _RenderCarrier? _box;

  /// The [TurnFlight] text lands in, and its flight.
  _TurnFlightState? _site;
  _Flight? _flight;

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
    _syncPortal();
  }

  void _end(_TurnFlightState site) {
    if (!identical(_site, site)) return;
    _site = null;
    _flight = null;
    _changed();
    _syncPortal();
  }

  /// Shows the copy that flies while text lands here.
  void _syncPortal() {
    bool shows() => _flight != null;
    if (shows() == _portal.isShowing) return;
    _whenBuildable(() {
      if (!mounted || shows() == _portal.isShowing) return;
      shows() ? _portal.show() : _portal.hide();
    });
  }

  /// The progress, or whether the carrier is hidden, changed.
  void _changed() {
    final box = _box;
    if (box != null && box.attached) box.markNeedsPaint();
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      _publish();
      return;
    }
    // Listeners may rebuild, which they can't while the tree builds: tell
    // them as the next frame begins.
    if (_publishScheduled) return;
    _publishScheduled = true;
    _whenBuildable(() {
      _publishScheduled = false;
      if (mounted) _publish();
    });
  }

  void _publish() {
    final flight = _flight;
    _progress._set(flight?._carrierProgress ?? 1, landing: flight != null);
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  Widget _buildChild(BuildContext context) {
    final builder = widget.builder;
    return builder == null
        ? widget.child!
        : builder(context, _progress, widget.child);
  }

  Widget _buildCopy(BuildContext context) {
    final flight = _flight;
    if (flight == null) return const SizedBox.shrink();
    return _FlyingCopy(
      flight: flight,
      child: _FlightPlacement(
        flight: flight,
        frame: () => _box,
        child: ExcludeSemantics(child: _buildChild(context)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _CarrierScope(
    state: this,
    child: OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _buildCopy,
      child: _CarrierBox(state: this, child: _buildChild(context)),
    ),
  );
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

/// The progress of a flight, for its shuttle: 0 until the text knows where
/// it lands.
class _FlightProgress extends Animation<double>
    with
        AnimationEagerListenerMixin,
        AnimationLocalListenersMixin,
        AnimationLocalStatusListenersMixin {
  _FlightProgress(this.flight);

  final _Flight flight;
  var _status = AnimationStatus.forward;

  @override
  double get value => flight._controller?.value(_progress) ?? 0;

  @override
  AnimationStatus get status => _status;

  void _ticked() => notifyListeners();

  void _done() {
    if (_status == AnimationStatus.completed) return;
    _status = AnimationStatus.completed;
    notifyStatusListeners(_status);
  }

  void _dispose() {
    clearListeners();
    clearStatusListeners();
  }
}

/// Notifies its listeners whenever a flight moves on.
class _Ticks extends ChangeNotifier {
  void _tick() => notifyListeners();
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

/// The size of the box the text flies in, in the destination's coordinates.
final _size = Track<Size>(
  MotionConverter.size,
  initial: Size.zero,
  debugLabel: 'TurnFlight.size',
);

/// How far from where it lands the text flies, in the coordinates of its
/// frame: the destination's carrier, or else the destination.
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

/// Where the text was last seen flying: `transform` takes the coordinates
/// of the box it flies in, of `size`, to global ones.
typedef _Seen = ({Matrix4 transform, Size size});

/// One flight of text, from the moment it left until it landed or faded.
///
/// It lives in its own [OverlayEntry], which owns its controller and shows
/// the text while it has no place to fly to, so it outlives the [TurnFlight]
/// it left. While it flies, the [TurnFlight] it lands on, or the carrier
/// around that, shows it in the overlay instead.
class _Flight {
  _Flight({
    required this.id,
    required this.from,
    required this.fromTransform,
    required this.overlay,
    required this.source,
    required TextDirection direction,
    required TurnFlightShuttleBuilder? builder,
  }) : _fromPainter = TextLayoutPainter(from),
       _sourceDirection = direction,
       _sourceBuilder = builder;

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

  final TextLayoutPainter _fromPainter;
  final TextDirection _sourceDirection;
  final TurnFlightShuttleBuilder? _sourceBuilder;
  final _ticks = _Ticks();
  late final _progressAnimation = _FlightProgress(this);

  /// Where it lands, and whether the text flies there yet.
  _TurnFlightState? _site;
  _TurnFlightState? _resolvedFor;

  /// The text where it lands, in the destination's coordinates, and the
  /// size of the destination it was captured at.
  TextLayout? _to;
  TextLayoutPainter? _toPainter;
  Size? _toNatural;

  /// Whether it flies in the frame of the destination's carrier, in a copy
  /// of it, rather than in the frame of the destination itself.
  var _carried = false;

  /// The scale from the source's coordinates to the destination's.
  var _fromScale = 1.0;

  /// The font size where the text lands over that where it left, in the
  /// destination's coordinates.
  var _fontRatio = 1.0;

  /// The box the text flies in, inside the copy of the destination's carrier
  /// or on its own.
  _RenderFlyingSite? _flyingBox;

  /// Where the text was last seen flying.
  _Seen? _seen;

  var _phase = _Phase.waiting;
  OverlayEntry? _entry;
  _FlightViewState? _view;

  TrackController? get _controller => _view?._controller;

  TextDirection get _direction => _site?._direction ?? _sourceDirection;

  TurnFlightShuttleBuilder get _builder =>
      _site?.widget.shuttleBuilder ??
      _sourceBuilder ??
      TurnFlight.defaultShuttleBuilder;

  /// How far the text has come, for the carrier it lands in.
  double get _carrierProgress =>
      _phase == _Phase.flying ? _controller?.value(_progress) ?? 0 : 0;

  /// The box whose frame the text flies in: the destination's carrier, or
  /// else the destination.
  RenderBox? get _frameBox {
    final site = _site;
    return _carried ? _laidOut(site?._carrier?._box) : _laidOut(site?._box);
  }

  /// Whether the destination, or its carrier, shows the text flying.
  bool get _shownAtSite {
    final site = _site;
    if (_phase != _Phase.flying || site == null) return false;
    if (!identical(_resolvedFor, site)) return false;
    final portal = _carried ? site._carrier?._portal : site._portal;
    return portal != null && portal.isShowing;
  }

  /// The top corner of [rect] on the side the lines start.
  Offset _startOf(Rect rect) =>
      _direction == TextDirection.rtl ? rect.topRight : rect.topLeft;

  /// Where the text starts to fly from, in global coordinates: where it was
  /// last seen flying, or else where it left.
  Rect get _startRect {
    if (_seen case final seen?) {
      return MatrixUtils.transformRect(seen.transform, Offset.zero & seen.size);
    }
    return MatrixUtils.transformRect(fromTransform, from.bounds);
  }

  void _start() {
    // The overlay can't rebuild while the tree builds: show the flight as
    // the next frame begins, and until then, the text is painted where it
    // left.
    _whenBuildable(() {
      if (_phase == _Phase.done) return;
      if (!overlay.mounted) return _finish();
      final entry = _entry = OverlayEntry(
        builder: (context) => _FlightView(flight: this),
      );
      overlay.insert(entry);
      _clearGhost();
      final box = _site?._box;
      if (box != null && box.attached) box.markNeedsPaint();
      final carrier = _site?._carrier?._box;
      if (carrier != null && carrier.attached) carrier.markNeedsPaint();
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
    _resolvedFor = null;
    _carried = false;
    site._beginLanding(this);
    if (_phase == _Phase.flying) _phase = _Phase.waiting;
  }

  void _lose(_TurnFlightState site) {
    if (!identical(_site, site)) return;
    _site = null;
    _resolvedFor = null;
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
    _progressAnimation._ticked();
    _ticks._tick();
  }

  /// Captures where the text lands, once the destination is laid out, and
  /// flies there from where the text is.
  void _resolve() {
    final site = _site;
    final box = _laidOut(site?._box);
    final controller = _controller;
    if (site == null || box == null || controller == null) return;
    final siteTransform = box.getTransformTo(null);
    final siteInverse = Matrix4.tryInvert(siteTransform);
    if (siteInverse == null) return;
    final to = TextLayout.capture(box);
    if (to.isEmpty) return;
    final carrier = _laidOut(site._carrier?._box);
    final frame = carrier ?? box;
    final frameInverse = Matrix4.tryInvert(frame.getTransformTo(null));
    if (frameInverse == null) return;
    _setTo(to, box.naturalSize);
    final start = _startRect;
    _fromScale =
        fromTransform.getMaxScaleOnAxis() / siteTransform.getMaxScaleOnAxis();
    _fontRatio = _ratioOf(to);
    _carried = carrier != null;
    _resolvedFor = site;
    _phase = _Phase.flying;
    // The corner the lines start at starts where it is, and flies to where
    // it is in the destination.
    final lands = MatrixUtils.transformPoint(
      box.getTransformTo(frame),
      _startOf(to.bounds),
    );
    final shift =
        MatrixUtils.transformPoint(frameInverse, _startOf(start)) - lands;
    final size = MatrixUtils.transformRect(siteInverse, start).size;
    final motion = site.widget.motion;
    controller
      ..set([_size.value(size), _shift.value(shift)])
      ..animate([
        _progress([TrackStep.to(1, motion: motion)]),
        _size([TrackStep.to(to.bounds.size, motion: motion)]),
        _shift([TrackStep.to(Offset.zero, motion: motion)]),
      ]);
    _ticks._tick();
  }

  void _setTo(TextLayout to, Size natural) {
    _to = to;
    _toNatural = natural;
    _toPainter?.dispose();
    _toPainter = TextLayoutPainter(to);
  }

  double _ratioOf(TextLayout to) {
    final left = from.words.first.style.fontSize;
    final lands = to.words.first.style.fontSize;
    if (left == null || lands == null || left <= 0) return 1;
    return lands / (left * _fromScale);
  }

  /// Captures the destination anew when its size changed, as its text may
  /// have wrapped anew, and springs to its new size, keeping its velocity.
  void _retarget() {
    final box = _laidOut(_site?._box);
    final controller = _controller;
    if (_phase != _Phase.flying || box == null || controller == null) return;
    if (box.naturalSize == _toNatural) return;
    final next = TextLayout.capture(box);
    if (next.isEmpty) return;
    final previous = _to?.bounds.size;
    _setTo(next, box.naturalSize);
    if (next.bounds.size == previous) return;
    controller.animate([
      _size([TrackStep.to(next.bounds.size, motion: _site!.widget.motion)]),
    ]);
  }

  /// The size the box the text flies in takes: that of the text as it flies,
  /// with the room the destination leaves around its text.
  Size _flyingSize() {
    final to = _to;
    final natural = _toNatural;
    final controller = _controller;
    if (to == null || natural == null || controller == null) return Size.zero;
    final size = controller.value(_size);
    return Size(
      math.max(0, size.width + natural.width - to.bounds.width),
      math.max(0, size.height + natural.height - to.bounds.height),
    );
  }

  /// Where the text sits in the box it flies in while that box has [size],
  /// with the room around it that the destination leaves around its text.
  Rect _textRectIn(Size size) {
    final to = _to;
    final natural = _toNatural;
    if (to == null || natural == null) return Offset.zero & size;
    final bounds = to.bounds;
    return Rect.fromLTRB(
      bounds.left,
      bounds.top,
      math.max(bounds.left, size.width - (natural.width - bounds.right)),
      math.max(bounds.top, size.height - (natural.height - bounds.bottom)),
    );
  }

  /// The constraints of what flies in the frame [frame]: the carrier's own,
  /// so its copy lays out as it does, or none for the text on its own.
  BoxConstraints _constraintsIn(RenderBox? frame) =>
      _carried && frame != null && frame.hasSize
      ? frame.constraints
      : const BoxConstraints();

  /// The transform from [content], what flies, to global coordinates, so
  /// that the box the text flies in, inside it, is where the text flies now.
  /// Null while the destination doesn't show the text flying.
  Matrix4? _transformOf(RenderBox content) {
    final site = _site;
    final box = _laidOut(site?._box);
    final frame = _frameBox;
    final flying = _laidOut(_flyingBox);
    final to = _to;
    final controller = _controller;
    if (!_shownAtSite ||
        box == null ||
        frame == null ||
        flying == null ||
        to == null ||
        controller == null) {
      return null;
    }
    final lands = MatrixUtils.transformPoint(
      box.getTransformTo(frame),
      _startOf(to.bounds),
    );
    final textRect = _textRectIn(flying.size);
    final flyingToContent = flying.getTransformTo(content);
    final corner = MatrixUtils.transformPoint(
      flyingToContent,
      _startOf(textRect),
    );
    final at = lands + controller.value(_shift) - corner;
    final transform = frame.getTransformTo(null)
      ..translateByDouble(at.dx, at.dy, 0, 1);
    _seen = (
      transform: transform.multiplied(flyingToContent)
        ..translateByDouble(textRect.left, textRect.top, 0, 1),
      size: textRect.size,
    );
    return transform;
  }

  /// Where what flies in [frame] can be seen, in global coordinates: [area]
  /// cut off along the edges where the scroll views around [frame] cut off
  /// [frame] itself. Null when they don't cut it off.
  static Rect? _clipOf(RenderBox frame, Rect area) {
    Rect? visible;
    for (var node = frame.parent; node != null; node = node.parent) {
      if (node is RenderAbstractViewport && node is RenderBox) {
        final viewport = node as RenderBox;
        final rect = MatrixUtils.transformRect(
          viewport.getTransformTo(null),
          Offset.zero & viewport.size,
        );
        visible = visible?.intersect(rect) ?? rect;
      }
    }
    if (visible == null) return null;
    final lands = MatrixUtils.transformRect(
      frame.getTransformTo(null),
      Offset.zero & frame.size,
    );
    if (visible.intersect(lands) == lands) return null;
    return Rect.fromLTRB(
      lands.left < visible.left ? visible.left : area.left,
      lands.top < visible.top ? visible.top : area.top,
      lands.right > visible.right ? visible.right : area.right,
      lands.bottom > visible.bottom ? visible.bottom : area.bottom,
    );
  }

  /// The scale [from] or the text where it lands is painted at, in the
  /// destination's coordinates, so that both grow toward each other's font
  /// size as the text flies.
  double _scaleOf({required bool source}) {
    final t = _controller?.value(_progress) ?? 0;
    final ratio = _fontRatio;
    return source
        ? _fromScale * (1 + (ratio - 1) * t)
        : 1 / ratio + (1 - 1 / ratio) * t;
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
    _resolvedFor = null;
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
    _resolvedFor = null;
    site?._endLanding(this);
    _progressAnimation._done();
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
      _dispose();
    }
  }

  void _remove(OverlayEntry entry) {
    entry
      ..remove()
      ..dispose();
    _dispose();
  }

  void _dispose() {
    // What still shows the flight goes away with the frame that hides it.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _fromPainter.dispose();
      _toPainter?.dispose();
      _toPainter = null;
      _ticks.dispose();
      _progressAnimation._dispose();
    });
  }

  static B? _laidOut<B extends RenderBox>(B? box) =>
      box != null && box.attached && box.hasSize ? box : null;

  /// Paints the text where it left, on a canvas at [offset] in [box]'s
  /// coordinates.
  void _paintGhost(Canvas canvas, Offset offset, RenderBox box) {
    final toBox = Matrix4.tryInvert(box.getTransformTo(null));
    if (toBox == null) return;
    canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..transform(toBox.multiplied(fromTransform).storage);
    _fromPainter.paint(canvas);
    canvas.restore();
  }
}

class _FlightView extends StatefulWidget {
  const _FlightView({required this.flight});

  final _Flight flight;

  @override
  State<_FlightView> createState() => _FlightViewState();
}

/// Owns the controller of a flight, and shows the text while no destination
/// does: where it left, or where it was last seen as it fades.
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
        child: _StillText(flight: widget.flight),
      ),
    ),
  );
}

class _StillText extends LeafRenderObjectWidget {
  const _StillText({required this.flight});

  final _Flight flight;

  @override
  _RenderStillText createRenderObject(BuildContext context) =>
      _RenderStillText(flight);

  @override
  void updateRenderObject(BuildContext context, _RenderStillText renderObject) {
    renderObject.flight = flight;
  }
}

/// Paints the text of a flight while no destination shows it flying.
class _RenderStillText extends RenderBox {
  _RenderStillText(this._flight);

  _Flight get flight => _flight;
  _Flight _flight;
  set flight(_Flight value) {
    if (identical(value, _flight)) return;
    if (attached) {
      _flight._ticks.removeListener(markNeedsPaint);
      value._ticks.addListener(markNeedsPaint);
    }
    _flight = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _flight._ticks.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _flight._ticks.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) {
    final flight = _flight;
    final controller = flight._controller;
    final toThis = Matrix4.tryInvert(getTransformTo(null));
    if (flight._shownAtSite || controller == null || toThis == null) return;
    final opacity = controller.value(_opacity).clamp(0.0, 1.0);
    if (opacity <= 0) return;
    final canvas = context.canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    if (opacity < 1) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
    }
    final seen = flight._seen;
    final to = flight._to;
    final toPainter = flight._toPainter;
    if (seen != null && to != null && toPainter != null) {
      // Where it was last seen flying, as it lands there.
      canvas
        ..transform(toThis.multiplied(seen.transform).storage)
        ..translate(-to.bounds.left, -to.bounds.top);
      toPainter.paint(canvas);
    } else {
      canvas.transform(toThis.multiplied(flight.fromTransform).storage);
      flight._fromPainter.paint(canvas);
    }
    if (opacity < 1) canvas.restore();
    canvas.restore();
  }
}

class _FlightPlacement extends SingleChildRenderObjectWidget {
  const _FlightPlacement({
    required this.flight,
    required this.frame,
    required super.child,
  });

  final _Flight flight;

  /// The box whose frame what flies moves in.
  final RenderBox? Function() frame;

  @override
  _RenderFlightPlacement createRenderObject(BuildContext context) =>
      _RenderFlightPlacement(flight: flight, frame: frame);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderFlightPlacement renderObject,
  ) {
    renderObject
      ..flight = flight
      ..frame = frame;
  }
}

/// Fills the overlay, lays out what flies as its destination is laid out,
/// and paints it where the text flies now.
class _RenderFlightPlacement extends RenderProxyBox {
  _RenderFlightPlacement({
    required _Flight flight,
    required this.frame,
  }) : _flight = flight;

  RenderBox? Function() frame;

  _Flight get flight => _flight;
  _Flight _flight;
  set flight(_Flight value) {
    if (identical(value, _flight)) return;
    if (attached) {
      _flight._ticks.removeListener(markNeedsLayout);
      value._ticks.addListener(markNeedsLayout);
    }
    _flight = value;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _flight._ticks.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _flight._ticks.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void performLayout() {
    size = constraints.biggest;
    child?.layout(_flight._constraintsIn(frame()));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      false;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    final controller = _flight._controller;
    final frame = this.frame();
    final toGlobal = getTransformTo(null);
    final toThis = Matrix4.tryInvert(toGlobal);
    if (child == null || controller == null || frame == null) return;
    if (toThis == null) return;
    final transform = _flight._transformOf(child);
    if (transform == null) return;
    final alpha = Color.getAlphaFromOpacity(
      controller.value(_opacity).clamp(0.0, 1.0),
    );
    if (alpha == 0) return;
    final clip = _Flight._clipOf(
      frame,
      MatrixUtils.transformRect(toGlobal, Offset.zero & size),
    );
    void paintChild(PaintingContext context, Offset offset) =>
        context.pushTransform(
          needsCompositing,
          offset,
          toThis.multiplied(transform),
          (context, offset) => context.paintChild(child, offset),
        );
    void paintClipped(PaintingContext context, Offset offset) {
      if (clip == null) return paintChild(context, offset);
      context.pushClipRect(
        needsCompositing,
        offset,
        MatrixUtils.transformRect(toThis, clip),
        paintChild,
      );
    }

    if (alpha == 255) return paintClipped(context, offset);
    context.pushOpacity(offset, alpha, paintClipped);
  }
}

class _FlyingSite extends StatelessWidget {
  const _FlyingSite({required this.flight});

  final _Flight flight;

  @override
  Widget build(BuildContext context) {
    Widget text({required bool source}) => OverflowBox(
      alignment: AlignmentDirectional.topStart,
      maxWidth: double.infinity,
      maxHeight: double.infinity,
      fit: OverflowBoxFit.deferToChild,
      child: _TextView(flight: flight, source: source),
    );
    return _FlyingSiteBox(
      flight: flight,
      child: flight._builder(
        context,
        flight._progressAnimation,
        text(source: true),
        text(source: false),
      ),
    );
  }
}

class _FlyingSiteBox extends SingleChildRenderObjectWidget {
  const _FlyingSiteBox({required this.flight, required super.child});

  final _Flight flight;

  @override
  _RenderFlyingSite createRenderObject(BuildContext context) =>
      _RenderFlyingSite(flight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderFlyingSite renderObject,
  ) {
    renderObject.flight = flight;
  }
}

/// The [TurnFlight] text lands on, as it flies: it springs from the size of
/// the text where it left to its own, and shows what the shuttle builder
/// built where its text sits.
class _RenderFlyingSite extends RenderProxyBox {
  _RenderFlyingSite(this._flight);

  _Flight get flight => _flight;
  _Flight _flight;
  set flight(_Flight value) {
    if (identical(value, _flight)) return;
    if (attached) {
      _detachFrom(_flight);
      _attachTo(value);
    }
    _flight = value;
    markNeedsLayout();
  }

  void _attachTo(_Flight flight) {
    flight
      .._flyingBox = this
      .._ticks.addListener(markNeedsLayout);
  }

  void _detachFrom(_Flight flight) {
    if (identical(flight._flyingBox, this)) flight._flyingBox = null;
    flight._ticks.removeListener(markNeedsLayout);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _attachTo(_flight);
  }

  @override
  void detach() {
    _detachFrom(_flight);
    super.detach();
  }

  @override
  void performLayout() {
    size = constraints.constrain(_flight._flyingSize());
    child?.layout(BoxConstraints.tight(_flight._textRectIn(size).size));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_flight._flyingSize());

  @override
  double computeMinIntrinsicWidth(double height) => _flight._flyingSize().width;

  @override
  double computeMaxIntrinsicWidth(double height) => _flight._flyingSize().width;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _flight._flyingSize().height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _flight._flyingSize().height;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _flight._textRectIn(size).topLeft;
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    context.paintChild(child, offset + _flight._textRectIn(size).topLeft);
  }
}

class _TextView extends LeafRenderObjectWidget {
  const _TextView({required this.flight, required this.source});

  final _Flight flight;
  final bool source;

  @override
  _RenderTextView createRenderObject(BuildContext context) =>
      _RenderTextView(flight: flight, source: source);

  @override
  void updateRenderObject(BuildContext context, _RenderTextView renderObject) {
    renderObject
      ..flight = flight
      ..source = source;
  }
}

/// The text where it left, or where it lands, at the size of its bounds,
/// scaled as it flies.
class _RenderTextView extends RenderBox {
  _RenderTextView({required _Flight flight, required this.source})
    : _flight = flight;

  bool source;

  _Flight get flight => _flight;
  _Flight _flight;
  set flight(_Flight value) {
    if (identical(value, _flight)) return;
    if (attached) {
      _flight._ticks.removeListener(markNeedsLayout);
      value._ticks.addListener(markNeedsLayout);
    }
    _flight = value;
    markNeedsLayout();
  }

  TextLayout? get _layout => source ? _flight.from : _flight._to;
  TextLayoutPainter? get _painter =>
      source ? _flight._fromPainter : _flight._toPainter;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _flight._ticks.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _flight._ticks.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    final layout = _layout;
    size = constraints.constrain(
      layout == null
          ? Size.zero
          : layout.bounds.size * _flight._scaleOf(source: source),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final layout = _layout;
    final painter = _painter;
    if (layout == null || painter == null) return;
    final scale = _flight._scaleOf(source: source);
    final canvas = context.canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..scale(scale)
      ..translate(-layout.bounds.left, -layout.bounds.top);
    painter.paint(canvas);
    canvas.restore();
  }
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

/// Hides the carrier while text lands in it, as its copy flies in the
/// overlay, and keeps its layout, hit testing and semantics.
class _RenderCarrier extends RenderProxyBox {
  _RenderCarrier(this.state);

  final _TurnFlightCarrierState state;

  @override
  void paint(PaintingContext context, Offset offset) {
    final flight = state._flight;
    if (flight == null) return super.paint(context, offset);
    flight._ghostOnSite?._paintGhost(context.canvas, offset, this);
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

  /// The size of its child.
  Size get naturalSize {
    final child = this.child;
    return child != null && child.hasSize ? child.size : size;
  }

  @override
  bool get isRepaintBoundary => true;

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
