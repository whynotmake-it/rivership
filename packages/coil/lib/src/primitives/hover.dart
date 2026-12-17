import 'package:coil/src/foundation/input_modality.dart';
import 'package:coil/src/foundation/motion.dart';
import 'package:coil/src/foundation/theme.dart';
import 'package:coil/src/primitives/active_item.dart';
import 'package:coil/src/primitives/layer.dart';
import 'package:coil/src/primitives/motion_layer.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// Which direction dead-space resolution measures along in a [CoilHoverRegion].
enum CoilHoverAxis {
  /// Horizontal strips (tabs, breadcrumbs): closest along x, breaking ties by
  /// y.
  x,

  /// Vertical lists (sidebars, menus): closest along y, breaking ties by x.
  y,

  /// 2-D grids (cards, calendars): closest by Euclidean distance to each
  /// item's edges.
  xy,
}

/// What a [CoilHoverRegion] knows: which item is lit.
@immutable
class CoilHoverState {
  /// Creates a hover state snapshot.
  const CoilHoverState({
    required this.activeIndex,
    required this.session,
    required this.pointerInside,
  });

  /// The lit item: under the pointer, or holding keyboard focus.
  ///
  /// Null when none. Items without an explicit [CoilHoverItem.index] receive
  /// a unique negative identifier.
  final int? activeIndex;

  /// Counts pointer entries.
  ///
  /// It steps when the pointer, having entered the region, first lights an
  /// item, so a highlight keyed on it fades in at that item instead of
  /// sliding over from where it was last.
  final int session;

  /// Whether a mouse is inside the region.
  final bool pointerInside;

  @override
  bool operator ==(Object other) =>
      other is CoilHoverState &&
      other.activeIndex == activeIndex &&
      other.session == session &&
      other.pointerInside == pointerInside;

  @override
  int get hashCode => Object.hash(activeIndex, session, pointerInside);
}

/// Configures default hover dead-space and gap-click behavior for descendant
/// [CoilHoverRegion]s and [CoilHoverHighlight]s.
///
/// Unset values inherit from any enclosing [CoilHoverScope]; without one, every
/// region defaults to [nearest] = false (direct hits plus a 4 px seam hold) and
/// [gapClick] = true (clicking a lit seam or dead space activates the lit item)
/// with an unbounded [gapClickMaxDistance].
///
/// Wrap a single Coil component (such as `CoilSidebar` or `CoilCardGroup`), a
/// subtree, or an entire app to configure edge-to-edge dead-space splitting or
/// customize gap clicks without modifying component internals:
///
/// ```dart
/// CoilHoverScope(
///   nearest: false,
///   child: CoilSidebar(children: groups),
/// )
/// ```
///
/// Or cap gap-click reach on a spaced card grid:
///
/// ```dart
/// CoilHoverScope(
///   nearest: true,
///   gapClickMaxDistance: 16,
///   child: CoilCardGroup(children: cards),
/// )
/// ```
///
/// An explicit parameter on a descendant [CoilHoverRegion] or
/// [CoilHoverHighlight] always wins over the enclosing scope. Like
/// `CoilAdaptiveScope`, this uses an [InheritedTheme], so overlays (dropdowns,
/// selects, popovers) opened below it inherit its settings.
class CoilHoverScope extends StatelessWidget {
  /// Creates a hover scope.
  const CoilHoverScope({
    required this.child,
    super.key,
    this.nearest,
    this.gapClick,
    this.gapClickMaxDistance,
  });

  /// Whether gaps, disabled items and decorative widgets between items light
  /// the nearest enabled item, or null to inherit from an ancestor
  /// [CoilHoverScope] (defaulting to false).
  final bool? nearest;

  /// Whether a pointer click in a lit seam or dead space routes to the lit
  /// item's primary activator, or null to inherit from an ancestor
  /// [CoilHoverScope] (defaulting to true).
  final bool? gapClick;

  /// Maximum Euclidean distance from the lit item's edges at which a gap click
  /// is routed, or null to inherit from an ancestor [CoilHoverScope]
  /// (defaulting to unbounded within the lit span).
  final double? gapClickMaxDistance;

  /// The subtree.
  final Widget child;

  /// The nearest scoped [nearest] setting, if any.
  static bool? maybeNearestOf(BuildContext context) => _of(context)?.nearest;

  /// The nearest scoped [gapClick] setting, if any.
  static bool? maybeGapClickOf(BuildContext context) => _of(context)?.gapClick;

  /// The nearest scoped [gapClickMaxDistance] setting, if any.
  static double? maybeGapClickMaxDistanceOf(BuildContext context) =>
      _of(context)?.gapClickMaxDistance;

  static _CoilHoverOptions? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CoilHoverOptions>();

  @override
  Widget build(BuildContext context) {
    final parent = _of(context);
    return _CoilHoverOptions(
      nearest: nearest ?? parent?.nearest,
      gapClick: gapClick ?? parent?.gapClick,
      gapClickMaxDistance: gapClickMaxDistance ?? parent?.gapClickMaxDistance,
      child: child,
    );
  }
}

class _CoilHoverOptions extends InheritedTheme {
  const _CoilHoverOptions({
    required this.nearest,
    required this.gapClick,
    required this.gapClickMaxDistance,
    required super.child,
  });

  final bool? nearest;
  final bool? gapClick;
  final double? gapClickMaxDistance;

  // Overlays (popovers, menus, dialogs) carry the opener's hover scope.
  @override
  Widget wrap(BuildContext context, Widget child) => CoilHoverScope(
    nearest: nearest,
    gapClick: gapClick,
    gapClickMaxDistance: gapClickMaxDistance,
    child: child,
  );

  @override
  bool updateShouldNotify(_CoilHoverOptions oldWidget) =>
      nearest != oldWidget.nearest ||
      gapClick != oldWidget.gapClick ||
      gapClickMaxDistance != oldWidget.gapClickMaxDistance;
}

/// Tracks which of its [CoilHoverItem]s is lit, for a list, sidebar, tab
/// strip or grid.
///
/// An item lights when a hovering pointer is over it, or when it holds
/// keyboard focus. Touch never lights an item.
///
/// For the common gliding highlight behind custom items, [CoilHoverHighlight]
/// creates its own region automatically when none is above it:
///
/// ```dart
/// CoilHoverHighlight(
///   child: Column(
///     children: [
///       for (final item in items)
///         CoilHoverItem(
///           enabled: item.enabled,
///           builder: (context, active, _) =>
///               MyRow(item: item, active: active),
///         ),
///     ],
///   ),
/// )
/// ```
///
/// Wrap with [CoilHoverRegion] explicitly when you need to read
/// [CoilHoverRegion.maybeOf] without a [CoilHoverHighlight] (for a custom
/// [CoilMotionLayer] or shared field hover), wire a [CoilActiveItemController],
/// listen to [onActiveIndexChanged], use [hold], or place the region outside a
/// scroll view while [CoilHoverHighlight] sits inside the scrolled content.
///
/// By default ([nearest] resolves to false), only direct hits light an item,
/// plus a 4 px seam hold across hairline gaps between adjacent items so gliding
/// never blinks off. Set [nearest] to true — or wrap a subtree or built-in Coil
/// component in [CoilHoverScope] with `nearest: true` —
/// to split wider gaps, disabled [CoilHoverItem]s and purely decorative
/// elements equally from edge to edge. Wrap independent interactive controls
/// inside the region in [CoilHoverExclude] so hovering them does not light a
/// neighbor.
///
/// With [gapClick] enabled (the default), a pointer click that lands in a seam
/// or dead space while an item is lit routes to that item's activator.
/// A disabled item can share the highlight, but never forwards clicks.
class CoilHoverRegion extends StatefulWidget {
  /// Creates a hover region.
  const CoilHoverRegion({
    required this.child,
    super.key,
    this.axis = CoilHoverAxis.y,
    this.nearest,
    this.extendToEdges = false,
    this.gapClick,
    this.gapClickMaxDistance,
    this.followFocus = true,
    this.activeItem,
    this.onActiveIndexChanged,
    this.hold,
  });

  /// The items, anywhere below.
  final Widget child;

  /// The axis [nearest] measures along.
  final CoilHoverAxis axis;

  /// Whether gaps, disabled items and decorative widgets between items light
  /// the nearest enabled item, splitting their space equally from edge to
  /// edge.
  ///
  /// When null, inherits from the nearest [CoilHoverScope] and defaults to
  /// false: direct hits light items, and a 4 px seam between adjacent items
  /// holds the highlight so crossing hairline gaps never blinks off. Set to
  /// true (directly or via [CoilHoverScope]) to eliminate dead space across
  /// wider gaps, disabled items and decorative labels. Areas marked with
  /// [CoilHoverExclude] (or nested [CoilHoverRegion]s) remain unlit.
  final bool? nearest;

  /// When [nearest] is enabled, include space outside the items' bounding
  /// span up to the region's edges. Use for grids whose outer cells accept
  /// taps beyond their inset highlights, not for trailing space in a list.
  final bool extendToEdges;

  /// Whether a pointer click in a seam or dead space routes to the currently
  /// lit item's primary activator.
  ///
  /// When null, inherits from the nearest [CoilHoverScope] and defaults to
  /// true. Disabled items aren't gaps. Touch taps never route through gaps.
  final bool? gapClick;

  /// Maximum Euclidean distance from the lit item's edges at which a gap click
  /// is routed.
  ///
  /// When null, inherits from the nearest [CoilHoverScope] and defaults to
  /// unbounded (within the lit span).
  final double? gapClickMaxDistance;

  /// Whether an item that gets keyboard focus lights.
  ///
  /// Individual items can override this with [CoilHoverItem.followFocus].
  final bool followFocus;

  /// Shares the lit item with a list's [CoilActiveItemController].
  ///
  /// Hovering writes into it, and items the keyboard makes active light
  /// too. A pointer leaving the region clears an item it set.
  final CoilActiveItemController? activeItem;

  /// Called when the lit item changes.
  final ValueChanged<int?>? onActiveIndexChanged;

  /// While this returns true for the pointer's global position, moving or
  /// leaving doesn't change the lit item: the path from a row to the
  /// submenu it opened.
  final bool Function(Offset globalPosition)? hold;

  static int _nextAutoId = -1;

  /// Allocates a unique negative target identifier that never collides with
  /// non-negative indices.
  ///
  /// Used internally by index-free [CoilHoverItem]s and by multi-section
  /// components (such as sidebars) that share one hover region across
  /// independent menus.
  static int allocateId() => _nextAutoId--;

  /// The nearest region's state, if any.
  static CoilHoverState? maybeOf(BuildContext context) =>
      InheritedModel.inheritFrom<_CoilHoverScope>(context)?.state;

  @override
  State<CoilHoverRegion> createState() => _CoilHoverRegionState();
}

/// Hairline seam width between adjacent items: crossing a gap this narrow
/// holds the lit item instead of blinking off, and routes clicks to it.
const double _seam = 4;

class _CoilHoverRegionState extends State<CoilHoverRegion> {
  final _items = <int, _CoilHoverItemState>{};
  final _exclusions = <BuildContext>{};
  final _focused = <int>{};
  int? _activeIndex;
  int _session = 0;
  bool _pointerInside = false;
  bool _sessionPending = false;
  bool _gapCursor = false;
  Offset? _lastLocalPosition;
  bool _reevaluateScheduled = false;

  _CoilHoverRegionState? _parentRegion;
  _CoilHoverOptions? _options;

  bool get _nearest => widget.nearest ?? _options?.nearest ?? false;
  bool get _gapClick => widget.gapClick ?? _options?.gapClick ?? true;
  double? get _gapClickMaxDistance =>
      widget.gapClickMaxDistance ?? _options?.gapClickMaxDistance;

  CoilHoverState get _state => CoilHoverState(
    activeIndex: _activeIndex,
    session: _session,
    pointerInside: _pointerInside,
  );

  void _register(int index, _CoilHoverItemState item) => _items[index] = item;

  void _unregister(int index, _CoilHoverItemState item) {
    if (_items[index] != item) return;
    _items.remove(index);
    _focused.remove(index);
    // Called during unmount or dependency change: never setState
    // synchronously.
    if (_activeIndex == index) {
      _activeIndex = null;
      if (_pointerInside) _scheduleReevaluate();
    }
  }

  void _addExclusion(BuildContext exclude) => _exclusions.add(exclude);

  void _removeExclusion(BuildContext exclude) => _exclusions.remove(exclude);

  void _scheduleReevaluate() {
    if (_reevaluateScheduled || !mounted) return;
    _reevaluateScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _reevaluateScheduled = false;
      if (!mounted) return;
      final next = _pointerInside && _lastLocalPosition != null
          ? (_hitTest(_lastLocalPosition!) ?? _focusLitIndex)
          : _focusLitIndex;
      _setActive(next);
      _syncGapCursor();
    });
  }

  /// Lights [index] (or nothing).
  ///
  /// A shared [CoilActiveItemController] is the source of truth when there
  /// is one; [_show] applies its value.
  void _setActive(int? index) {
    final controller = widget.activeItem;
    if (controller == null) {
      _show(index);
      return;
    }
    if (index == null && controller.via == CoilModality.keyboard) return;
    controller.activate(index, via: CoilModality.pointer);
  }

  void _onController() => _show(widget.activeItem?.index);

  void _show(int? index) {
    if (index == _activeIndex) return;
    // A new session starts when something lights after nothing was, or on
    // the first light after the pointer entered: the highlight then fades
    // in where it is instead of sliding over.
    if (index != null && (_activeIndex == null || _sessionPending)) {
      _session++;
      _sessionPending = false;
    }
    setState(() {
      _activeIndex = index;
      _gapCursor = _computeGapCursor(index);
    });
    widget.onActiveIndexChanged?.call(index);
  }

  static double _distanceToRect(Rect rect, Offset position) {
    final dx = position.dx < rect.left
        ? rect.left - position.dx
        : position.dx > rect.right
        ? position.dx - rect.right
        : 0.0;
    final dy = position.dy < rect.top
        ? rect.top - position.dy
        : position.dy > rect.bottom
        ? position.dy - rect.bottom
        : 0.0;
    return Offset(dx, dy).distance;
  }

  Rect? _rectOf(_CoilHoverItemState item) {
    final region = context.findRenderObject();
    if (region is! RenderBox) return null;
    final box = item.context.findRenderObject();
    if (box is! RenderBox ||
        !box.attached ||
        !box.hasSize ||
        box.size.isEmpty) {
      return null;
    }
    return MatrixUtils.transformRect(
      box.getTransformTo(region),
      Offset.zero & box.size,
    );
  }

  bool _overDisabledItem(Offset position) => _items.values.any(
    (item) =>
        !item.widget.enabled && (_rectOf(item)?.contains(position) ?? false),
  );

  bool _computeGapCursor(int? index) {
    if (!_gapClick || !_pointerInside || index == null) return false;
    final item = _items[index];
    if (item == null || !item.widget.enabled || !item._hasActivator) {
      return false;
    }
    final maxDist = _gapClickMaxDistance;
    final pos = _lastLocalPosition;
    if (pos != null && _overDisabledItem(pos)) return false;
    if (maxDist != null && pos != null) {
      final rect = _rectOf(item);
      if (rect == null || _distanceToRect(rect, pos) > maxDist) return false;
    }
    return true;
  }

  void _syncGapCursor() {
    final next = _computeGapCursor(_activeIndex);
    if (next != _gapCursor && mounted) setState(() => _gapCursor = next);
  }

  int? _seamHold(Offset position, List<(int, Rect)> enabledRects) {
    final active = _activeIndex;
    if (active == null) return null;
    Rect? activeRect;
    for (final (index, rect) in enabledRects) {
      if (index == active) {
        activeRect = rect;
        break;
      }
    }
    if (activeRect == null) return null;
    final d = _distanceToRect(activeRect, position);
    if (d == 0 || d > _seam) return null;
    for (final (index, rect) in enabledRects) {
      if (index == active) continue;
      final neighbor = _distanceToRect(rect, position);
      if (neighbor > 0 && neighbor <= _seam) return active;
    }
    return null;
  }

  int? _hitTest(Offset position) {
    final region = context.findRenderObject();
    if (region is! RenderBox) return null;

    Rect? bounds;
    final enabledRects = <(int, Rect)>[];

    for (final MapEntry(key: index, value: item) in _items.entries) {
      // Between frames layout is clean, so the items' boxes are current.
      final box = item.context.findRenderObject();
      if (box is! RenderBox ||
          !box.attached ||
          !box.hasSize ||
          box.size.isEmpty) {
        continue;
      }
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(region),
        Offset.zero & box.size,
      );
      bounds = bounds == null ? rect : bounds.expandToInclude(rect);
      if (!item.widget.enabled) continue;
      if (rect.contains(position)) return index;
      enabledRects.add((index, rect));
    }

    if (bounds == null || enabledRects.isEmpty) return null;

    // Independent interactive controls and nested hover regions are never
    // treated as seams or dead space.
    for (final exclude in _exclusions) {
      if (!exclude.mounted) continue;
      final box = exclude.findRenderObject();
      if (box is! RenderBox ||
          !box.attached ||
          !box.hasSize ||
          box.size.isEmpty) {
        continue;
      }
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(region),
        Offset.zero & box.size,
      );
      if (rect.contains(position)) return null;
    }

    if (!_nearest) return _seamHold(position, enabledRects);

    // Only fill dead space within the span of the region's registered items,
    // so empty whitespace past the ends (e.g. a ListView tail or a full-width
    // Row) doesn't light an item from afar.
    final inSpan = switch (widget.axis) {
      CoilHoverAxis.x =>
        position.dx >= bounds.left && position.dx <= bounds.right,
      CoilHoverAxis.y =>
        position.dy >= bounds.top && position.dy <= bounds.bottom,
      CoilHoverAxis.xy => bounds.contains(position),
    };
    if (!inSpan && !widget.extendToEdges) return null;

    // Measure distance to each item's nearest edge so dead space (gaps,
    // disabled items, separators, static labels) splits equally between
    // adjacent available items regardless of their sizes.
    int? best;
    var bestPrimary = double.infinity;
    var bestSecondary = double.infinity;
    for (final (index, rect) in enabledRects) {
      final dx = position.dx < rect.left
          ? rect.left - position.dx
          : position.dx > rect.right
          ? position.dx - rect.right
          : 0.0;
      final dy = position.dy < rect.top
          ? rect.top - position.dy
          : position.dy > rect.bottom
          ? position.dy - rect.bottom
          : 0.0;
      final (primary, secondary) = switch (widget.axis) {
        CoilHoverAxis.x => (dx, dy),
        CoilHoverAxis.y => (dy, dx),
        CoilHoverAxis.xy => (Offset(dx, dy).distance, 0.0),
      };
      final closer =
          primary < bestPrimary ||
          (primary == bestPrimary &&
              (secondary < bestSecondary ||
                  (secondary == bestSecondary && index == _activeIndex)));
      if (closer) {
        bestPrimary = primary;
        bestSecondary = secondary;
        best = index;
      }
    }
    return best;
  }

  ({int pointer, Offset position, int index})? _gapDown;

  /// Resolves a gap-click target at [position], or null if [position] is
  /// directly inside any item, inside an exclusion, outside the lit
  /// span, or past [CoilHoverRegion.gapClickMaxDistance].
  int? _gapHitTest(Offset position) {
    final region = context.findRenderObject();
    if (region is! RenderBox) return null;
    for (final item in _items.values) {
      final rect = _rectOf(item);
      if (rect != null && rect.contains(position)) return null;
    }
    final index = _hitTest(position);
    if (index == null) return null;
    final item = _items[index];
    if (item == null || !item.widget.enabled || !item._hasActivator) {
      return null;
    }
    final maxDist = _gapClickMaxDistance;
    if (maxDist != null) {
      final rect = _rectOf(item);
      if (rect == null || _distanceToRect(rect, position) > maxDist) {
        return null;
      }
    }
    return index;
  }

  void _onPointerDown(PointerDownEvent event) {
    if (!_gapClick ||
        !CoilInputModality.canHover(event.kind) ||
        event.buttons != kPrimaryButton) {
      return;
    }
    final index = _gapHitTest(event.localPosition);
    if (index == null) return;
    _gapDown = (
      pointer: event.pointer,
      position: event.localPosition,
      index: index,
    );
  }

  void _onPointerMove(PointerMoveEvent event) {
    final down = _gapDown;
    if (down == null || down.pointer != event.pointer) return;
    if ((event.localPosition - down.position).distance > kTouchSlop) {
      _gapDown = null;
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    final down = _gapDown;
    if (down == null || down.pointer != event.pointer) return;
    _gapDown = null;
    if (!_gapClick) return;
    if ((event.localPosition - down.position).distance > kTouchSlop) return;
    final index = _gapHitTest(event.localPosition);
    if (index == null || index != down.index) return;
    _items[index]?._activate();
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (_gapDown?.pointer == event.pointer) _gapDown = null;
  }

  // Only pointers that can really hover light items: a touch never leaves
  // a highlight behind where the finger lifted.
  void _onEnter(PointerEvent event) {
    if (!CoilInputModality.canHover(event.kind)) return;
    _sessionPending = true;
    _lastLocalPosition = event.localPosition;
    if (!_pointerInside) setState(() => _pointerInside = true);
  }

  void _onHover(PointerHoverEvent event) {
    if (!CoilInputModality.canHover(event.kind)) return;
    // Trackpads can hover without a corresponding PointerEnterEvent.
    if (!_pointerInside) _onEnter(event);
    _lastLocalPosition = event.localPosition;
    if (widget.hold?.call(event.position) ?? false) return;
    // Over empty space the highlight leaves, unless an item holds keyboard
    // focus.
    _setActive(_hitTest(event.localPosition) ?? _focusLitIndex);
    _syncGapCursor();
  }

  void _onExit(PointerExitEvent event) {
    if (!_pointerInside) return;
    _lastLocalPosition = null;
    setState(() {
      _pointerInside = false;
      _gapCursor = false;
    });
    if (widget.hold?.call(event.position) ?? false) return;
    _setActive(_focusLitIndex);
  }

  /// The focused item, if focus should light it: only while the keyboard
  /// drives focus, never after a tap or click.
  int? get _focusLitIndex {
    if (_focused.isEmpty ||
        CoilInputModality.instance.value != CoilModality.keyboard) {
      return null;
    }
    for (final index in _focused.toList().reversed) {
      final item = _items[index];
      if (item == null) continue;
      if (item.widget.followFocus ?? widget.followFocus) return index;
    }
    return null;
  }

  void _onModality() {
    if (!mounted || _pointerInside) return;
    _setActive(_focusLitIndex);
  }

  @override
  void initState() {
    super.initState();
    CoilInputModality.instance.addListener(_onModality);
    widget.activeItem?.addListener(_onController);
    _activeIndex = widget.activeItem?.index;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final prevNearest = _nearest;
    final prevGapClick = _gapClick;
    final prevMaxDist = _gapClickMaxDistance;
    _options = context.dependOnInheritedWidgetOfExactType<_CoilHoverOptions>();
    if (prevNearest != _nearest && _pointerInside) {
      _scheduleReevaluate();
    }
    if (prevGapClick != _gapClick || prevMaxDist != _gapClickMaxDistance) {
      if (!_gapClick) _gapDown = null;
      _gapCursor = _computeGapCursor(_activeIndex);
    }

    // Register as an exclusion in any enclosing hover region so nested hover
    // regions don't leak into an outer region's dead-space snapping.
    final suspended = CoilHoverSuspend._of(context);
    final parent = suspended
        ? null
        : context.getInheritedWidgetOfExactType<_CoilHoverScope>()?.region;
    if (parent != _parentRegion) {
      _parentRegion?._removeExclusion(context);
      _parentRegion = parent?.._addExclusion(context);
    }
  }

  @override
  void didUpdateWidget(CoilHoverRegion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeItem != widget.activeItem) {
      oldWidget.activeItem?.removeListener(_onController);
      widget.activeItem?.addListener(_onController);
      _activeIndex = widget.activeItem?.index ?? _activeIndex;
    }
    final oldNearest = oldWidget.nearest ?? _options?.nearest ?? false;
    final oldGapClick = oldWidget.gapClick ?? _options?.gapClick ?? true;
    final oldMaxDist =
        oldWidget.gapClickMaxDistance ?? _options?.gapClickMaxDistance;
    if (_pointerInside &&
        (oldNearest != _nearest ||
            oldWidget.extendToEdges != widget.extendToEdges)) {
      _scheduleReevaluate();
    }
    if (oldGapClick != _gapClick || oldMaxDist != _gapClickMaxDistance) {
      if (!_gapClick) _gapDown = null;
      _gapCursor = _computeGapCursor(_activeIndex);
    }
  }

  @override
  void dispose() {
    _parentRegion?._removeExclusion(context);
    widget.activeItem?.removeListener(_onController);
    CoilInputModality.instance.removeListener(_onModality);
    super.dispose();
  }

  void _onItemFocusChange(int index, bool focused) {
    final item = _items[index];
    final follow = item?.widget.followFocus ?? widget.followFocus;
    if (focused) {
      if (!follow) return;
      _focused.add(index);
      if (_focusLitIndex case final lit?) _setActive(lit);
    } else {
      _focused.remove(index);
      if (!_pointerInside && _activeIndex == index) _setActive(_focusLitIndex);
    }
  }

  @override
  Widget build(BuildContext context) => _CoilHoverScope(
    region: this,
    state: _state,
    child: MouseRegion(
      cursor: _gapCursor
          ? CoilTheme.of(context).controlCursor
          : MouseCursor.defer,
      onEnter: _onEnter,
      onHover: _onHover,
      onExit: _onExit,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _gapClick ? _onPointerDown : null,
        onPointerMove: _gapClick ? _onPointerMove : null,
        onPointerUp: _gapClick ? _onPointerUp : null,
        onPointerCancel: _gapClick ? _onPointerCancel : null,
        child: widget.child,
      ),
    ),
  );
}

/// The gliding highlight for a group of [CoilHoverItem]s: a fill behind the
/// lit item that glides between items and fades in where a new hover starts.
///
/// Works standalone — when no [CoilHoverRegion] is above it (or when [axis],
/// [nearest], [gapClick], [gapClickMaxDistance], or [followFocus] is
/// specified), it creates its own region:
///
/// ```dart
/// CoilHoverHighlight(
///   child: Column(
///     children: [
///       for (final item in items)
///         CoilHoverItem(
///           enabled: item.enabled,
///           builder: (context, active, _) =>
///               MyRow(item: item, active: active),
///         ),
///     ],
///   ),
/// )
/// ```
///
/// When placed inside an explicit [CoilHoverRegion] (without specifying
/// region options), it pairs with that region instead. Unset [nearest],
/// [gapClick], and [gapClickMaxDistance] inherit from any enclosing
/// [CoilHoverScope]. It hosts the region's [CoilMotionLayer], so pass any other
/// decorations that share the layer (selection blocks, a focus ring) as
/// [background] and [foreground]. Inside a scroll view, put it in the scrolled
/// content so the highlight moves with the rows.
class CoilHoverHighlight extends StatelessWidget {
  /// Creates the highlight.
  const CoilHoverHighlight({
    required this.child,
    super.key,
    this.axis,
    this.nearest,
    this.gapClick,
    this.gapClickMaxDistance,
    this.followFocus,
    this.color,
    this.radius,
    this.background = const [],
    this.foreground = const [],
    this.motion,
    this.glideMotion,
    this.selectedColor,
  });

  /// The items.
  final Widget child;

  /// The axis dead-space resolution measures along when this widget creates
  /// its own [CoilHoverRegion].
  ///
  /// Specifying this (or [nearest] / [gapClick] / [gapClickMaxDistance] /
  /// [followFocus]) creates a new [CoilHoverRegion] even if an ancestor region
  /// exists.
  final CoilHoverAxis? axis;

  /// Whether dead space between items lights the nearest enabled item when
  /// this widget creates its own [CoilHoverRegion].
  ///
  /// When null, inherits from [CoilHoverScope] and defaults to false (direct
  /// hits plus a 4 px seam hold between adjacent items).
  final bool? nearest;

  /// Whether a pointer click in a seam or dead space routes to the currently
  /// lit item's activator when this widget creates its own [CoilHoverRegion].
  ///
  /// When null, inherits from [CoilHoverScope] and defaults to true.
  final bool? gapClick;

  /// Maximum distance from the lit item's edges at which a gap click is
  /// routed when this widget creates its own [CoilHoverRegion].
  ///
  /// When null, inherits from [CoilHoverScope] and defaults to unbounded.
  final double? gapClickMaxDistance;

  /// Whether keyboard focus lights items when this widget creates its own
  /// [CoilHoverRegion].
  ///
  /// Defaults to true when creating a region.
  final bool? followFocus;

  /// The fill; the theme's `hover` tint when null.
  final Color? color;

  /// The corner radius; the theme's item radius when null.
  final double? radius;

  /// Layer items behind the items (such as selection pills or merged
  /// [CoilSelectionBlocks]), painted above the neutral hover plate and tinted
  /// with [selectedColor] where the gliding highlight overlaps them.
  final List<CoilLayerItem> background;

  /// Layer items in front of the items.
  final List<CoilLayerItem> foreground;

  /// Overrides the theme's motion tokens for the highlight.
  final CoilMotion? motion;

  /// The glide between items, for a component's resolved track motion.
  ///
  /// Defaults to `quick`.
  final Motion? glideMotion;

  /// The highlight's fill composited onto [background] pixels where the
  /// gliding highlight overlaps a selection shape; the theme's
  /// `selection.hover` when null.
  final Color? selectedColor;

  /// Whether an ancestor [CoilHoverHighlight] is already serving the nearest
  /// enclosing [CoilHoverRegion].
  static bool hasAncestor(BuildContext context) {
    final region = context
        .getInheritedWidgetOfExactType<_CoilHoverScope>()
        ?.region;
    if (region == null) return false;
    return context
            .getInheritedWidgetOfExactType<_CoilHoverHighlightScope>()
            ?.region ==
        region;
  }

  @override
  Widget build(BuildContext context) {
    final ancestorRegion = context
        .getInheritedWidgetOfExactType<_CoilHoverScope>()
        ?.region;
    final ancestorHighlight = context
        .getInheritedWidgetOfExactType<_CoilHoverHighlightScope>();
    final wantsOwnRegion =
        axis != null ||
        nearest != null ||
        gapClick != null ||
        gapClickMaxDistance != null ||
        followFocus != null ||
        ancestorRegion == null ||
        ancestorHighlight?.region == ancestorRegion;

    if (wantsOwnRegion) {
      return CoilHoverRegion(
        axis: axis ?? CoilHoverAxis.y,
        nearest: nearest,
        gapClick: gapClick,
        gapClickMaxDistance: gapClickMaxDistance,
        followFocus: followFocus ?? true,
        child: Builder(builder: _buildLayer),
      );
    }
    return _buildLayer(context);
  }

  Widget _buildLayer(BuildContext context) {
    final scope = InheritedModel.inheritFrom<_CoilHoverScope>(context);
    final state = scope?.state;
    final theme = CoilTheme.of(context);
    final tokens = CoilTheme.motionOf(context, override: motion);
    final active = state?.activeIndex;
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(
        radius ?? CoilTheme.radiiOf(context).item,
      ),
    );
    final layer = CoilMotionLayer(
      underlay: [
        CoilHighlight(
          key: const ValueKey('CoilHoverHighlight'),
          debugLabel: 'CoilHoverHighlight',
          target: active,
          session: state?.session ?? 0,
          motion: glideMotion ?? tokens.quick,
          exitMotion: tokens.quickExit,
          exitTravelMotion: tokens.standard,
          fade: tokens.fade,
          decoration: ShapeDecoration(
            color: color ?? theme.colors.hover,
            shape: shape,
          ),
          backgroundOverlayDecoration: ShapeDecoration(
            color: selectedColor ?? theme.colors.selection.hover,
            shape: shape,
          ),
        ),
      ],
      background: background,
      foreground: foreground,
      child: child,
    );
    if (scope == null) return layer;
    return _CoilHoverHighlightScope(region: scope.region, child: layer);
  }
}

class _CoilHoverHighlightScope extends InheritedWidget {
  const _CoilHoverHighlightScope({required this.region, required super.child});

  final _CoilHoverRegionState region;

  @override
  bool updateShouldNotify(_CoilHoverHighlightScope oldWidget) =>
      oldWidget.region != region;
}

class _CoilHoverScope extends InheritedModel<int> {
  const _CoilHoverScope({
    required this.region,
    required this.state,
    required super.child,
  });

  final _CoilHoverRegionState region;
  final CoilHoverState state;

  @override
  bool updateShouldNotify(_CoilHoverScope oldWidget) =>
      oldWidget.state != state;

  @override
  bool updateShouldNotifyDependent(
    _CoilHoverScope oldWidget,
    Set<int> dependencies,
  ) {
    final prev = oldWidget.state.activeIndex;
    final next = state.activeIndex;
    if (prev == next) return false;
    return (prev != null && dependencies.contains(prev)) ||
        (next != null && dependencies.contains(next));
  }
}

/// Package-internal handle exposed by a [CoilHoverItem] so the outermost
/// `CoilInteractionDetector` inside it can register its tap callback for
/// gap-click routing.
abstract interface class CoilHoverItemHost {
  /// The nearest enclosing hover item host, if any.
  static CoilHoverItemHost? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_CoilHoverItemScope>()?.host;

  /// Registers [activator] as this item's primary click handler.
  void registerActivator(Object owner, VoidCallback? activator);

  /// Removes [owner]'s registration when it unmounts or leaves this item.
  void unregisterActivator(Object owner);
}

class _CoilHoverItemScope extends InheritedWidget {
  const _CoilHoverItemScope({
    required this.active,
    required this.host,
    required super.child,
  });

  final bool active;
  final CoilHoverItemHost host;

  @override
  bool updateShouldNotify(_CoilHoverItemScope oldWidget) =>
      oldWidget.active != active || oldWidget.host != host;
}

/// One item of a [CoilHoverRegion] or [CoilHoverHighlight].
///
/// Registers its content for hit testing and for the painters of the nearest
/// [CoilMotionLayer]. Omit [index] for custom lists and multi-section layouts
/// so each item receives a unique identifier automatically without index
/// bookkeeping; pass [index] when coordinating with [CoilActiveItemController],
/// [CoilSelectionBlocks], or an indexed [CoilHighlight].
///
/// Read whether this item is lit via [builder] or [CoilHoverItem.isActiveOf] —
/// only the items whose lit state changes rebuild when the pointer moves.
class CoilHoverItem extends StatefulWidget {
  /// Creates a hover item.
  const CoilHoverItem({
    super.key,
    this.index,
    this.enabled = true,
    this.followFocus,
    this.onActivate,
    this.builder,
    this.child,
  }) : assert(
         child != null || builder != null,
         'CoilHoverItem requires either child or builder.',
       );

  /// The item's explicit position in the region, if coordinating by index.
  ///
  /// When non-null, indices must be unique per region. When null, a unique
  /// negative identifier is allocated automatically so items across separate
  /// sections can share one region freely.
  final int? index;

  /// Whether the pointer can light this item.
  ///
  /// A disabled item stays registered so its space participates in dead-space
  /// splitting (sharing equally with adjacent available items when
  /// [CoilHoverRegion.nearest] is true) and measurements stay stable, while
  /// never lighting itself.
  final bool enabled;

  /// Overrides [CoilHoverRegion.followFocus] for this item.
  ///
  /// Null inherits the region's setting.
  final bool? followFocus;

  /// Optional click handler invoked when a [CoilHoverRegion.gapClick] lands
  /// while this item is lit.
  ///
  /// When null, the outermost `CoilInteraction` or `CoilInteractionDetector`
  /// inside this item registers its tap callback automatically.
  final VoidCallback? onActivate;

  /// Builds the item with whether it is currently lit.
  ///
  /// Rebuilds only when this item's lit state changes.
  final ValueWidgetBuilder<bool>? builder;

  /// The item's content, or the static child passed to [builder].
  final Widget? child;

  /// Whether the enclosing [CoilHoverItem] is the region's lit item.
  ///
  /// Rebuilds only when that item's lit state changes.
  static bool isActiveOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_CoilHoverItemScope>()
          ?.active ??
      false;

  /// Whether the item at [index] in the nearest [CoilHoverRegion] is lit.
  ///
  /// Prefer [isActiveOf] or [builder] when inside a [CoilHoverItem].
  static bool isActive(BuildContext context, int index) =>
      InheritedModel.inheritFrom<_CoilHoverScope>(
        context,
        aspect: index,
      )?.state.activeIndex ==
      index;

  @override
  State<CoilHoverItem> createState() => _CoilHoverItemState();
}

class _CoilHoverItemState extends State<CoilHoverItem>
    implements CoilHoverItemHost {
  _CoilHoverRegionState? _region;
  int? _autoId;
  Object? _activatorOwner;
  VoidCallback? _activator;

  int get _effectiveIndex =>
      widget.index ?? (_autoId ??= CoilHoverRegion.allocateId());

  bool get _hasActivator => widget.onActivate != null || _activator != null;

  void _activate() => (widget.onActivate ?? _activator)?.call();

  @override
  void registerActivator(Object owner, VoidCallback? activator) {
    if (_activatorOwner != null && _activatorOwner != owner) return;
    final had = _hasActivator;
    _activatorOwner = activator == null ? null : owner;
    _activator = activator;
    if (had != _hasActivator && _region?._activeIndex == _effectiveIndex) {
      _region?._scheduleReevaluate();
    }
  }

  @override
  void unregisterActivator(Object owner) {
    if (_activatorOwner != owner) return;
    _activatorOwner = null;
    _activator = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final suspended = CoilHoverSuspend._of(context);
    final region = suspended
        ? null
        : context.getInheritedWidgetOfExactType<_CoilHoverScope>()?.region;
    if (region != _region) {
      _region?._unregister(_effectiveIndex, this);
      _region = region?.._register(_effectiveIndex, this);
    }
  }

  @override
  void didUpdateWidget(CoilHoverItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldIndex = oldWidget.index ?? _autoId;
    final newIndex = _effectiveIndex;
    if (oldIndex != null && oldIndex != newIndex) {
      _region
        ?.._unregister(oldIndex, this)
        .._register(newIndex, this);
    }
    if (oldWidget.enabled != widget.enabled) {
      if (!widget.enabled && _region?._activeIndex == newIndex) {
        _region?._scheduleReevaluate();
      } else if (widget.enabled && (_region?._pointerInside ?? false)) {
        _region?._scheduleReevaluate();
      }
    }
    if (oldWidget.followFocus != widget.followFocus &&
        widget.followFocus == false &&
        (_region?._focused.remove(newIndex) ?? false)) {
      _region?._scheduleReevaluate();
    }
  }

  @override
  void dispose() {
    final index = widget.index ?? _autoId;
    if (index != null) _region?._unregister(index, this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final index = _effectiveIndex;
    final active =
        InheritedModel.inheritFrom<_CoilHoverScope>(
          context,
          aspect: index,
        )?.state.activeIndex ==
        index;
    final content =
        widget.builder?.call(context, active, widget.child) ?? widget.child!;
    return _CoilHoverItemScope(
      active: active,
      host: this,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onFocusChange: (focused) => _region?._onItemFocusChange(index, focused),
        child: CoilMotionTarget(index: index, child: content),
      ),
    );
  }
}

/// Marks [child] as an independent interactive area inside a [CoilHoverRegion]
/// so dead-space snapping ([CoilHoverRegion.nearest]) does not light a
/// neighboring [CoilHoverItem] while the pointer rests on it.
///
/// Use this around interactive controls that sit between hover items without
/// participating in the gliding highlight — such as a collapsible section
/// header, a group header's icon button, a search input, or an open accordion
/// panel. Keep independent controls excluded even when disabled. Leave
/// purely decorative elements (dividers, static headings, spacing) unwrapped
/// so their space can split between adjacent available items.
///
/// A [CoilHoverExclude] inside an enabled [CoilHoverItem] (such as an action
/// button inside a hovered row) never suppresses that item's direct hover.
class CoilHoverExclude extends StatefulWidget {
  /// Creates a hover exclusion.
  const CoilHoverExclude({
    required this.child,
    super.key,
    this.excluding = true,
  });

  /// Whether [child] is excluded from dead-space snapping.
  final bool excluding;

  /// The widget to exclude.
  final Widget child;

  @override
  State<CoilHoverExclude> createState() => _CoilHoverExcludeState();
}

class _CoilHoverExcludeState extends State<CoilHoverExclude> {
  _CoilHoverRegionState? _region;

  void _sync() {
    final suspended = CoilHoverSuspend._of(context);
    final next = widget.excluding && !suspended
        ? context.getInheritedWidgetOfExactType<_CoilHoverScope>()?.region
        : null;
    if (next != _region) {
      _region?._removeExclusion(context);
      _region = next?.._addExclusion(context);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(CoilHoverExclude oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.excluding != widget.excluding) _sync();
  }

  @override
  void dispose() {
    _region?._removeExclusion(context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Suspends descendant [CoilHoverItem] and [CoilHoverExclude] registration
/// while [suspending] is true, used by collapsed `CoilCollapsible` regions
/// whose children stay mounted at full layout size under a zero-height clip.
class CoilHoverSuspend extends InheritedWidget {
  /// Creates a hover suspension scope.
  const CoilHoverSuspend({
    required this.suspending,
    required super.child,
    super.key,
  });

  /// Whether descendant hover items and exclusions are suspended.
  final bool suspending;

  static bool _of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<CoilHoverSuspend>()
          ?.suspending ??
      false;

  @override
  bool updateShouldNotify(CoilHoverSuspend oldWidget) =>
      oldWidget.suspending != suspending;
}
