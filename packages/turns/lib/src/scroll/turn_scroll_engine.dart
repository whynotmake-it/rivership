import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';
import 'package:motor/motor.dart';
import 'package:turns/src/scroll/turn_scroll_controller.dart';
import 'package:turns/src/scroll/turn_scroll_motion.dart';
import 'package:turns/src/scroll/turn_scroll_notification.dart';
import 'package:turns/src/scroll/turn_sliver.dart';

/// What the scroll position is holding on to while content and insets change.
///
/// One of these is current at a time (see [TurnScrollEngineMixin.anchor]) and
/// is resolved in one place, [TurnScrollEngineMixin.adjustPixelsOnDimensions],
/// every time the scrollable's dimensions are applied.
@internal
sealed class TurnViewAnchor {
  const TurnViewAnchor();
}

/// Nothing is held: the offset stays where the user left it, apart from
/// keeping content glued above a moving bottom inset.
@internal
final class FreeAnchor extends TurnViewAnchor {
  /// Creates the free anchor.
  const FreeAnchor();
}

/// The bottom: the offset follows `maxScrollExtent`.
///
/// While [settling] (the first layout, or after a teleport) the extent is
/// still being measured, so the view jumps to the bottom for a few passes
/// until it is exact. Afterwards the anchor is dropped, or, when the view
/// follows the bottom, kept so growth at the bottom stays in view: a spring
/// flies after the growing bottom and redirects as it keeps moving.
@internal
final class BottomAnchor extends TurnViewAnchor {
  /// Creates a bottom anchor.
  BottomAnchor({required this.settling, this.lead = 0});

  /// How far short of the bottom to settle: where a long flight's glide
  /// starts, so the frame after a teleport already shows that place and never
  /// the bottom itself.
  final double lead;

  /// Whether the bottom extent is still being measured.
  bool settling;

  /// Number of passes spent settling.
  int passes = 0;

  /// Whether a flight after the bottom is scheduled for the end of the frame.
  bool flightPending = false;
}

/// A pinned turn: its prompt flies to the anchor position once, then stays
/// there while earlier content changes, until the user scrolls.
@internal
final class PinAnchor extends TurnViewAnchor {
  /// Creates a pin anchor for the item [id].
  PinAnchor(this.id);

  /// Identity of the pinned item.
  final Object id;

  /// Whether the flight to the anchor position has not started yet.
  bool flightPending = true;

  /// Number of times the flight was postponed for lack of dimensions.
  int retries = 0;

  /// Whether the turn has fit the viewport at some point (space was reserved
  /// below it). Only then does outgrowing it hand over to following the
  /// bottom, so pinning a turn that was already long does not scroll past it.
  bool fitted = false;

  /// The bottom anchor this pin handed over to when its turn outgrew the
  /// viewport. A flight toward the pin redirects to the bottom for it.
  BottomAnchor? followedBy;
}

/// An item at an alignment in the usable viewport, kept until the view has
/// measured enough to place it exactly (an initial open, or after a teleport).
@internal
final class ItemAnchor extends TurnViewAnchor {
  /// Creates an item anchor.
  const ItemAnchor(this.id, this.alignment, {this.lead = 0});

  /// Identity of the item.
  final Object id;

  /// Usable-viewport alignment, `0.0` top to `1.0` bottom.
  final double alignment;

  /// How far short of the item to settle, in scroll offset (signed: the
  /// direction the flight comes from): where a long flight's glide starts.
  final double lead;
}

/// An item the reader is looking at, held where it is on screen while the
/// content around it changes size (an image above it loads, a reply below
/// the split grows), until the user or the app scrolls.
///
/// What is held is the item's top, read from the lists' layout (or, when the
/// change pushed the item out of what is built, from the measured extents),
/// never from a size, so the hold is applied in the same layout as the
/// change, without a frame in between.
@internal
final class ReadingAnchor extends TurnViewAnchor {
  /// Holds item [id]'s edge [screenOffset] below the top of the viewport.
  ReadingAnchor(this.id, this.screenOffset);

  /// Identity of the held item.
  final Object id;

  /// How far below the top of the viewport the item's top is.
  double screenOffset;
}

/// Shared scroll engine mixin backing `TurnScrollView` and
/// `CustomTurnScrollView` so controller lifecycle, Motor spring pinning,
/// keyboard inset anchoring, item extent tracking, and `TurnScrollScope`
/// wiring are never duplicated.
///
/// Every member is internal to this package, even those the public state
/// classes expose by mixing this in.
///
/// Constrains to Flutter's [TickerProviderStateMixin] rather than
/// `FixedTickerProviderStateMixin` so scroll flights run at vsync every frame
/// like a user drag, even inside a `TickerRateScope` that slows animations in
/// child items.
@internal
mixin TurnScrollEngineMixin<T extends StatefulWidget>
    on State<T>, TickerProviderStateMixin<T>
    implements TurnScrollDelegate {
  static const int _maxPinRetries = 6;

  TurnScrollController? _ownController;

  /// Effective scroll controller (caller-supplied or internally owned).
  TurnScrollController get turnController =>
      widgetController ?? (_ownController ??= TurnScrollController());

  /// Caller-supplied controller from the widget.
  TurnScrollController? get widgetController;

  /// Active pinned item id from the widget.
  Object? get widgetPinnedId;

  /// Distance threshold for `isAwayFromBottom`.
  double get widgetJumpThreshold;

  /// Optional custom Motor spring motion for automatic/programmatic scroll
  /// flights (`pinnedId`, `scrollTo`, `scrollToBottom`).
  Motion? get widgetAutoScrollMotion;

  /// Effective [TurnAnchorConfig] used when computing [pinTargetOffset].
  TurnAnchorConfig get effectiveAnchorConfig =>
      activeTurnStage?.anchorConfig ?? TurnAnchorConfig.standard;

  /// Optional content padding.
  EdgeInsetsGeometry? get widgetPadding;

  // What a view tells the engine about its layout. Where items are comes
  // from the render tree (laidOutItem); these cover what the render tree
  // cannot tell: where items that are not laid out would be, and what the
  // view itself adds around them.

  /// Where item [id] is estimated to be, from the extents measured so far:
  /// its top in scroll offset and its extent, or `null` when the view cannot
  /// tell (it does not know the item, or does not estimate).
  ({double top, double extent})? estimatedItem(Object id) => null;

  /// Whether the bottom extent is exact: the last item is laid out, so
  /// `maxScrollExtent` no longer depends on estimates.
  bool hasExactBottomExtent();

  /// How many passes a bottom anchor may spend settling, while the bottom
  /// is not exact yet.
  int get maxBottomSettlePasses;

  /// The viewport this view scrolls, once laid out, when the view splits its
  /// items around the viewport's center (see [resolveMaxScrollExtent]).
  RenderViewport? get turnViewport => null;

  /// Pixels to add to the offset because the view moved the viewport's
  /// center (taken, so it applies once).
  double takePendingCenterShift() => 0;

  /// Extra top clearance above items occupied by an overlay of the view (a
  /// sticky section header) that is not a sliver.
  double get extraTopObstruction => 0;

  /// Whether [id] can currently be pinned by this view.
  bool canPinId(Object id) => true;

  /// Active [RenderSliverTurnStage] registered via [TurnScrollScope].
  RenderSliverTurnStage? activeTurnStage;

  /// Measured main-axis extents for every item laid out via [TurnScrollItem].
  final extents = <Object, double>{};

  /// Measured main-axis extents of the list entries items are laid out in
  /// (with a section header above the item, or spacing below it), where the
  /// list reports them.
  final entryExtents = <Object, double>{};

  /// Currently attached item render boxes.
  final mountedBoxes = <Object, RenderBox>{};

  TurnViewAnchor _anchor = const FreeAnchor();

  /// What the view is currently holding on to.
  TurnViewAnchor get anchor => _anchor;

  /// Replaces the current [anchor].
  void setAnchor(TurnViewAnchor next, {bool sync = true}) {
    _anchor = next;
    if (!sync) return;
    turnController.updatePinActive(active: next is PinAnchor);
    syncAutoScrolling();
  }

  /// Whether the current [widgetPinnedId] still owns auto-pinning (cleared
  /// immediately on any user scroll).
  bool get pinnedActive => _anchor is PinAnchor;

  /// Whether the view keeps the bottom in view as content grows while the
  /// user is at the bottom.
  bool get widgetFollowBottom;

  /// Where a view at rest away from the bottom holds what the reader is
  /// looking at while content around it changes size, as an alignment in the
  /// usable viewport, or `null` when it holds nothing.
  double? get widgetHoldReadingAt;

  /// Whether the content moves with the bottom edge of the view when that
  /// edge moves (a keyboard, the view's own height, the safe area, padding).
  bool get widgetShiftWithBottomEdge;

  /// Monotonic counter invalidating in-flight async navigation coroutines.
  int navEpoch = 0;

  /// The [navEpoch] of a flight to the bottom, set by `scrollToBottom` when it
  /// starts one. While that flight runs, the content stays glued above a
  /// moving bottom inset (a keyboard opening or closing), like a view at rest.
  int? bottomFlightEpoch;
  int? _activeNavigationEpoch;

  /// Distance from the bottom within which the user counts as at the bottom.
  static const bottomTolerance = 2.0;

  /// Effective clearances resolved from MediaQuery + [widgetPadding].
  double effectiveTop = 0;

  /// Effective bottom clearance (max(safe.bottom, viewInsets.bottom) + bottom).
  double effectiveBottom = 0;

  /// Effective left clearance.
  double effectiveLeft = 0;

  /// Effective right clearance.
  double effectiveRight = 0;

  /// Whether animations are disabled (reduced motion), as of the last build.
  ///
  /// Cached so layout-time decisions do not read [MediaQuery].
  bool animationsDisabled = false;

  /// Whether following the bottom jumps instead of flying: animations are
  /// disabled, or the auto-scroll motion takes no time.
  bool get followsInstantly =>
      animationsDisabled ||
      switch (resolvedMotion) {
        CurvedMotion(:final duration) => duration == Duration.zero,
        _ => false,
      };

  /// Previous usable bottom coordinate (`viewportExtent - effectiveBottom`)
  /// used to keep content glued above a rising/falling keyboard.
  double? lastUsableBottom;

  /// Current trailing empty space reserved by the active
  /// [RenderSliverTurnStage].
  double get reservedTrailingSpace =>
      activeTurnStage?.reservedTrailingSpace ?? 0;

  /// Attached [TurnScrollPosition], if any.
  TurnScrollPosition? get turnPosition {
    final positions = turnController.positions;
    if (positions.isEmpty) return null;
    if (positions.length == 1) {
      final pos = positions.first;
      return pos is TurnScrollPosition ? pos : null;
    }
    for (final pos in positions) {
      if (pos is TurnScrollPosition && identical(pos.delegate, this)) {
        return pos;
      }
    }
    return null;
  }

  /// Resolved Motor motion for automatic/programmatic scroll flights
  /// (`pinnedId`, `scrollTo`, and `scrollToBottom`).
  Motion get resolvedMotion =>
      widgetAutoScrollMotion ?? defaultTurnAutoScrollMotion;

  /// Running sum of [extents] values, kept in step by [onItemLayout] and
  /// [clearExtents] so [meanExtent] stays O(1) on long timelines.
  double _extentSum = 0;

  /// Mean measured item extent across all observed items.
  ///
  /// O(1): offset estimates call this once per unmeasured item, so a linear
  /// scan here would turn a 3,000-item jump estimate quadratic.
  double get meanExtent {
    if (extents.isEmpty) return 72;
    return _extentSum / extents.length;
  }

  /// Forgets all measured item extents.
  void clearExtents() {
    extents.clear();
    entryExtents.clear();
    _extentSum = 0;
  }

  /// Initializes controller attachment and initial pin state.
  void initEngine() {
    turnController.attachDelegate(this);
    final pin = widgetPinnedId;
    if (pin != null && canPinId(pin)) {
      setAnchor(PinAnchor(pin));
      schedulePinScroll();
    } else {
      turnController.updatePinActive(active: false);
    }
    syncAutoScrolling();
  }

  /// Reconciles controller swapping during `didUpdateWidget`.
  void updateEngineController(TurnScrollController? oldController) {
    if (oldController != widgetController) {
      (oldController ?? _ownController)
        ?..updatePinActive(active: false)
        ..updateAutoScrolling(active: false)
        ..detachDelegate(this);
      if (widgetController != null) {
        _ownController?.dispose();
        _ownController = null;
      }
      turnController
        ..attachDelegate(this)
        ..updatePinActive(active: pinnedActive)
        ..updateAutoScrolling(active: isAutoScrolling);
    }
  }

  /// Reconciles [widgetPinnedId] transitions during `didUpdateWidget`.
  void updateEnginePinnedId(Object? oldPinnedId) {
    if (widgetPinnedId == oldPinnedId) return;
    final pin = widgetPinnedId;
    if (pin != null && canPinId(pin)) {
      setAnchor(PinAnchor(pin));
      schedulePinScroll();
    } else if (_anchor case BottomAnchor(settling: false)) {
      // The pinned turn had outgrown the viewport and the view follows the
      // bottom: clearing the pin does not change that.
      navEpoch++;
    } else {
      final pos = turnPosition;
      final wasAtBottom =
          pos != null &&
          pos.hasPixels &&
          pos.hasContentDimensions &&
          (pos.maxScrollExtent - pos.pixels) <= bottomTolerance;
      // Clearing the pin at the bottom stays at the bottom, whatever the
      // reserved space gives back.
      setAnchor(
        oldPinnedId != null && wasAtBottom
            ? BottomAnchor(settling: true)
            : const FreeAnchor(),
      );
      navEpoch++;
    }
  }

  /// Reconciles [widgetFollowBottom] changes during `didUpdateWidget`.
  void updateEngineFollowBottom({required bool wasFollowing}) {
    if (widgetFollowBottom == wasFollowing) return;
    final current = _anchor;
    if (widgetFollowBottom) {
      _armFollowBottomIfAtBottom();
    } else if (current is BottomAnchor && !current.settling) {
      setAnchor(const FreeAnchor());
    }
  }

  /// Reconciles [widgetHoldReadingAt] changes during `didUpdateWidget`: a
  /// view at rest lets go of what it held and holds what is at the new line
  /// instead, or nothing.
  void updateEngineHoldReadingAt(double? previous) {
    if (widgetHoldReadingAt == previous) return;
    if (_anchor is ReadingAnchor) setAnchor(const FreeAnchor());
    _scheduleReadingHold();
  }

  /// The scroll offset of item [id]'s top: as laid out when it is, as
  /// estimated from the measured extents when it is not, or `null` when the
  /// view cannot tell.
  double? itemTopOffset(Object id) => itemPlacement(id)?.top;

  /// Where item [id] is: its top in scroll offset and its extent, as laid
  /// out (with its box) or, unless [laidOutOnly], as estimated from the
  /// extents measured so far (without one); `null` when the view cannot tell.
  ({double top, double extent, RenderBox? box})? itemPlacement(
    Object id, {
    bool laidOutOnly = false,
  }) {
    final ({double top, double extent, RenderBox? box})? laidOut = laidOutItem(
      id,
    );
    if (laidOut != null || laidOutOnly) return laidOut;
    return switch (estimatedItem(id)) {
      (:final top, :final extent) => (top: top, extent: extent, box: null),
      null => null,
    };
  }

  /// Where item [id] is laid out, or `null` when it is not (or only kept
  /// alive offscreen): its top in its viewport's scroll offset, its extent
  /// and its box.
  ///
  /// The one place an item's position is read from the render tree. It reads
  /// the offsets the slivers laid out, paint transforms within a list entry
  /// and the extents reported as items and entries laid out, never another
  /// object's size, so it can be called while the viewport lays out (where
  /// the offset is corrected for the change it is laying out), as well as
  /// after.
  ({double top, double extent, RenderBox box})? laidOutItem(Object id) {
    final box = mountedBoxFor(id);
    final extent = extents[id];
    if (box == null || extent == null) return null;
    final top = laidOutTopOf(box, entryId: id, extent: extent);
    return top == null ? null : (top: top, extent: extent, box: box);
  }

  /// Where [box] (of [extent]) is laid out, as a scroll offset in its
  /// viewport: an item, or a part of a list entry, the entry of item
  /// [entryId]. See [laidOutItem].
  double? laidOutTopOf(
    RenderBox box, {
    required Object entryId,
    required double extent,
  }) {
    // The list entry the box is part of (with a header and spacing), and the
    // sliver that lays it out.
    RenderObject entry = box;
    while (entry.parent != null && entry.parent is! RenderSliver) {
      entry = entry.parent!;
    }
    final list = entry.parent;
    if (list is! RenderSliver) return null;
    final layoutOffset = switch (entry.parentData) {
      SliverMultiBoxAdaptorParentData(:final layoutOffset?) => layoutOffset,
      _ when list is RenderSliverSingleBoxAdapter => 0.0,
      _ => null,
    };
    if (layoutOffset == null) return null;
    // The sliver the viewport lays out directly, and where the entry's
    // leading edge (in the list's growth direction) is in it.
    var top = list;
    while (top.parent is RenderSliver) {
      top = top.parent! as RenderSliver;
    }
    final viewport = top.parent;
    if (viewport is! RenderViewport) return null;
    final leadingEdge = viewport.scrollOffsetOf(
      top,
      layoutOffset +
          list.constraints.precedingScrollExtent -
          top.constraints.precedingScrollExtent,
    );
    // How far below the entry's top the item is.
    final within = MatrixUtils.transformPoint(
      box.getTransformTo(entry),
      Offset.zero,
    ).dy;
    // Growing downward the leading edge is the entry's top; growing upward,
    // its bottom. An entry whose extent was not reported ends with the item.
    final entryTop = switch (list.constraints.growthDirection) {
      GrowthDirection.forward => leadingEdge,
      GrowthDirection.reverse =>
        leadingEdge - (entryExtents[entryId] ?? within + extent),
    };
    return entryTop + within;
  }

  /// The scroll offset that shows item [id] at [alignment] (`0.0` top ..
  /// `1.0` bottom) in the usable viewport: from where it is laid out, or,
  /// unless [laidOutOnly], where it is estimated to be. Not clamped.
  double? offsetToShow(
    Object id, {
    required double alignment,
    required double viewportDimension,
    bool laidOutOnly = false,
  }) {
    final item = itemPlacement(id, laidOutOnly: laidOutOnly);
    if (item == null) return null;
    final obstruction = switch (item.box) {
      final box? => pinnedObstructionFor(box),
      null => 0.0,
    };
    final topInset = math.max(effectiveTop + extraTopObstruction, obstruction);
    final usable = math.max<double>(
      0,
      viewportDimension - topInset - effectiveBottom,
    );
    return item.top -
        topInset -
        alignmentInset(alignment, usable: usable, extent: item.extent);
  }

  /// Holds what the reader is looking at, once the frame has laid out
  /// where the view came to rest: the idle notice arrives before that layout,
  /// when the items built are still those of the last one.
  void _scheduleReadingHold() {
    if (widgetHoldReadingAt == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _holdReadingPosition();
    });
  }

  /// The item a navigation (`scrollTo`) is on its way to, held instead of
  /// the top item on screen once the view comes to rest there. Set after
  /// [resetAutoScrollState], which forgets it, as any scroll does.
  Object? navigationTarget;

  /// Holds what the reader is looking at where it is, when the view rests
  /// away from the bottom and nothing else holds it: the item a navigation
  /// went to, or else the top item on screen.
  void _holdReadingPosition() {
    final readingAt = widgetHoldReadingAt;
    if (readingAt == null || _activeNavigationEpoch != null) return;
    final pos = turnPosition;
    if (pos == null || !pos.hasPixels || !pos.hasContentDimensions) return;
    // Only at rest: a flight still underway lands first (and comes back here
    // when it does).
    if (!pos.isAtRest) return;
    // At rest, a navigation has arrived.
    final arrivedAt = navigationTarget;
    navigationTarget = null;
    if (_anchor is! FreeAnchor ||
        pos.maxScrollExtent - pos.pixels <= bottomTolerance) {
      return;
    }
    if (arrivedAt != null && laidOutItem(arrivedAt) != null) {
      holdItem(arrivedAt);
      return;
    }
    // The item at the reading line, of those that start on screen: the one
    // across the line, or else the nearest to it. One cut off by the top
    // clearance may be the one that resizes, a photo loading as it scrolls
    // in, and held by its top it would push everything under it down. Only
    // when none starts on screen, the one across the top clearance.
    final clearance = pos.pixels + effectiveTop + extraTopObstruction;
    final bottom = pos.pixels + pos.viewportDimension - effectiveBottom;
    final line =
        clearance + readingAt * math.max(0, bottom - clearance).toDouble();
    Object? reading;
    var readingDistance = double.infinity;
    var readingTop = double.infinity;
    Object? across;
    for (final id in mountedBoxes.keys) {
      final item = laidOutItem(id);
      if (item == null || item.top + item.extent <= clearance) continue;
      if (item.top < clearance) {
        across = id;
        continue;
      }
      if (item.top >= bottom) continue;
      final itemBottom = item.top + item.extent;
      final distance = item.top > line
          ? item.top - line
          : itemBottom > line
          ? 0.0
          : line - itemBottom;
      if (distance > readingDistance ||
          (distance == readingDistance && item.top >= readingTop)) {
        continue;
      }
      reading = id;
      readingDistance = distance;
      readingTop = item.top;
    }
    reading ??= across;
    if (reading != null) holdItem(reading);
  }

  /// Holds item [id] where it is on screen now.
  void holdItem(Object id) {
    final pos = turnPosition;
    final top = itemTopOffset(id);
    if (pos == null || top == null) return;
    setAnchor(ReadingAnchor(id, top - pos.pixels));
  }

  void _armFollowBottomIfAtBottom() {
    if (!widgetFollowBottom ||
        _anchor is! FreeAnchor ||
        _activeNavigationEpoch != null) {
      return;
    }
    final pos = turnPosition;
    if (pos == null || !pos.hasPixels || !pos.hasContentDimensions) return;
    if ((pos.maxScrollExtent - pos.pixels).abs() <= bottomTolerance) {
      setAnchor(BottomAnchor(settling: false));
    }
  }

  /// Cleans up controller attachment and render object references.
  void disposeEngine() {
    turnController
      ..updateBottomDistance(0, threshold: widgetJumpThreshold)
      ..updatePinActive(active: false)
      ..updateAutoScrolling(active: false)
      ..detachDelegate(this);
    _ownController?.dispose();
    mountedBoxes.clear();
    activeTurnStage = null;
  }

  var _inProgrammaticJump = false;

  /// Whether this view is currently executing a programmatic scroll flight
  /// (`scrollTo`, `scrollToBottom`, active `pinnedId` scroll, or initial
  /// bottom positioning).
  bool get isAutoScrolling {
    final current = _anchor;
    return _activeNavigationEpoch != null ||
        (current is BottomAnchor &&
            (current.settling || current.flightPending)) ||
        (current is PinAnchor && current.flightPending) ||
        (turnPosition?.isTrackingTarget ?? false);
  }

  /// Whether this view is currently driven by programmatic scrolling
  /// (`scrollTo`, `scrollToBottom`, pin animation, initial positioning, or
  /// synchronous programmatic jumps).
  bool get isProgrammaticScroll =>
      _inProgrammaticJump ||
      isAutoScrolling ||
      (turnPosition?.hasProgrammaticMetrics ?? false);

  /// Synchronizes [TurnScrollController.isAutoScrolling] with
  /// [isAutoScrolling].
  void syncAutoScrolling() {
    turnController.updateAutoScrolling(active: isAutoScrolling);
  }

  /// Marks an async multi-pass programmatic navigation identified by [epoch]
  /// as active so [TurnScrollController.isAutoScrolling] stays `true` across
  /// inter-pass frames.
  void beginNavigation(int epoch) {
    _activeNavigationEpoch = epoch;
    syncAutoScrolling();
  }

  /// Ends an async multi-pass programmatic navigation if [epoch] is still
  /// active.
  void endNavigation(int epoch) {
    if (_activeNavigationEpoch != epoch) return;
    _activeNavigationEpoch = null;
    syncAutoScrolling();
    // A flight that ended at the bottom may have come to rest before it was
    // over as far as the engine is concerned.
    _armFollowBottomIfAtBottom();
    _scheduleReadingHold();
  }

  /// Performs a programmatic `jumpTo` so any resulting [TurnScrollNotification]
  /// reports `isProgrammatic: true`.
  void programmaticJumpTo(TurnScrollPosition pos, double value) {
    _inProgrammaticJump = true;
    try {
      pos.internalJumpTo(value);
    } finally {
      _inProgrammaticJump = false;
    }
  }

  /// Wraps [child] to dispatch a [TurnScrollNotification] alongside Flutter's
  /// standard scroll notifications:
  ///
  /// - on every [ScrollUpdateNotification];
  /// - on every [OverscrollNotification] (a drag against a clamped edge, where
  ///   the offset itself does not move);
  /// - on every [ScrollMetricsNotification] (the content or viewport changed
  ///   size without scrolling, for example a first page that is shorter than
  ///   the viewport and so can never be scrolled to its edge).
  ///
  /// The notification is dispatched from this state's own context, above this
  /// listener, so it never reaches it again. Notifications from scrollables
  /// nested in an item (a horizontal code block) are not turned into one.
  Widget wrapWithTurnNotification(Widget child) =>
      NotificationListener<Notification>(
        onNotification: (notification) {
          final ScrollMetrics metrics;
          switch (notification) {
            case ScrollUpdateNotification(depth: 0):
              metrics = notification.metrics;
            case OverscrollNotification(depth: 0):
              metrics = notification.metrics;
            case ScrollMetricsNotification(depth: 0):
              metrics = notification.metrics;
            default:
              return false;
          }
          TurnScrollNotification(
            metrics: metrics,
            context: context,
            leadingExtent: math.max<double>(0, metrics.extentBefore),
            trailingExtent: math.max<double>(0, metrics.extentAfter),
            isProgrammatic: isProgrammaticScroll,
            isPinActive: pinnedActive,
          ).dispatch(context);
          return false;
        },
        child: child,
      );

  /// Resolves [effectiveTop], [effectiveBottom], [effectiveLeft], and
  /// [effectiveRight] from [MediaQuery] and [widgetPadding].
  ///
  /// When [applyTopPadding] is `false`, `MediaQuery.paddingOf(context).top` is
  /// omitted while explicit `padding.top` is preserved. When
  /// [applyBottomPadding] is `false`, `MediaQuery.paddingOf(context).bottom`
  /// and `MediaQuery.viewInsetsOf(context).bottom` are omitted while explicit
  /// `padding.bottom` is preserved.
  void resolveClearances(
    BuildContext context, {
    bool applyTopPadding = true,
    bool applyBottomPadding = true,
  }) {
    final safe = MediaQuery.paddingOf(context);
    final insets = MediaQuery.viewInsetsOf(context);
    final contentPadding =
        widgetPadding?.resolve(Directionality.of(context)) ?? EdgeInsets.zero;

    effectiveTop = (applyTopPadding ? safe.top : 0) + contentPadding.top;
    effectiveBottom =
        (applyBottomPadding ? math.max(safe.bottom, insets.bottom) : 0) +
        contentPadding.bottom;
    effectiveLeft = safe.left + contentPadding.left;
    effectiveRight = safe.right + contentPadding.right;
    animationsDisabled = MediaQuery.disableAnimationsOf(context);
  }

  /// The mounted, laid-out box of item [id], or `null` when it is not
  /// mounted (or only kept alive offscreen, where its offsets are stale).
  RenderBox? mountedBoxFor(Object id) {
    final box = mountedBoxes[id];
    if (box == null ||
        !box.attached ||
        !box.hasSize ||
        isKeptAliveOffscreen(box)) {
      return null;
    }
    return box;
  }

  /// Where the pinned item is laid out in [viewport], for
  /// [RenderSliverTurnStage.anchorOf].
  ({double top, double extent})? anchorIn(Object id, RenderViewport viewport) {
    return switch (laidOutItem(id)) {
      (:final top, :final extent, :final box)
          when identical(RenderAbstractViewport.maybeOf(box), viewport) =>
        (top: top, extent: extent),
      _ => null,
    };
  }

  /// Callback passed to [TurnScrollScope.onItemLayout].
  void onItemLayout(Object id, double extent, RenderBox box) {
    _extentSum += extent - (extents[id] ?? 0);
    extents[id] = extent;
    mountedBoxes[id] = box;
  }

  /// Callback passed to [TurnScrollScope.onEntryLayout].
  void onEntryLayout(Object id, double extent, RenderBox box) {
    entryExtents[id] = extent;
  }

  /// Whether detaching [id] may drop its cached entry extent.
  @protected
  bool canClearEntryExtent(Object id) => true;

  /// Callback passed to [TurnScrollScope.onItemDetach].
  void onItemDetach(Object id, RenderBox box) {
    if (identical(mountedBoxes[id], box)) {
      mountedBoxes.remove(id);
      if (canClearEntryExtent(id)) entryExtents.remove(id);
    }
  }

  /// Callback passed to [TurnScrollScope.onTurnStageAttach].
  // Passed as a callback tear-off to TurnScrollScope.
  // ignore: use_setters_to_change_properties
  void onTurnStageAttach(RenderSliverTurnStage stage) {
    activeTurnStage = stage;
  }

  /// Callback passed to [TurnScrollScope.onTurnStageDetach].
  void onTurnStageDetach(RenderSliverTurnStage stage) {
    if (identical(activeTurnStage, stage)) {
      activeTurnStage = null;
    }
  }

  /// Schedules a post-frame flight of the current pin anchor to its resting
  /// position.
  void schedulePinScroll() {
    final pin = _anchor;
    if (pin is! PinAnchor) return;
    pin.flightPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(_anchor, pin) || !pin.flightPending) return;
      _runPinScroll(pin);
    });
  }

  void _runPinScroll(PinAnchor pin) {
    final pos = turnPosition;
    if (pos == null || !pos.hasContentDimensions || !pos.hasPixels) {
      if (++pin.retries <= _maxPinRetries) {
        schedulePinScroll();
      } else {
        pin.flightPending = false;
        syncAutoScrolling();
      }
      return;
    }
    pin
      ..flightPending = false
      ..retries = 0;
    final target = pinTargetOffset() ?? pos.maxScrollExtent;
    final animate = !MediaQuery.disableAnimationsOf(context);
    if (!animate) {
      if ((pos.pixels - target).abs() > 0.5) programmaticJumpTo(pos, target);
      syncAutoScrolling();
      return;
    }
    unawaited(
      pos.animateToTarget(
        motion: resolvedMotion,
        vsync: this,
        resolveTarget: () {
          if (!mounted) return null;
          final current = _anchor;
          if (identical(current, pin)) {
            return pinTargetOffset() ?? pos.maxScrollExtent;
          }
          // The turn outgrew the viewport mid-flight: carry on to the bottom
          // with the velocity the flight already has.
          if (current is BottomAnchor && identical(current, pin.followedBy)) {
            return pos.maxScrollExtent;
          }
          return null;
        },
      ),
    );
    if (!pos.isTrackingTarget) {
      syncAutoScrolling();
    }
  }

  /// Computes the total pinned obstruction (e.g. pinned `SliverAppBar` and
  /// `SliverPersistentHeader`s) that items scroll under above [target]
  /// (either a [RenderBox] or a [RenderSliver]).
  double pinnedObstructionFor(RenderObject target) {
    var obstruction = 0.0;
    RenderObject? node = target;
    while (node != null && node is! RenderViewportBase) {
      if (node is RenderSliver &&
          node.constraints.growthDirection == GrowthDirection.forward) {
        final parentData = node.parentData;
        if (parentData is ContainerParentDataMixin<RenderSliver>) {
          var prev = parentData.previousSibling;
          while (prev != null) {
            obstruction += prev.geometry?.maxScrollObstructionExtent ?? 0;
            final prevData = prev.parentData;
            prev = prevData is ContainerParentDataMixin<RenderSliver>
                ? prevData.previousSibling
                : null;
          }
        }
      }
      node = node.parent;
    }
    return obstruction;
  }

  /// The offset at which the pinned item [pinnedId] rests, from where its
  /// top is ([itemTopOffset]: laid out, or estimated when an item above it
  /// grew by more than the cache in one frame, say), or `null` when the view
  /// cannot tell.
  ///
  /// Reads no render box sizes, so it is safe to call while the viewport is
  /// applying its dimensions (mid-layout).
  double? _pinRestOffset(
    Object pinnedId,
    TurnScrollPosition pos, {
    bool clamp = true,
  }) {
    final item = itemPlacement(pinnedId);
    if (item == null) return null;
    final obstruction = switch (item.box ?? activeTurnStage) {
      final RenderObject target when target.attached => pinnedObstructionFor(
        target,
      ),
      _ => 0.0,
    };
    final topInset = math.max(effectiveTop + extraTopObstruction, obstruction);
    final usable = math.max<double>(
      0,
      pos.viewportDimension - topInset - effectiveBottom,
    );
    final minExtent = RenderSliverTurnStage.computeMinExtent(
      usableExtent: usable,
      anchorExtent: item.extent,
      anchorConfig: effectiveAnchorConfig,
    );
    final target = item.top + (minExtent - usable) - topInset;
    return clamp
        ? target.clamp(pos.minScrollExtent, pos.maxScrollExtent)
        : target;
  }

  /// Computes the ideal scroll offset to pin [widgetPinnedId] inside the usable
  /// viewport.
  double? pinTargetOffset() {
    final pinnedId = widgetPinnedId;
    final pos = turnPosition;
    if (pinnedId == null ||
        pos == null ||
        !pos.hasViewportDimension ||
        !pos.hasContentDimensions) {
      return null;
    }
    return _pinRestOffset(pinnedId, pos);
  }

  /// Whether [box] is kept alive offscreen in a sliver adaptor's keep-alive
  /// bucket (where its layout offset is stale).
  bool isKeptAliveOffscreen(RenderBox box) {
    RenderObject? node = box;
    while (node != null) {
      final parentData = node.parentData;
      if (parentData is SliverMultiBoxAdaptorParentData) {
        return parentData.keptAlive;
      }
      if (node is RenderSliver) return false;
      node = node.parent;
    }
    return false;
  }

  /// How far below the top of the usable viewport an item of [extent] sits
  /// at [alignment] (`0.0` top .. `1.0` bottom).
  ///
  /// An item taller than the usable viewport always shows its top: there is
  /// no room to align it anywhere else without hiding its beginning.
  static double alignmentInset(
    double alignment, {
    required double usable,
    required double extent,
  }) => alignment * math.max(0, usable - extent);

  /// Returns the exact scroll offset to align the laid-out item [id] at
  /// [alignment] (`0.0` top .. `1.0` bottom) within the usable viewport, or
  /// `null` if [id] is not currently laid out on screen or in the cache.
  double? exactOffsetFor(
    Object id, {
    required double alignment,
    required double minScrollExtent,
    required double maxScrollExtent,
    required double viewportDimension,
  }) => offsetToShow(
    id,
    alignment: alignment,
    viewportDimension: viewportDimension,
    laidOutOnly: true,
  )?.clamp(minScrollExtent, maxScrollExtent);

  @override
  double resolveMaxScrollExtent({
    required double minScrollExtent,
    required double maxScrollExtent,
    required double viewportDimension,
  }) {
    // Above zero, the viewport's maximum is exact. At zero it may be clamped:
    // a viewport keeps its center reachable at the top, even when there is
    // less than a viewport of content from the center down.
    if (maxScrollExtent > 0) return maxScrollExtent;
    final viewport = turnViewport;
    final center = viewport?.center;
    if (viewport == null || center == null) return maxScrollExtent;
    var below = 0.0;
    for (
      RenderSliver? sliver = center;
      sliver != null;
      sliver = viewport.childAfter(sliver)
    ) {
      final geometry = sliver.geometry;
      if (geometry == null) return maxScrollExtent;
      below += geometry.scrollExtent;
    }
    // The bottom: the content's end at the bottom of the viewport. With less
    // content than a viewport in all, the top stays where it is.
    return math.max(
      minScrollExtent,
      math.min(maxScrollExtent, below - viewportDimension),
    );
  }

  @override
  double? adjustPixelsOnDimensions({
    required double pixels,
    required double minScrollExtent,
    required double maxScrollExtent,
    required double viewportDimension,
    double? previousMaxScrollExtent,
  }) {
    final usableBottom = viewportDimension - effectiveBottom;
    final prevUsableBottom = lastUsableBottom;
    lastUsableBottom = usableBottom;
    final centerShift = takePendingCenterShift();
    final pos = turnPosition;

    // Where the held item's edge says the offset should be: it replaces the
    // offset (center shifts included), and the bottom edge still moves it.
    var nextPixels = pixels + centerShift;
    var shifted = centerShift != 0;

    // The one place the current anchor decides where the offset goes.
    switch (_anchor) {
      case final ReadingAnchor reading:
        final top = itemTopOffset(reading.id);
        if (top == null) {
          setAnchor(const FreeAnchor(), sync: false);
        } else {
          nextPixels = top - reading.screenOffset;
          shifted = (nextPixels - pixels).abs() > 0.5;
        }
      case final ItemAnchor item:
        final target = _resolveItemAnchor(
          item,
          minScrollExtent: minScrollExtent,
          maxScrollExtent: maxScrollExtent,
          viewportDimension: viewportDimension,
        );
        if (target != null) return target;
        setAnchor(const FreeAnchor(), sync: false);
      case final BottomAnchor bottom:
        if (bottom.settling) {
          bottom.passes++;
          if (hasExactBottomExtent() ||
              maxScrollExtent <= minScrollExtent ||
              bottom.passes >= maxBottomSettlePasses) {
            bottom.settling = false;
            // Settled short of the bottom, a flight takes it from here.
            if (!widgetFollowBottom || bottom.lead != 0) {
              setAnchor(const FreeAnchor(), sync: false);
            }
          }
          return maxScrollExtent - bottom.lead;
        }
        // Following without a flight: the bottom, at once.
        if (followsInstantly) return maxScrollExtent;
      // Following with a flight: see below, after the inset is accounted for.
      case final PinAnchor pin:
        if (reservedTrailingSpace > 0.5) pin.fitted = true;
        if (pos != null && _outgrewPin(pin, pos, pixels, maxScrollExtent)) {
          final bottom = pin.followedBy = BottomAnchor(settling: false);
          setAnchor(bottom, sync: false);
          _syncAnchorAfterLayout();
          if (followsInstantly) return maxScrollExtent;
          // A flight toward the pin redirects itself; otherwise one starts
          // below.
          break;
        }
        // Once the flight has settled the pinned item holds its place while
        // content around it changes.
        if (!pin.flightPending && pos != null && !pos.isTrackingTarget) {
          final target = _pinRestOffset(pin.id, pos);
          if (target != null) return target;
        }
      case FreeAnchor():
        break;
    }

    final wasAtMax =
        previousMaxScrollExtent != null &&
        pixels >= previousMaxScrollExtent - bottomTolerance;
    final adjusted = applyBottomEdgeDelta(
      nextPixels: nextPixels,
      shifted: shifted,
      wasAtMax: wasAtMax,
      prevUsableBottom: prevUsableBottom,
      usableBottom: usableBottom,
      minScrollExtent: minScrollExtent,
      maxScrollExtent: maxScrollExtent,
    );

    // The bottom edge may have moved the held item: hold it there now.
    if ((_anchor, adjusted) case (final ReadingAnchor reading, final next?)) {
      final top = itemTopOffset(reading.id);
      if (top != null) {
        reading.screenOffset =
            top - next.clamp(minScrollExtent, maxScrollExtent);
      }
    }

    // Following the bottom with a flight: the content grew below the fold.
    if (_anchor case final BottomAnchor bottom) {
      final next = adjusted ?? pixels;
      if (next > maxScrollExtent) return maxScrollExtent;
      if (maxScrollExtent - next > 0.5) _scheduleFollowFlight(bottom);
    }
    return adjusted;
  }

  /// Where [item] wants the offset to be, or `null` when the view cannot
  /// tell where the item is (the anchor is then dropped).
  ///
  /// Until the item is laid out, the offset follows its estimate, which
  /// improves as what is around it is measured. Once it is laid out, the
  /// offset is exact and the anchor has done its job: the item is then held
  /// where it landed like anything the reader is looking at (or let go, when
  /// the view does not hold the reading position). An anchor that settles
  /// short of the item, for a flight to glide from, is let go by that flight.
  double? _resolveItemAnchor(
    ItemAnchor item, {
    required double minScrollExtent,
    required double maxScrollExtent,
    required double viewportDimension,
  }) {
    final laidOut = itemPlacement(item.id, laidOutOnly: true);
    final offset = offsetToShow(
      item.id,
      alignment: item.alignment,
      viewportDimension: viewportDimension,
    );
    if (offset == null) return null;
    final target = (offset - item.lead).clamp(
      minScrollExtent,
      maxScrollExtent,
    );
    if (laidOut != null && item.lead == 0) {
      setAnchor(
        widgetHoldReadingAt != null
            ? ReadingAnchor(item.id, laidOut.top - target)
            : const FreeAnchor(),
        sync: false,
      );
    }
    return target;
  }

  /// Whether the pinned turn of [pin] has outgrown the viewport while the
  /// view follows the bottom: no space is reserved below it any more and the
  /// bottom is past where the pin rests.
  bool _outgrewPin(
    PinAnchor pin,
    TurnScrollPosition pos,
    double pixels,
    double maxExtent,
  ) {
    if (!widgetFollowBottom ||
        !pin.fitted ||
        pin.flightPending ||
        reservedTrailingSpace > 0.5) {
      return false;
    }
    // Where the view cannot tell where the pin rests, a pin that has landed
    // rests where it is.
    final rest =
        _pinRestOffset(pin.id, pos, clamp: false) ??
        (pos.isTrackingTarget ? null : pixels);
    return rest != null && maxExtent - rest > bottomTolerance;
  }

  /// Starts a flight after the bottom at the end of the frame (a flight cannot
  /// start while the viewport is laying out), unless one is on its way.
  void _scheduleFollowFlight(BottomAnchor bottom) {
    if (bottom.flightPending || (turnPosition?.isTrackingTarget ?? false)) {
      return;
    }
    bottom.flightPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      bottom.flightPending = false;
      if (!mounted) return;
      final pos = turnPosition;
      if (identical(_anchor, bottom) &&
          pos != null &&
          pos.hasPixels &&
          pos.hasContentDimensions &&
          !pos.isTrackingTarget) {
        unawaited(followBottomFlight(pos, bottom));
      }
      syncAutoScrolling();
    });
  }

  /// Flies to the bottom and keeps flying after it while [bottom] is the
  /// anchor: each time the content grows the spring redirects to the new
  /// bottom with the velocity it has.
  ///
  /// [estimate] stands in for `maxScrollExtent` while the bottom extent is
  /// not exact yet.
  Future<bool> followBottomFlight(
    TurnScrollPosition pos,
    BottomAnchor bottom, {
    Motion? motion,
    double Function()? estimate,
  }) => pos.animateToTarget(
    motion: motion ?? resolvedMotion,
    vsync: this,
    resolveTarget: () {
      if (!mounted || !identical(_anchor, bottom)) return null;
      if (estimate != null && !hasExactBottomExtent()) return estimate();
      return pos.maxScrollExtent;
    },
  );

  /// Reports a change of [anchor] made during layout once the frame is done,
  /// when listeners may rebuild.
  void _syncAnchorAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      turnController.updatePinActive(active: pinnedActive);
      syncAutoScrolling();
    });
  }

  /// Moves the content with the bottom edge of the view when it moves, for
  /// a view that shifts with it (`shiftWithBottomEdge`) or follows the
  /// bottom; otherwise only keeps the offset from resting past the bottom.
  ///
  /// A view that was at the bottom stays at the bottom when the edge moves.
  double? applyBottomEdgeDelta({
    required double nextPixels,
    required bool shifted,
    required bool wasAtMax,
    required double? prevUsableBottom,
    required double usableBottom,
    required double minScrollExtent,
    required double maxScrollExtent,
  }) {
    if (prevUsableBottom == null) {
      return shifted
          ? nextPixels.clamp(minScrollExtent, maxScrollExtent)
          : null;
    }
    final bottomEdgeDelta = prevUsableBottom - usableBottom;
    if (bottomEdgeDelta.abs() <= 0.5) {
      return shifted
          ? nextPixels.clamp(minScrollExtent, maxScrollExtent)
          : null;
    }

    final pos = turnPosition;
    final current = _anchor;
    // Unless asked to, or following the bottom, the content keeps its offset
    // like any scroll view's; it only never rests past the bottom.
    if (!widgetShiftWithBottomEdge && current is! BottomAnchor) {
      return shifted || nextPixels > maxScrollExtent
          ? nextPixels.clamp(minScrollExtent, maxScrollExtent)
          : null;
    }

    // A view resting on its top edge (opened at the top, or scrolled all the
    // way up) keeps its top when the bottom inset changes: shifting would
    // scroll the reader away from what they are looking at.
    final atTop =
        nextPixels <= minScrollExtent + 0.5 &&
        maxScrollExtent > minScrollExtent;
    // A flight to an item or a pin aims at a place measured from the top, so
    // the inset leaves it alone. A flight to the bottom moves with the inset
    // where that carries the content the way the flight goes: see below.
    final flyingToBottom =
        bottomFlightEpoch == navEpoch || current is BottomAnchor;
    if (atTop ||
        (current is PinAnchor && current.flightPending) ||
        (pos != null && pos.isTrackingTarget && !flyingToBottom)) {
      return shifted
          ? nextPixels.clamp(minScrollExtent, maxScrollExtent)
          : null;
    }

    // At the bottom before, at the bottom after: with trailing space reserved
    // for a pinned turn the maximum does not move by the inset, so shifting by
    // the inset would carry the reader away from the bottom.
    if (wasAtMax) return maxScrollExtent;

    // On its way to the bottom, the content only ever moves up. A bottom edge
    // coming up (a keyboard opening) carries it up with the edge, so nothing
    // above the composer is covered. A bottom edge going down (a keyboard
    // closing) would carry it down, against the flight: the content stays
    // where it is instead, the space below fills with what comes next, and
    // the flight carries on. It never rests past the bottom.
    final inFlight =
        (pos != null && pos.isTrackingTarget) ||
        (current is BottomAnchor && current.flightPending);
    if (flyingToBottom && inFlight && bottomEdgeDelta < 0) {
      return shifted || nextPixels > maxScrollExtent
          ? nextPixels.clamp(minScrollExtent, maxScrollExtent)
          : null;
    }

    return (nextPixels + bottomEdgeDelta).clamp(
      minScrollExtent,
      maxScrollExtent,
    );
  }

  /// Everything above the bottom clearance, in scroll offset terms: what
  /// `maxScrollExtent` leaves once the bottom inset is taken out. A flight
  /// that freezes this (rather than `maxScrollExtent`) still lands at the true
  /// bottom when the inset changes mid-flight.
  double contentEndOf(TurnScrollPosition pos) =>
      pos.maxScrollExtent + pos.viewportDimension - effectiveBottom;

  /// The offset of the bottom for a [contentEnd] from [contentEndOf], with the
  /// bottom clearance as it is now.
  double bottomOffsetFor(TurnScrollPosition pos, double contentEnd) =>
      contentEnd + effectiveBottom - pos.viewportDimension;

  /// Waits for the end of the next frame.
  Future<void> nextFrame() {
    final completer = Completer<void>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!completer.isCompleted) completer.complete();
    });
    return completer.future;
  }

  /// Releases whatever the view was holding on to and invalidates pending
  /// navigation, without syncing [TurnScrollController.isAutoScrolling] yet.
  void resetAutoScrollState() {
    navigationTarget = null;
    setAnchor(const FreeAnchor(), sync: false);
    turnController.updatePinActive(active: false);
    _activeNavigationEpoch = null;
    navEpoch++;
  }

  @override
  void onUserScroll() {
    resetAutoScrollState();
    syncAutoScrolling();
  }

  @override
  void onScrollIdle() {
    _armFollowBottomIfAtBottom();
    _scheduleReadingHold();
  }

  var _visibleItemsScheduled = false;

  @override
  void updateVisibleItems() {
    if (_visibleItemsScheduled) return;
    _visibleItemsScheduled = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _visibleItemsScheduled = false;
        if (mounted) turnController.updateVisibleItems(_visibleItems());
      })
      ..ensureVisualUpdate();
  }

  /// The items at least partly inside the usable viewport, by where they
  /// are laid out, top to bottom.
  TurnVisibleItems? _visibleItems() {
    final pos = turnPosition;
    if (pos == null || !pos.hasPixels || !pos.hasViewportDimension) {
      return null;
    }
    final from = pos.pixels + effectiveTop;
    final to = pos.pixels + pos.viewportDimension - effectiveBottom;
    Object? first;
    Object? last;
    var firstTop = double.infinity;
    var lastTop = double.negativeInfinity;
    for (final id in mountedBoxes.keys) {
      final item = laidOutItem(id);
      if (item == null || item.top + item.extent <= from || item.top >= to) {
        continue;
      }
      if (item.top < firstTop) (first, firstTop) = (id, item.top);
      if (item.top > lastTop) (last, lastTop) = (id, item.top);
    }
    return first == null || last == null
        ? null
        : TurnVisibleItems(first: first, last: last);
  }

  @override
  void onMetricsChanged(double pixels, double maxScrollExtent) {
    if (turnController.wantsVisibleItems) updateVisibleItems();
    turnController
      ..updateBottomDistance(
        maxScrollExtent - pixels,
        threshold: widgetJumpThreshold,
      )
      ..updateAutoScrolling(active: isAutoScrolling);
  }
}
