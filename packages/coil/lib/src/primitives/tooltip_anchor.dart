/// @docImport 'package:motor_widgets/motor_widgets.dart';
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:coil/src/foundation/input_modality.dart';
import 'package:coil/src/foundation/motion.dart';
import 'package:coil/src/foundation/theme.dart';
import 'package:coil/src/primitives/anchored_overlay_portal.dart';
import 'package:coil/src/primitives/intents.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// Builds a tooltip's bubble around [content], given the 0→1 presence to
/// animate it with.
typedef CoilTooltipBubbleBuilder =
    Widget Function(
      BuildContext context,
      Animation<double> presence,
      Widget content,
    );

/// The side of its trigger a tooltip bubble prefers.
///
/// It flips to the opposite side when there's no room.
enum CoilTooltipSide {
  /// Above the trigger.
  top,

  /// Below the trigger.
  bottom,

  /// Before the trigger's start: left of it in left-to-right text.
  start,

  /// Past the trigger's end: right of it in left-to-right text.
  end,
}

/// What a tooltip bubble lines up with along its trigger's edge.
enum CoilTooltipFollow {
  /// The trigger's center.
  trigger,

  /// The hovering pointer, following it as it moves, for a long trigger
  /// such as a resize strip.
  ///
  /// Without a hovering pointer, the trigger's center.
  pointer,

  /// Follows the hovering pointer on a spring, pulled toward the trigger's
  /// center more strongly on small controls than on long edges.
  ///
  /// Without a hovering pointer or under reduced motion, stays centered.
  magnetic,
}

/// The motion of a bubble's presence: in on `quick`, out on `quickExit`.
///
/// Under reduced motion an overlay only fades, so it's `fade` and
/// `fadeExit` there.
Motion _presenceMotion(
  BuildContext context,
  CoilMotion? override, {
  required bool show,
}) {
  final tokens = CoilTheme.motionOf(context, override: override);
  if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
    return show ? tokens.fade : tokens.fadeExit;
  }
  return show ? tokens.quick : tokens.quickExit;
}

/// The behavior of a tooltip: when it shows, where, and how it springs in
/// and out.
///
/// The look comes from [bubble].
///
/// * Pointer: it opens after [hoverDelay] of hovering, or at once on
///   keyboard focus, and closes on leave, blur, Esc or pointer-down. Within
///   [skipDelay] of another tooltip closing it opens without the delay.
/// * Touch: on Android a long-press shows it while the finger stays down,
///   without firing [child]. iOS shows none.
///
/// The bubble sits [gap] from [child] on its [side], or on the opposite
/// side when there's no room, lined up as [follow] says. Its enter and
/// exit are whatever [bubble] builds from the presence; Coil's tooltip
/// blur-fades and slides in with [CoilTooltipSlide]. Under
/// reduced motion the presence springs on `fade`. It follows [child] every
/// frame while [child] moves in layout, without rebuilding the bubble.
///
/// [semanticLabel] merges into [child]'s semantics as its tooltip; the
/// bubble itself stays out of the semantics tree, so it's announced once.
///
/// Inside a [CoilTooltipAnchorGroup], the group shows one bubble for all
/// its anchors. To show and hide the bubble yourself, use
/// [CoilTooltipAnchor.controlled].
class CoilTooltipAnchor extends StatefulWidget {
  /// Creates a tooltip anchor around [child] that opens on its own
  /// triggers.
  const CoilTooltipAnchor({
    required this.content,
    required String this.semanticLabel,
    required this.bubble,
    required this.child,
    super.key,
    this.side = CoilTooltipSide.top,
    this.follow = CoilTooltipFollow.magnetic,
    this.motion,
  }) : presence = null;

  /// Creates a tooltip anchor whose bubble shows while [presence] is above
  /// 0, for a component that decides itself when its bubble shows, like a
  /// slider's value over a pressed thumb.
  ///
  /// It has no triggers, adds nothing to [child]'s semantics and ignores
  /// any [CoilTooltipAnchorGroup]. [presence] drives the transition the
  /// [bubble] builds and the slide, so drive it with the spring the
  /// component wants, from 0 (hidden) to 1 (shown).
  const CoilTooltipAnchor.controlled({
    required Animation<double> this.presence,
    required this.content,
    required this.bubble,
    required this.child,
    super.key,
    this.side = CoilTooltipSide.top,
    this.follow = CoilTooltipFollow.trigger,
  }) : semanticLabel = null,
       motion = null;

  /// What the bubble shows.
  final Widget content;

  /// The tooltip text for screen readers, or null for a controlled anchor.
  final String? semanticLabel;

  /// The bubble's 0→1 presence for a controlled anchor; null for one that
  /// opens on its own triggers.
  final Animation<double>? presence;

  /// Builds the bubble around [content].
  final CoilTooltipBubbleBuilder bubble;

  /// What the tooltip is for.
  final Widget child;

  /// The side of [child] the bubble prefers.
  ///
  /// Inside a [CoilTooltipAnchorGroup], the group's side counts instead.
  final CoilTooltipSide side;

  /// What the bubble lines up with along [child]'s edge.
  ///
  /// In a group, each trigger keeps its own follow behavior.
  final CoilTooltipFollow follow;

  /// Overrides the theme's motion tokens.
  ///
  /// Unused by a controlled anchor.
  final CoilMotion? motion;

  /// How long a pointer hovers before the tooltip opens.
  static const hoverDelay = Duration(milliseconds: 200);

  /// Within this long of a tooltip closing, the next opens at once.
  static const skipDelay = Duration(milliseconds: 300);

  /// The gap between the trigger and the bubble.
  static const gap = 8.0;

  @override
  State<CoilTooltipAnchor> createState() => _CoilTooltipAnchorState();
}

class _CoilTooltipAnchorState extends State<CoilTooltipAnchor>
    with SingleFixedTickerProviderStateMixin {
  /// When any tooltip last closed, for [CoilTooltipAnchor.skipDelay].
  static Duration? _lastClosed;
  static final _clock = Stopwatch()..start();

  final _portal = OverlayPortalController(debugLabel: 'CoilTooltip');

  /// Created in [initState]: a fixed-rate ticker needs a live context, so it
  /// can't be created lazily from [dispose].
  late final SingleMotionController _presence;
  Timer? _delay;
  bool _shown = false;

  /// Sample even during the delay, so the bubble opens at the latest
  /// position. Only the visible bubble's placement listens.
  final _pointer = ValueNotifier<Offset?>(null);

  /// The group showing this anchor's tooltip, if any.
  _CoilTooltipAnchorGroupState? _group;

  @override
  void initState() {
    super.initState();
    _presence = SingleMotionController(
      motion: const Motion.instant(),
      vsync: this,
      velocityTracking: const VelocityTracking.off(),
      debugLabel: 'CoilTooltipAnchor.presence',
    )..addStatusListener(_onStatus);
    widget.presence?.addStatusListener(_onControlledStatus);
    _syncControlled();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A controlled anchor shows its own bubble, never the group's.
    _group = widget.presence == null
        ? context.dependOnInheritedWidgetOfExactType<_GroupScope>()?.group
        : null;
  }

  @override
  void didUpdateWidget(CoilTooltipAnchor oldWidget) {
    super.didUpdateWidget(oldWidget);
    assert(
      (oldWidget.presence == null) == (widget.presence == null),
      'A CoilTooltipAnchor cannot switch between controlled and not.',
    );
    if (widget.presence != oldWidget.presence) {
      oldWidget.presence?.removeStatusListener(_onControlledStatus);
      widget.presence?.addStatusListener(_onControlledStatus);
      _syncControlled();
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    if (_shown) _lastClosed = _clock.elapsed;
    _group?._forget(this);
    widget.presence?.removeStatusListener(_onControlledStatus);
    _presence.dispose();
    _pointer.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status.isDismissed && !_shown && _portal.isShowing) _portal.hide();
  }

  void _onControlledStatus(AnimationStatus _) => _syncControlled();

  /// A controlled bubble is in the overlay while its presence isn't 0.
  void _syncControlled() {
    final presence = widget.presence;
    if (presence == null) return;
    if (presence.isDismissed) {
      if (_portal.isShowing) _portal.hide();
    } else if (!_portal.isShowing) {
      _portal.show();
    }
  }

  void _show() {
    _delay?.cancel();
    if (_shown || !mounted) return;
    _shown = true;
    if (_group case final group?) return group._show(this);
    if (!_portal.isShowing) _portal.show();
    _presence
      ..motion = _presenceMotion(context, widget.motion, show: true)
      ..animateTo(1);
  }

  void _hide() {
    _delay?.cancel();
    if (!_shown) return;
    _shown = false;
    _lastClosed = _clock.elapsed;
    if (_group case final group?) return group._hide(this);
    _presence
      ..motion = _presenceMotion(context, widget.motion, show: false)
      ..animateTo(0);
  }

  void _showAfterDelay() {
    final last = _lastClosed;
    final skip =
        last != null && _clock.elapsed - last < CoilTooltipAnchor.skipDelay;
    if (skip) return _show();
    _delay?.cancel();
    _delay = Timer(CoilTooltipAnchor.hoverDelay, _show);
  }

  void _onFocusChange(bool focused) {
    if (!focused) return _hide();
    if (CoilInputModality.instance.value == CoilModality.keyboard) {
      _showCentered();
    }
  }

  void _showCentered() {
    _pointer.value = null;
    _show();
  }

  /// Escape hides a shown tooltip.
  ///
  /// While it's hidden the key goes on to the popup around the trigger, if
  /// any.
  late final _dismiss = CoilDefaultAction<CoilDismissIntent>(
    context: context,
    isEnabled: (_) => _shown,
    onInvoke: (_) => _hide(),
  );

  @override
  Widget build(BuildContext context) {
    final presence = widget.presence ?? _presence;
    // Built here, not in the overlay builder, which runs on every layout
    // while the anchor moves: then only the placement updates.
    final bubble = ExcludeSemantics(
      child: widget.bubble(context, presence, widget.content),
    );
    final portal = AnchoredOverlayPortal(
      controller: _portal,
      overlayChildBuilder: (context, info) => _Follow(
        size: info.childSize,
        transform: info.childPaintTransform,
        side: widget.side,
        pointer: _pointer,
        follow: widget.follow,
        motion: widget.motion,
        child: bubble,
      ),
      child: _trigger(),
    );
    final semanticLabel = widget.semanticLabel;
    if (semanticLabel == null) return portal;
    // One node: the trigger's label with the tooltip as its hint.
    return MergeSemantics(
      child: Semantics(
        tooltip: semanticLabel,
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: _onFocusChange,
          child: Shortcuts(
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.escape): CoilDismissIntent(),
            },
            child: Actions(
              actions: {CoilDismissIntent: _dismiss},
              child: portal,
            ),
          ),
        ),
      ),
    );
  }

  /// [CoilTooltipAnchor.child] with the pointer and long-press triggers.
  Widget _trigger() {
    final controlled = widget.presence != null;
    final tracks = widget.follow != CoilTooltipFollow.trigger;
    if (controlled && !tracks) return widget.child;
    final region = MouseRegion(
      onEnter: (event) {
        if (!CoilInputModality.canHover(event.kind)) return;
        if (tracks) _pointer.value = event.localPosition;
        if (!controlled) _showAfterDelay();
      },
      onHover: tracks ? (event) => _pointer.value = event.localPosition : null,
      onExit: (_) {
        // A closing bubble leaves where it was, not back at the center.
        if (controlled) {
          _pointer.value = null;
        } else {
          _hide();
        }
      },
      child: widget.child,
    );
    if (controlled) return region;
    final android = CoilTheme.platformOf(context) == TargetPlatform.android;
    Widget trigger = Listener(
      onPointerDown: (_) => _hide(),
      child: region,
    );
    if (android) {
      trigger = GestureDetector(
        onLongPressStart: (_) => _showCentered(),
        onLongPressEnd: (_) => _hide(),
        onLongPressCancel: _hide,
        child: trigger,
      );
    }
    return trigger;
  }
}

/// Gives the [CoilTooltipAnchor]s below one shared bubble: moving from one
/// to the next, it glides there on the theme's `quick` spring instead of
/// closing and opening again, as in a toolbar.
///
/// [bubble] builds it around the current anchor's
/// [CoilTooltipAnchor.content]; let its size and content follow changes of
/// the content. The content it gets is keyed by the anchor and the
/// content's own key, so a [MotionSwitcher] around it switches when the
/// bubble moves to another anchor or the content's key changes.
class CoilTooltipAnchorGroup extends StatefulWidget {
  /// Creates a tooltip group around [child].
  const CoilTooltipAnchorGroup({
    required this.bubble,
    required this.child,
    super.key,
    this.side = CoilTooltipSide.top,
    this.motion,
  });

  /// The side of each trigger the shared bubble prefers.
  final CoilTooltipSide side;

  /// Builds the shared bubble around the current anchor's content.
  final CoilTooltipBubbleBuilder bubble;

  /// The area holding the anchors.
  final Widget child;

  /// Overrides the theme's motion tokens.
  final CoilMotion? motion;

  @override
  State<CoilTooltipAnchorGroup> createState() => _CoilTooltipAnchorGroupState();
}

class _CoilTooltipAnchorGroupState extends State<CoilTooltipAnchorGroup>
    with SingleFixedTickerProviderStateMixin {
  final _portal = OverlayPortalController(debugLabel: 'CoilTooltipGroup');
  final _area = GlobalKey(debugLabel: 'CoilTooltipGroup.area');

  /// Created in [initState]: a fixed-rate ticker needs a live context, so it
  /// can't be created lazily from [dispose].
  late final SingleMotionController _presence;

  /// The anchor the bubble is on, also while it springs out.
  _CoilTooltipAnchorState? _anchor;

  /// Whether the bubble is wanted.
  bool _open = false;

  /// Bumps when the bubble appears from nothing, so it starts on its anchor
  /// instead of gliding from where it last was.
  int _session = 0;

  @override
  void initState() {
    super.initState();
    _presence = SingleMotionController(
      motion: const Motion.instant(),
      vsync: this,
      velocityTracking: const VelocityTracking.off(),
      debugLabel: 'CoilTooltipGroup.presence',
    )..addStatusListener(_onStatus);
  }

  @override
  void dispose() {
    _presence.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status.isDismissed && !_open && _portal.isShowing) _portal.hide();
  }

  void _show(_CoilTooltipAnchorState anchor) {
    setState(() {
      if (_presence.value == 0) _session++;
      _anchor = anchor;
      _open = true;
    });
    if (!_portal.isShowing) _portal.show();
    _presence
      ..motion = _presenceMotion(context, widget.motion, show: true)
      ..animateTo(1);
  }

  /// An anchor left the tree: the bubble has nothing to point at.
  ///
  /// The tree is locked while it disposes, so the bubble goes after the
  /// frame.
  void _forget(_CoilTooltipAnchorState anchor) {
    if (_anchor != anchor) return;
    _anchor = null;
    _open = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _open) return;
      _presence.value = 0;
      if (_portal.isShowing) _portal.hide();
    });
  }

  void _hide(_CoilTooltipAnchorState anchor) {
    if (_anchor != anchor || !_open) return;
    _open = false;
    _presence
      ..motion = _presenceMotion(context, widget.motion, show: false)
      ..animateTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final anchor = _anchor;
    // Built here, not in the overlay builder, which runs on every layout.
    final bubble = anchor == null
        ? null
        : ExcludeSemantics(
            child: widget.bubble(
              context,
              _presence,
              KeyedSubtree(
                key: ValueKey((anchor, anchor.widget.content.key)),
                child: anchor.widget.content,
              ),
            ),
          );
    return AnchoredOverlayPortal(
      controller: _portal,
      overlayChildBuilder: (context, info) {
        if (anchor == null || !anchor.mounted || bubble == null) {
          return const SizedBox.shrink();
        }
        final box = anchor.context.findRenderObject();
        final area = _area.currentContext?.findRenderObject();
        if (box is! RenderBox || area is! RenderBox || !box.attached) {
          return const SizedBox.shrink();
        }
        return _Follow(
          key: ValueKey(_session),
          grouped: true,
          size: box.size,
          transform: info.childPaintTransform.clone()
            ..multiply(box.getTransformTo(area)),
          side: widget.side,
          pointer: anchor._pointer,
          follow: anchor.widget.follow,
          motion: widget.motion,
          child: bubble,
        );
      },
      child: _GroupScope(
        group: this,
        child: KeyedSubtree(key: _area, child: widget.child),
      ),
    );
  }
}

class _GroupScope extends InheritedWidget {
  const _GroupScope({required this.group, required super.child});

  final _CoilTooltipAnchorGroupState group;

  @override
  bool updateShouldNotify(_GroupScope oldWidget) => oldWidget.group != group;
}

/// Hover storyboard:
///
///   Delay   Collect samples without running a spring.
///   Reveal  Start at the latest sample; only the entrance slides.
///   Follow  Retarget one quick spring, including across a toolbar.
///   Rest    Drop the resampling layer. Exit without recentering.
class _Follow extends StatelessWidget {
  const _Follow({
    required this.size,
    required this.transform,
    required this.side,
    required this.pointer,
    required this.follow,
    required this.motion,
    required this.child,
    this.grouped = false,
    super.key,
  });

  final Size size;
  final Matrix4 transform;
  final CoilTooltipSide side;
  final ValueListenable<Offset?> pointer;
  final CoilTooltipFollow follow;
  final CoilMotion? motion;
  final Widget child;
  final bool grouped;

  /// At this edge length the pointer and center have equal weight. On a
  /// small icon the bubble leans just a few pixels; on a wide hit area it
  /// can follow all the way across without straying far from the pointer.
  static const _halfResponse = 64.0;

  @override
  Widget build(BuildContext context) {
    final anchor = MatrixUtils.transformRect(transform, Offset.zero & size);
    final horizontal =
        side == CoilTooltipSide.top || side == CoilTooltipSide.bottom;
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final magnetic = follow == CoilTooltipFollow.magnetic && !reduced;
    final tracks = magnetic || follow == CoilTooltipFollow.pointer;
    Widget place(Rect position, {bool moving = false}) => _BubblePlacement(
      anchor: anchor,
      side: side,
      position: position,
      moving: moving,
      child: child,
    );
    if (!tracks && !grouped) return IgnorePointer(child: place(anchor));

    final quick = CoilTheme.motionOf(context, override: motion).quick;
    Rect shift(double distance) => anchor.shift(
      horizontal ? Offset(distance, 0) : Offset(0, distance),
    );
    return IgnorePointer(
      child: ValueListenableBuilder(
        valueListenable: pointer,
        builder: (context, local, _) {
          var distance = 0.0;
          if (tracks && local != null) {
            final delta =
                MatrixUtils.transformPoint(transform, local) - anchor.center;
            final length = horizontal ? anchor.width : anchor.height;
            distance = horizontal ? delta.dx : delta.dy;
            if (magnetic) distance *= length / (length + _halfResponse);
          }
          if (grouped) {
            // Same spring for a move within a button and a handoff. Two
            // superimposed springs would kick on crossing a boundary.
            final target = shift(distance);
            return MotionBuilder<Rect>(
              value: target,
              converter: MotionConverter.rect,
              active: !reduced && follow != CoilTooltipFollow.pointer,
              motion: quick,
              builder: (_, rect, _) => place(rect, moving: rect != target),
            );
          }
          if (!magnetic) return place(shift(distance));
          // Animate only the bias. A layout change still moves the whole
          // bubble immediately with its anchor.
          return SingleMotionBuilder(
            value: distance,
            motion: quick,
            builder: (_, value, _) =>
                place(shift(value), moving: value != distance),
          );
        },
      ),
    );
  }
}

/// Pick a side from the real [anchor], draw at [position]. Pointer motion
/// never changes which side fits, even while the label is resizing.
class _BubblePlacement extends SingleChildRenderObjectWidget {
  const _BubblePlacement({
    required this.anchor,
    required this.side,
    required this.position,
    required this.moving,
    super.child,
  });

  /// The trigger's rect in the overlay.
  final Rect anchor;

  final CoilTooltipSide side;

  final Rect position;
  final bool moving;

  @override
  _RenderBubblePlacement createRenderObject(BuildContext context) =>
      _RenderBubblePlacement(
        anchor: anchor,
        side: side,
        position: position,
        moving: moving,
        textDirection: Directionality.of(context),
        safeArea: MediaQuery.paddingOf(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderBubblePlacement renderObject,
  ) {
    renderObject
      ..anchor = anchor
      ..side = side
      ..position = position
      ..moving = moving
      ..textDirection = Directionality.of(context)
      ..safeArea = MediaQuery.paddingOf(context);
  }
}

/// Lays the bubble out at rest on its anchor and paints the glide as a
/// resample of it (a matrix image filter), as the popover's grow does.
///
/// Moved by layout, the text would snap to the pixel grid on every frame.
/// While the bubble resizes, its centered content stays put.
class _RenderBubblePlacement extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  _RenderBubblePlacement({
    required this._anchor,
    required this._side,
    required this._position,
    required this._moving,
    required this._textDirection,
    required this._safeArea,
  });

  static const _edge = 8.0;

  /// The placement [descendant] is drawn in, if any.
  static _RenderBubblePlacement? maybeOf(RenderObject descendant) {
    for (var node = descendant.parent; node != null; node = node.parent) {
      if (node is _RenderBubblePlacement) return node;
    }
    return null;
  }

  Rect get anchor => _anchor;
  Rect _anchor;
  set anchor(Rect value) {
    if (value == _anchor) return;
    _anchor = value;
    markNeedsLayout();
  }

  CoilTooltipSide get side => _side;
  CoilTooltipSide _side;
  set side(CoilTooltipSide value) {
    if (value == _side) return;
    _side = value;
    markNeedsLayout();
  }

  Rect get position => _position;
  Rect _position;
  set position(Rect value) {
    if (value == _position) return;
    _position = value;
    markNeedsPaint();
  }

  bool get moving => _moving;
  bool _moving;
  set moving(bool value) {
    if (value == _moving) return;
    _moving = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  TextDirection get textDirection => _textDirection;
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  EdgeInsets get safeArea => _safeArea;
  EdgeInsets _safeArea;
  set safeArea(EdgeInsets value) {
    if (value == _safeArea) return;
    _safeArea = value;
    markNeedsLayout();
  }

  /// Which way the bubble is from its trigger, picked in layout.
  AxisDirection get direction => _direction;
  AxisDirection _direction = AxisDirection.up;

  @override
  bool get alwaysNeedsCompositing => _moving;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  /// The preferred side as a direction from the trigger.
  AxisDirection get _preferred {
    final ltr = _textDirection == TextDirection.ltr;
    return switch (_side) {
      CoilTooltipSide.top => AxisDirection.up,
      CoilTooltipSide.bottom => AxisDirection.down,
      CoilTooltipSide.start => ltr ? AxisDirection.left : AxisDirection.right,
      CoilTooltipSide.end => ltr ? AxisDirection.right : AxisDirection.left,
    };
  }

  late Rect _bounds;

  double _room(AxisDirection direction) => switch (direction) {
    AxisDirection.up => _anchor.top - _bounds.top,
    AxisDirection.down => _bounds.bottom - _anchor.bottom,
    AxisDirection.left => _anchor.left - _bounds.left,
    AxisDirection.right => _bounds.right - _anchor.right,
  };

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) return;
    final insets = _safeArea + const EdgeInsets.all(_edge);
    _bounds = insets.deflateRect(Offset.zero & size);
    child.layout(
      BoxConstraints.loose(size).deflate(insets),
      parentUsesSize: true,
    );
    final preferred = _preferred;
    final opposite = flipAxisDirection(preferred);
    final extent = axisDirectionToAxis(preferred) == Axis.vertical
        ? child.size.height
        : child.size.width;
    // When neither fits, take the roomier side and keep the label on screen.
    _direction =
        _room(preferred) >= extent + CoilTooltipAnchor.gap ||
            _room(preferred) >= _room(opposite)
        ? preferred
        : opposite;
  }

  /// Clamp the painted position, not just the destination, so a moving or
  /// growing bubble can't stray outside the safe area between frames.
  Offset _place(Rect anchor) {
    final bubble = child!.size;
    const gap = CoilTooltipAnchor.gap;
    final x = anchor.center.dx - bubble.width / 2;
    final y = anchor.center.dy - bubble.height / 2;
    final origin = switch (_direction) {
      AxisDirection.up => Offset(x, anchor.top - gap - bubble.height),
      AxisDirection.down => Offset(x, anchor.bottom + gap),
      AxisDirection.left => Offset(anchor.left - gap - bubble.width, y),
      AxisDirection.right => Offset(anchor.right + gap, y),
    };
    return Offset(
      origin.dx.clamp(
        _bounds.left,
        math.max(_bounds.left, _bounds.right - bubble.width),
      ),
      origin.dy.clamp(
        _bounds.top,
        math.max(_bounds.top, _bounds.bottom - bubble.height),
      ),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final at = _place(_position);
    if (!_moving) {
      layer = null;
      context.paintChild(child, offset + at);
      return;
    }
    final origin = _place(_anchor);
    layer = _pushTranslation(
      context,
      layer,
      at - origin,
      child,
      offset + origin,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _place(_position);
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return result.addWithPaintOffset(
      offset: _place(_position),
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }
}

/// Paints [child] at [origin] moved by [move], as a resample of it drawn at
/// rest (a matrix image filter): text moves as one image instead of
/// snapping to the pixel grid each frame.
///
/// Returns the layer to keep.
ImageFilterLayer _pushTranslation(
  PaintingContext context,
  ContainerLayer? oldLayer,
  Offset move,
  RenderBox child,
  Offset origin,
) {
  final filter = ImageFilter.matrix(
    Matrix4.translationValues(move.dx, move.dy, 0).storage,
  );
  final layer = switch (oldLayer) {
    final ImageFilterLayer layer => layer..imageFilter = filter,
    _ => ImageFilterLayer(imageFilter: filter),
  };
  context.pushLayer(
    layer,
    (context, offset) => context.paintChild(child, offset),
    origin,
  );
  return layer;
}

/// A tooltip bubble's slide: [child] is drawn [distance] closer to the
/// trigger at [presence] 0 and moves out to rest at 1, away from the
/// trigger of the [CoilTooltipAnchor] whose bubble it's in, on whichever
/// side the bubble sits.
///
/// Under reduced motion it doesn't move.
///
/// Like the rest of an enter transition it belongs in the anchor's bubble
/// builder, around the bubble:
///
/// ```dart
/// bubble: (context, presence, content) => CoilBlurFade(
///   presence: presence,
///   scale: 1,
///   child: CoilTooltipSlide(
///     presence: presence,
///     child: CoilTooltipBubble(child: content),
///   ),
/// ),
/// ```
///
/// The slide is painted as a resample of [child] drawn at rest, so text
/// moves as one image. A spring's overshoot is kept.
class CoilTooltipSlide extends SingleChildRenderObjectWidget {
  /// Creates a slide driven by [presence].
  const CoilTooltipSlide({
    required this.presence,
    required super.child,
    super.key,
    this.distance = 4,
  });

  /// 0 (gone) to 1 (at rest).
  final Animation<double> presence;

  /// How far from rest [child] is at presence 0, in logical pixels.
  final double distance;

  double _distance(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false ? 0 : distance;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTooltipSlide(presence: presence, distance: _distance(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderTooltipSlide)
      ..presence = presence
      ..distance = _distance(context);
  }
}

class _RenderTooltipSlide extends RenderProxyBox {
  _RenderTooltipSlide({
    required this._presence,
    required this._distance,
  });

  Animation<double> get presence => _presence;
  Animation<double> _presence;
  set presence(Animation<double> value) {
    if (value == _presence) return;
    if (attached) _presence.removeListener(_onPresence);
    _presence = value;
    if (attached) _presence.addListener(_onPresence);
    _onPresence();
  }

  double get distance => _distance;
  double _distance;
  set distance(double value) {
    if (value == _distance) return;
    _distance = value;
    _onPresence();
  }

  /// Whether it's mid-slide, so painted through a matrix filter.
  bool _sliding = false;

  bool get _shouldSlide => _distance != 0 && _presence.value != 1;

  void _onPresence() {
    final sliding = _shouldSlide;
    if (sliding != _sliding) {
      _sliding = sliding;
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _sliding;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _presence.addListener(_onPresence);
    _sliding = _shouldSlide;
  }

  @override
  void detach() {
    _presence.removeListener(_onPresence);
    super.detach();
  }

  /// Back toward the trigger, on whichever side the bubble sits.
  Offset get _offset {
    if (!_sliding) return Offset.zero;
    final placement = _RenderBubblePlacement.maybeOf(this);
    assert(
      placement != null,
      'CoilTooltipSlide must be inside a CoilTooltipAnchor bubble.',
    );
    final away = _distance * (1 - _presence.value);
    return switch (placement?.direction ?? AxisDirection.up) {
      AxisDirection.up => Offset(0, away),
      AxisDirection.down => Offset(0, -away),
      AxisDirection.left => Offset(away, 0),
      AxisDirection.right => Offset(-away, 0),
    };
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (!_sliding) {
      layer = null;
      context.paintChild(child, offset);
      return;
    }
    layer = _pushTranslation(context, layer, _offset, child, offset);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _offset;
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return result.addWithPaintOffset(
      offset: _offset,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }
}
