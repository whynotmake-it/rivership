import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';
import 'package:turns/src/flight/text_snapshot.dart';

/// Builds what flies from one [TurnFlight] to another.
///
/// [from] paints the text as it left, at the size it had there. [to] is the
/// child of the [TurnFlight] it lands on, laid out as it is there. Both sit
/// in the top corner, on the side the lines start, of the box the text flies
/// in, which springs from the size of one to the size of the other. Compose
/// them however the text should turn from one into the other, such as
/// fading [from] out while [to] fades in.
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
/// When a [TurnFlight] is built with another [id], and a [TurnFlight] with
/// the old [id] is built in the same frame or shortly after, the text of the
/// first flies into the second on a Motor spring. The text flies as one
/// block, and [shuttleBuilder] decides how it turns from the text it was
/// into the text it lands as. By default, one fades out while the other
/// fades in.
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
/// Text only flies when a [TurnFlight] changes its id, such as a composer
/// that sends its draft, or one that saves an edit back into its message. A
/// [TurnFlight] that leaves the tree, or moves to another place in it, takes
/// its text along without flying.
///
/// What leaves is the text of an editor below the [TurnFlight], as far as it
/// shows, or else of every paragraph below it at any depth. A [TurnFlight]
/// inside another keeps its text to itself. Obscured text never flies.
///
/// What lands is the child of the [TurnFlight] it lands on. While text
/// lands, that [TurnFlight] is hidden, at the size of its child, and its
/// child is built a second time to fly. Make it text, such as a [Text] or
/// markdown, rather than an editor, whose focus node can't be built twice.
/// Inside a [TurnFlightCarrier], the whole carrier is hidden, and a copy of
/// it flies with the text instead, as a [Hero] flies a copy of its child.
/// In the copy, the [TurnFlight] takes the size of the text where it left,
/// and springs from there to the size of its child, each dimension on its
/// own, so whatever surrounds it, such as a bubble, a timestamp below the
/// text or an avatar beside it, follows through its own layout.
///
/// The text lands on the newest [TurnFlight] with its old id, which may have
/// held it all along, such as a message whose edited text flies back into
/// it, if one is laid out within a few frames, and else fades where it left.
/// Key the items of a list by their ids, so that no [TurnFlight] takes over
/// the id of its neighbor when an item is added.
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
/// what flies too. When the destination leaves the tree mid-flight, the text
/// goes with it, unless another [TurnFlight] with its id takes over. While
/// reduced motion is on, nothing flies.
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
  /// fades out while the text as it lands fades in, both clipped to the box
  /// they fly in, so they stay inside a bubble that grows or shrinks around
  /// them.
  static Widget defaultShuttleBuilder(
    BuildContext flightContext,
    Animation<double> animation,
    Widget from,
    Widget to,
  ) => ClipRect(
    child: Stack(
      children: [
        FadeTransition(opacity: ReverseAnimation(animation), child: from),
        FadeTransition(opacity: animation, child: to),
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

class _TurnFlightState extends State<TurnFlight>
    with FixedTickerProviderStateMixin {
  _RenderTurnFlight? _box;
  _TurnFlightCarrierState? _carrier;
  var _reduceMotion = false;
  var _registered = false;
  var _direction = TextDirection.ltr;
  final _portal = OverlayPortalController(debugLabel: 'TurnFlight');

  /// The flight this is a copy for, inside a flying [TurnFlightCarrier].
  _Flight? _copyOf;
  bool get _copy => _copyOf != null;

  /// The flight landing here.
  _Flight? _landing;

  /// The flights whose text left here, which paint it here while it has no
  /// place to land, until their controllers are disposed.
  final _departures = <_Flight>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _copyOf = context.getInheritedWidgetOfExactType<_FlyingCopy>()?.flight;
    if (_copy) return;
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
    if (!_copy) _registry.remove(widget.id, this);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    if (!_copy) _registry.add(widget.id, this);
  }

  @override
  void dispose() {
    for (final flight in _departures.toList()) {
      flight
        .._finish()
        .._dispose();
    }
    super.dispose();
  }

  void _depart(Object id, TurnFlightShuttleBuilder? builder) {
    final box = _box;
    if (box == null || !box.attached || !box.hasSize || _reduceMotion) return;
    final from = TextSnapshot.capture(box);
    if (from.isEmpty) return;
    final flight = _Flight(
      id: id,
      from: from,
      fromTransform: box.getTransformTo(null),
      source: this,
      builder: builder,
    );
    _departures.add(flight);
    _registry.depart(flight);
    box.markNeedsPaint();
  }

  void _repaint() {
    final box = _box;
    if (box != null && box.attached) box.markNeedsPaint();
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

  Widget _buildFlying(BuildContext context) {
    final flight = _landing;
    if (flight == null || _carrier != null) return const SizedBox.shrink();
    return _FlightPlacement(
      flight: flight,
      frame: () => _box,
      child: ExcludeSemantics(
        child: _FlyingSite(flight: flight, child: widget.child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_copyOf case final flight?) {
      if (flight.id != widget.id) return widget.child;
      return _FlyingSite(flight: flight, child: widget.child);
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
  /// The progress of the flight landing here, or complete while none does.
  final _progress = ProxyAnimation(kAlwaysCompleteAnimation);
  final _portal = OverlayPortalController(debugLabel: 'TurnFlightCarrier');
  _RenderCarrier? _box;

  /// The [TurnFlight] text lands in, and its flight.
  _TurnFlightState? _site;
  _Flight? _flight;

  void _begin(_TurnFlightState site, _Flight flight) {
    assert(
      _site == null || identical(_site, site) || !_site!.mounted,
      'A TurnFlightCarrier carries one TurnFlight at a time, but text landed '
      'in two TurnFlights below it at once.',
    );
    _site = site;
    _flight = flight;
    _sync();
  }

  void _end(_TurnFlightState site) {
    if (!identical(_site, site)) return;
    _site = null;
    _flight = null;
    _sync();
  }

  /// Hides the carrier and shows its flying copy while text lands here, and
  /// hands its widgets the flight's progress.
  void _sync() {
    final box = _box;
    if (box != null && box.attached) box.markNeedsPaint();
    _whenBuildable(() {
      if (!mounted) return;
      final flight = _flight;
      // Listeners may rebuild, as may the portal, which they can't while
      // the tree builds.
      _progress.parent = flight?.progress ?? kAlwaysCompleteAnimation;
      if ((flight != null) == _portal.isShowing) return;
      flight != null ? _portal.show() : _portal.hide();
    });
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

final _registry = _Registry();

/// The mounted [TurnFlight]s by id, and the flights looking for one.
class _Registry {
  final _sites = <Object, List<_TurnFlightState>>{};
  final _flights = <Object, _Flight>{};

  void add(Object id, _TurnFlightState site) {
    (_sites[id] ??= []).add(site);
    _flights[id]?._offer(site);
  }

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
    _flights.remove(flight.id)?._finish();
    _flights[flight.id] = flight;
    if (siteFor(flight.id) case final site?) flight._offer(site);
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

/// One flight of text, from the moment it left until it landed or faded.
///
/// The [TurnFlight] it left owns its controller, and paints the text while
/// it has no place to land. While it flies, the [TurnFlight] it lands on,
/// or the carrier around that, shows it in the overlay.
class _Flight {
  _Flight({
    required this.id,
    required this.from,
    required this.fromTransform,
    required this.source,
    required TurnFlightShuttleBuilder? builder,
  }) : _sourceBuilder = builder,
       controller = TrackController(
         vsync: source,
         initialValues: [
           _progress.value(0),
           _opacity.value(1),
           _wait.value(0),
           _size.value(Size.zero),
           _shift.value(Offset.zero),
         ],
         debugLabel: 'TurnFlight',
       ) {
    controller
      ..addListener(_tick)
      ..addStatusListener(_onStatus)
      ..animate([
        _wait([const TrackStep.to(1, motion: _waitMotion)]),
      ]);
  }

  final Object id;

  /// The text as it left, in the source's coordinates.
  final TextSnapshot from;

  /// From the source's coordinates to global ones, as the text left.
  final Matrix4 fromTransform;

  /// The [TurnFlight] it left.
  final _TurnFlightState source;

  final TurnFlightShuttleBuilder? _sourceBuilder;
  final TrackController controller;

  /// The progress of the flight, for its shuttle and the carrier it lands
  /// in.
  late final Animation<double> progress = controller.animationOf(_progress);

  /// Where it lands, and whether the text flies there yet.
  _TurnFlightState? _site;
  _TurnFlightState? _resolvedFor;

  /// The size the box the text flies in springs to.
  Size? _target;

  /// Whether it flies in the frame of the destination's carrier, in a copy
  /// of it, rather than in the frame of the destination itself.
  var _carried = false;

  /// The scale from the source's coordinates to the destination's.
  var _fromScale = 1.0;

  /// The box the text flies in, inside the copy of the destination's carrier
  /// or on its own.
  _RenderFlyingSite? _flyingBox;

  /// Where the box the text flies in was last painted, in global
  /// coordinates, so that it flies on from there when it is redirected.
  Rect? _seen;

  /// Whether the source painted the text last frame.
  var _paintedAtSource = false;

  var _phase = _Phase.waiting;
  var _disposed = false;

  TextDirection get _direction => _site?._direction ?? source._direction;

  TurnFlightShuttleBuilder get _builder =>
      _site?.widget.shuttleBuilder ??
      _sourceBuilder ??
      TurnFlight.defaultShuttleBuilder;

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
    if (_phase == _Phase.done || _phase == _Phase.fading) return;
    if (_registry.siteFor(id) case final other?) return _offer(other);
    // The text goes with the destination it was flying into.
    if (_phase == _Phase.flying) _finish();
  }

  void _tick() {
    if (_phase == _Phase.waiting) _resolve();
    _retarget();
    if (_paintedAtSource || !_shownAtSite) source._repaint();
  }

  /// Flies to the destination once it is laid out, from where the text is.
  void _resolve() {
    final site = _site;
    final box = _laidOut(site?._box);
    if (site == null || box == null) return;
    final carrier = _laidOut(site._carrier?._box);
    final frame = carrier ?? box;
    final siteTransform = box.getTransformTo(null);
    final siteInverse = Matrix4.tryInvert(siteTransform);
    final frameInverse = Matrix4.tryInvert(frame.getTransformTo(null));
    if (siteInverse == null || frameInverse == null) return;
    final start =
        _seen ?? MatrixUtils.transformRect(fromTransform, from.bounds);
    _fromScale =
        fromTransform.getMaxScaleOnAxis() / siteTransform.getMaxScaleOnAxis();
    _carried = carrier != null;
    _resolvedFor = site;
    _target = box.size;
    _phase = _Phase.flying;
    // The corner the lines start at starts where it is, and flies to where
    // it is in the destination.
    final lands = MatrixUtils.transformPoint(
      box.getTransformTo(frame),
      _startOf(Offset.zero & box.size),
    );
    final shift =
        MatrixUtils.transformPoint(frameInverse, _startOf(start)) - lands;
    final size = MatrixUtils.transformRect(siteInverse, start).size;
    final motion = site.widget.motion;
    controller
      ..set([_size.value(size), _shift.value(shift)])
      ..animate([
        _progress([TrackStep.to(1, motion: motion)]),
        _size([TrackStep.to(box.size, motion: motion)]),
        _shift([TrackStep.to(Offset.zero, motion: motion)]),
      ]);
  }

  /// Springs on to the destination's new size when it changed, keeping its
  /// velocity.
  void _retarget() {
    final box = _laidOut(_site?._box);
    if (_phase != _Phase.flying || box == null || box.size == _target) return;
    _target = box.size;
    controller.animate([
      _size([TrackStep.to(box.size, motion: _site!.widget.motion)]),
    ]);
  }

  /// The size the box the text flies in takes now.
  Size _flyingSize() {
    final size = controller.value(_size);
    return Size(math.max(0, size.width), math.max(0, size.height));
  }

  /// The constraints the destination was laid out with, for the text where
  /// it lands to lay out as it does there.
  BoxConstraints get _siteConstraints =>
      _laidOut(_site?._box)?.constraints ?? const BoxConstraints();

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
    final box = _laidOut(_site?._box);
    final frame = _frameBox;
    final flying = _laidOut(_flyingBox);
    if (!_shownAtSite || box == null || frame == null || flying == null) {
      return null;
    }
    final lands = MatrixUtils.transformPoint(
      box.getTransformTo(frame),
      _startOf(Offset.zero & box.size),
    );
    final flyingToContent = flying.getTransformTo(content);
    final corner = MatrixUtils.transformPoint(
      flyingToContent,
      _startOf(Offset.zero & flying.size),
    );
    final at = lands + controller.value(_shift) - corner;
    final transform = frame.getTransformTo(null)
      ..translateByDouble(at.dx, at.dy, 0, 1);
    _seen = MatrixUtils.transformRect(
      transform.multiplied(flyingToContent),
      Offset.zero & flying.size,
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

  /// Paints the text where it left, for the source [box] at [offset], while
  /// no destination shows it: until one does, or as it fades.
  void _paintAtSource(Canvas canvas, Offset offset, RenderBox box) {
    _paintedAtSource = false;
    if (_phase == _Phase.done || _shownAtSite) return;
    // Redirected: it flies on from where it was once the new destination
    // is laid out.
    if (_phase == _Phase.waiting && _seen != null) return;
    final opacity = controller.value(_opacity).clamp(0.0, 1.0);
    final toBox = Matrix4.tryInvert(box.getTransformTo(null));
    if (opacity <= 0 || toBox == null) return;
    _paintedAtSource = true;
    // Where it left on screen, even as the source moves or shrinks with
    // its text gone.
    canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..transform(toBox.multiplied(fromTransform).storage);
    if (opacity < 1) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
    }
    from.paint(canvas);
    if (opacity < 1) canvas.restore();
    canvas.restore();
  }

  void _onStatus(AnimationStatus status) {
    if (controller.status.isAnimating) return;
    switch (_phase) {
      case _Phase.waiting:
        _fadeOut();
      case _Phase.flying:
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
    controller.animate([
      _opacity([const TrackStep.to(0, motion: _fadeMotion)]),
    ]);
  }

  void _finish() {
    if (_phase == _Phase.done) return;
    _phase = _Phase.done;
    _registry.finished(this);
    final site = _site;
    _site = null;
    _resolvedFor = null;
    site?._endLanding(this);
    source._repaint();
    controller
      ..removeListener(_tick)
      ..removeStatusListener(_onStatus);
    // What still shows the flight goes away with the frame that hides it.
    SchedulerBinding.instance.addPostFrameCallback((_) => _dispose());
  }

  void _dispose() {
    if (_disposed) return;
    _disposed = true;
    source._departures.remove(this);
    controller.dispose();
    from.dispose();
  }

  static B? _laidOut<B extends RenderBox>(B? box) =>
      box != null && box.attached && box.hasSize ? box : null;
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

/// Relays out [flight]'s render objects whenever it moves on.
mixin _FollowsFlight on RenderObject {
  _Flight get flight;
  set flight(_Flight value);

  void _follow(_Flight? from, _Flight to) {
    if (identical(from, to)) return;
    if (attached) {
      from?.controller.removeListener(markNeedsLayout);
      to.controller.addListener(markNeedsLayout);
    }
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    flight.controller.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    flight.controller.removeListener(markNeedsLayout);
    super.detach();
  }
}

/// Fills the overlay, lays out what flies as its destination is laid out,
/// and paints it where the text flies now.
class _RenderFlightPlacement extends RenderProxyBox with _FollowsFlight {
  _RenderFlightPlacement({required _Flight flight, required this.frame})
    : _flight = flight;

  RenderBox? Function() frame;

  @override
  _Flight get flight => _flight;
  _Flight _flight;
  @override
  set flight(_Flight value) {
    _follow(_flight, value);
    _flight = value;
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
    final frame = this.frame();
    final toGlobal = getTransformTo(null);
    final toThis = Matrix4.tryInvert(toGlobal);
    if (child == null || frame == null || toThis == null) return;
    final transform = _flight._transformOf(child);
    if (transform == null) return;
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
    if (clip == null) return paintChild(context, offset);
    context.pushClipRect(
      needsCompositing,
      offset,
      MatrixUtils.transformRect(toThis, clip),
      paintChild,
    );
  }
}

/// The [TurnFlight] text lands on, as it flies: the box it flies in, with
/// what the shuttle builder built from the text it was and [child], the text
/// it lands as.
class _FlyingSite extends StatelessWidget {
  const _FlyingSite({required this.flight, required this.child});

  final _Flight flight;
  final Widget child;

  @override
  Widget build(BuildContext context) => _FlyingSiteBox(
    flight: flight,
    child: flight._builder(
      context,
      flight.progress,
      _FromView(flight: flight),
      _LandingView(flight: flight, child: child),
    ),
  );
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

/// The box the text flies in: it springs from the size of the text where it
/// left to the size of the [TurnFlight] it lands on.
class _RenderFlyingSite extends RenderProxyBox with _FollowsFlight {
  _RenderFlyingSite(this._flight);

  @override
  _Flight get flight => _flight;
  _Flight _flight;
  @override
  set flight(_Flight value) {
    if (identical(value, _flight)) return;
    if (identical(_flight._flyingBox, this)) _flight._flyingBox = null;
    _follow(_flight, value);
    _flight = value;
    if (attached) value._flyingBox = this;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _flight._flyingBox = this;
  }

  @override
  void detach() {
    if (identical(_flight._flyingBox, this)) _flight._flyingBox = null;
    super.detach();
  }

  @override
  void performLayout() {
    size = constraints.constrain(_flight._flyingSize());
    child?.layout(BoxConstraints.tight(size));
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
}

class _FromView extends LeafRenderObjectWidget {
  const _FromView({required this.flight});

  final _Flight flight;

  @override
  _RenderFromView createRenderObject(BuildContext context) =>
      _RenderFromView(flight);

  @override
  void updateRenderObject(BuildContext context, _RenderFromView renderObject) {
    renderObject.flight = flight;
  }
}

/// The text as it left, at the size it had there.
class _RenderFromView extends RenderBox with _FollowsFlight {
  _RenderFromView(this._flight);

  @override
  _Flight get flight => _flight;
  _Flight _flight;
  @override
  set flight(_Flight value) {
    _follow(_flight, value);
    _flight = value;
  }

  @override
  void performLayout() {
    size = constraints.constrain(_flight.from.bounds.size * _flight._fromScale);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final from = _flight.from;
    final canvas = context.canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..scale(_flight._fromScale)
      ..translate(-from.bounds.left, -from.bounds.top);
    from.paint(canvas);
    canvas.restore();
  }
}

class _LandingView extends SingleChildRenderObjectWidget {
  const _LandingView({required this.flight, required super.child});

  final _Flight flight;

  @override
  _RenderLandingView createRenderObject(BuildContext context) =>
      _RenderLandingView(flight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLandingView renderObject,
  ) {
    renderObject.flight = flight;
  }
}

/// The text as it lands: the destination's child, laid out as it is there,
/// from the top corner on the side the lines start.
class _RenderLandingView extends RenderShiftedBox with _FollowsFlight {
  _RenderLandingView(this._flight) : super(null);

  @override
  _Flight get flight => _flight;
  _Flight _flight;
  @override
  set flight(_Flight value) {
    _follow(_flight, value);
    _flight = value;
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(_flight._siteConstraints, parentUsesSize: true);
    size = constraints.constrain(child.size);
    (child.parentData! as BoxParentData).offset =
        _flight._direction == TextDirection.rtl
        ? Offset(size.width - child.size.width, 0)
        : Offset.zero;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      false;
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
    if (state._flight == null) super.paint(context, offset);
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

/// The text of a [TurnFlight]: hidden while text lands on it, and painting
/// the text that left it while that has no place to land.
class _RenderTurnFlight extends RenderProxyBox implements TextSnapshotBoundary {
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

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_hidden) super.paint(context, offset);
    for (final flight in state._departures) {
      flight._paintAtSource(context.canvas, offset, this);
    }
  }
}
