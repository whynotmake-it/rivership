import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';
import 'package:turns/src/scroll/seeking_sliver_list.dart';
import 'package:turns/src/scroll/turn_child_delegate.dart';
import 'package:turns/src/scroll/turn_extent_estimator.dart';
import 'package:turns/src/scroll/turn_scroll_controller.dart';
import 'package:turns/src/scroll/turn_scroll_engine.dart';
import 'package:turns/src/scroll/turn_section_header.dart';
import 'package:turns/src/scroll/turn_sliver.dart';

/// Builds a section header for [TurnScrollView.sectioned].
///
/// Used for both the scrolling inline header and, when
/// [TurnScrollView.stickySectionHeaders] is `true`, the pinned sticky copy.
/// Read [TurnSectionHeader.isStickyOf] or [TurnSectionHeader.slotOffsetOf]
/// from [context] if the two roles should look different.
typedef TurnSectionHeaderBuilder<S> =
    Widget Function(BuildContext context, S section);

/// A scroll view built for chat transcripts, AI streaming replies, and
/// message feeds.
///
/// Opens at the bottom or any [initialItemId] in O(1), prepends older items
/// without visual shift or losing widget `State`, and pins an active turn by
/// reserving trailing space rather than moving items between slivers.
///
/// Use [TurnScrollView.new] for flat chronological lists, or
/// [TurnScrollView.sectioned] for grouped section headers (such as dates)
/// with optional sticky headers. For arbitrary slivers like `SliverAppBar`,
/// use `CustomTurnScrollView`.
class TurnScrollView<S extends Object> extends StatefulWidget {
  /// Creates a flat chronological turn scroll view.
  const TurnScrollView({
    required this.itemCount,
    required this.itemId,
    required this.itemBuilder,
    super.key,
    this.pinnedId,
    this.initialItemId,
    this.initialAlignment = 0,
    this.initialAtBottom = true,
    this.leadingSlivers = const [],
    this.tailSliver,
    this.controller,
    this.padding,
    this.applyTopPadding = true,
    this.applyBottomPadding = true,
    this.itemSpacing = 24,
    this.jumpThreshold = 160,
    this.anchorConfig = TurnAnchorConfig.standard,
    this.autoScrollMotion,
    this.physics,
    this.scrollCacheExtent,
    this.followBottom = false,
    this.shiftWithBottomEdge = false,
    this.holdReadingAt = 0.5,
    this.maxAnimatedViewports = 3,
    this.clipBehavior = Clip.hardEdge,
    this.keyboardDismissBehavior,
    this.dragStartBehavior = DragStartBehavior.start,
  }) : assert(itemCount >= 0, 'itemCount must be non-negative'),
       assert(itemSpacing >= 0, 'itemSpacing must be non-negative'),
       assert(
         holdReadingAt == null || (holdReadingAt >= 0 && holdReadingAt <= 1),
         'holdReadingAt must be null or in [0.0, 1.0]',
       ),
       assert(
         maxAnimatedViewports >= 0,
         'maxAnimatedViewports must be non-negative',
       ),
       sectionId = null,
       sectionHeaderBuilder = null,
       stuckSectionHeaderBuilder = null,
       stickySectionHeaders = false,
       stickyHeaderIgnoresPointer = true,
       stickyHeaderTopOffset = null,
       stickyHeaderClearsContent = true,
       sectionHeaderSpacing = 0;

  /// Creates a turn scroll view grouped into sections of type [S].
  ///
  /// Renders an inline header before each section change
  /// (`i == 0 || sectionId(i) != sectionId(i - 1)`), placed outside
  /// [TurnScrollItem] so [TurnScrollController.scrollTo] lands below it.
  ///
  /// When [stickySectionHeaders] is `true`, pins the active section's header
  /// at the top clearance (or [stickyHeaderTopOffset]) and pushes it up as the
  /// next header arrives. While stuck, the inline header hides in place (or
  /// renders [stuckSectionHeaderBuilder]) so it never appears twice.
  const TurnScrollView.sectioned({
    required this.itemCount,
    required this.itemId,
    required this.itemBuilder,
    required S Function(int index) this.sectionId,
    required TurnSectionHeaderBuilder<S> this.sectionHeaderBuilder,
    super.key,
    this.stuckSectionHeaderBuilder,
    this.stickySectionHeaders = true,
    this.stickyHeaderIgnoresPointer = true,
    this.stickyHeaderTopOffset,
    this.stickyHeaderClearsContent = true,
    this.sectionHeaderSpacing = 0,
    this.pinnedId,
    this.initialItemId,
    this.initialAlignment = 0,
    this.initialAtBottom = true,
    this.leadingSlivers = const [],
    this.tailSliver,
    this.controller,
    this.padding,
    this.applyTopPadding = true,
    this.applyBottomPadding = true,
    this.itemSpacing = 24,
    this.jumpThreshold = 160,
    this.anchorConfig = TurnAnchorConfig.standard,
    this.autoScrollMotion,
    this.physics,
    this.scrollCacheExtent,
    this.followBottom = false,
    this.shiftWithBottomEdge = false,
    this.holdReadingAt = 0.5,
    this.maxAnimatedViewports = 3,
    this.clipBehavior = Clip.hardEdge,
    this.keyboardDismissBehavior,
    this.dragStartBehavior = DragStartBehavior.start,
  }) : assert(itemCount >= 0, 'itemCount must be non-negative'),
       assert(itemSpacing >= 0, 'itemSpacing must be non-negative'),
       assert(
         holdReadingAt == null || (holdReadingAt >= 0 && holdReadingAt <= 1),
         'holdReadingAt must be null or in [0.0, 1.0]',
       ),
       assert(
         maxAnimatedViewports >= 0,
         'maxAnimatedViewports must be non-negative',
       ),
       assert(
         sectionHeaderSpacing >= 0,
         'sectionHeaderSpacing must be non-negative',
       );

  /// Number of items in chronological order (oldest first).
  final int itemCount;

  /// Returns a stable, cheap identifier for the item at `index`.
  final Object Function(int index) itemId;

  /// Builds the widget for the item at `index`.
  final IndexedWidgetBuilder itemBuilder;

  /// Returns the section key for the item at `index` (set by
  /// [TurnScrollView.sectioned]).
  final S Function(int index)? sectionId;

  /// Builds inline and sticky section headers (set by
  /// [TurnScrollView.sectioned]).
  ///
  /// Read [TurnSectionHeader] from `context` to tell roles apart. Sticky
  /// overlays clip to the viewport when pushed out by the next header.
  final TurnSectionHeaderBuilder<S>? sectionHeaderBuilder;

  /// Builds a replacement for an inline header while its sticky copy is shown.
  ///
  /// Defaults to `null`, hiding the inline header in place so it never shows
  /// twice. Use this when the sticky copy repeats only part of the inline
  /// header (such as keeping a divider rule while a date pill sticks). Pass
  /// [sectionHeaderBuilder] here too to handle all roles via
  /// [TurnSectionHeader.isStuckOf].
  ///
  /// Must match the inline header's height to avoid scroll shifts, and return
  /// the same widget type to preserve `State`.
  final TurnSectionHeaderBuilder<S>? stuckSectionHeaderBuilder;

  /// Whether to pin the active section header at the top while scrolling.
  ///
  /// Defaults to `true` in [TurnScrollView.sectioned] and `false` otherwise.
  final bool stickySectionHeaders;

  /// Whether the sticky header overlay ignores pointer events.
  ///
  /// Defaults to `true` so drags over floating headers scroll the list. Set to
  /// `false` if headers contain interactive controls.
  final bool stickyHeaderIgnoresPointer;

  /// Distance in logical pixels from the top of the view to the sticky header.
  ///
  /// Defaults to `null`, placing the header at the top clearance (safe area
  /// plus `padding.top`). Set this to float the header elsewhere, such as
  /// under a translucent app bar. Stuck detection, push-up motion, and
  /// [TurnScrollController.scrollTo] clearance all follow this offset.
  final double? stickyHeaderTopOffset;

  /// Whether top-aligned items and pinned turns leave space below the sticky
  /// header.
  ///
  /// Defaults to `true`. Set to `false` if your sticky header hides at rest
  /// (showing only while scrolling) so items align to the top clearance.
  final bool stickyHeaderClearsContent;

  /// Vertical gap in logical pixels between a section header and its first
  /// item. Defaults to `0`.
  final double sectionHeaderSpacing;

  /// ID of the active turn's anchor item (such as the latest user message), or
  /// `null` when no turn is pinned.
  final Object? pinnedId;

  /// Optional item ID to open on directly in O(1).
  final Object? initialItemId;

  /// Resting alignment (`0.0` top to `1.0` bottom) for [initialItemId] within
  /// the usable viewport.
  ///
  /// Defaults to `0.0`. Items taller than the usable viewport show their top.
  final double initialAlignment;

  /// Whether a fresh non-empty list opens at the bottom when neither
  /// [pinnedId] nor [initialItemId] is set. Defaults to `true`.
  final bool initialAtBottom;

  /// Full-bleed slivers placed above item `0` in top-to-bottom order.
  ///
  /// Unlike [tailSliver], these ignore horizontal [padding] so banners and
  /// headers can span the full width.
  final List<Widget> leadingSlivers;

  /// Optional sliver below the last item, inset by horizontal [padding].
  final Widget? tailSliver;

  /// Optional controller for programmatic scrolling and scroll state.
  final TurnScrollController? controller;

  /// Extra content padding added on top of safe-area and keyboard insets.
  final EdgeInsetsGeometry? padding;

  /// Whether to add `MediaQuery.paddingOf(context).top` to `padding.top`.
  ///
  /// Defaults to `true`. Set to `false` when an outer scaffold or header
  /// already handles the top safe area. Explicit `padding.top` is always kept
  /// in sync across the top spacer, [TurnScrollScope.topClearance], and sticky
  /// headers.
  final bool applyTopPadding;

  /// Whether to add bottom safe-area and keyboard insets to `padding.bottom`.
  ///
  /// Uses `max(padding.bottom, viewInsets.bottom)` from `MediaQuery`. Defaults
  /// to `true`. Set to `false` when an outer widget handles those insets;
  /// explicit `padding.bottom` (such as a floating composer) is always kept.
  final bool applyBottomPadding;

  /// Vertical spacing in logical pixels between items. Defaults to `24`.
  final double itemSpacing;

  /// Distance above the bottom (in logical pixels) where
  /// [TurnScrollController.isAwayFromBottom] turns `true`. Defaults to `160`.
  final double jumpThreshold;

  /// Controls where a pinned turn rests and how much room stays below tall
  /// anchors. Defaults to [TurnAnchorConfig.standard].
  final TurnAnchorConfig anchorConfig;

  /// Motor motion for programmatic scrolls (`pinnedId`, `scrollTo`, and
  /// `scrollToBottom`).
  ///
  /// Defaults to `defaultTurnAutoScrollMotion`. Never affects user drag
  /// [physics]. Always jumps when `MediaQuery.disableAnimationsOf(context)` is
  /// `true`.
  final Motion? autoScrollMotion;

  /// Optional custom scroll physics.
  final ScrollPhysics? physics;

  /// Optional viewport cache extent.
  final ScrollCacheExtent? scrollCacheExtent;

  /// Whether the view stays at the bottom as content grows or shrinks while at
  /// the bottom.
  ///
  /// Animates after growing content (new items, streaming replies, loaded
  /// embeds) with [autoScrollMotion], or snaps each frame under
  /// [Motion.instant] or reduced motion.
  ///
  /// With [pinnedId], the prompt holds at the top while the reply fits, then
  /// follows the bottom once it overflows. Leave `false` to keep the prompt
  /// fixed and let long replies grow off the bottom.
  ///
  /// User scrolls and `jumpTo` release following; resting at the bottom or
  /// calling [TurnScrollController.scrollToBottom] re-arms it. Defaults to
  /// `false`.
  final bool followBottom;

  /// Whether content shifts with the viewport's bottom edge when it moves.
  ///
  /// Applies to keyboard animations, viewport resizes (like a growing
  /// composer), and bottom inset changes. When `true`, items stay anchored
  /// above the moving edge. When `false` (default), items keep their offset
  /// and are covered by the rising edge.
  ///
  /// Views using [followBottom] stay at the bottom either way, and active
  /// flings continue uninterrupted.
  final bool shiftWithBottomEdge;

  /// Where on screen the reader is assumed to read, held in place while
  /// content around it resizes, comes or goes.
  ///
  /// An alignment in the usable viewport, from `0.0` (top) to `1.0`
  /// (bottom). Away from the bottom, every layout holds the item at that
  /// line where it is, whatever the view is doing: at rest, under a finger,
  /// in a fling or an animation. What changes above the line grows upward,
  /// and what changes below it grows downward. After
  /// [TurnScrollController.scrollTo], the item held is its target, until
  /// another scroll starts. An item cut off at the top is held only when no
  /// item starts on screen, so a photo loading there does not push
  /// everything under it down.
  ///
  /// With `null` the line is the top edge: only what changes off screen is
  /// made up for. At the bottom, the newest item stays put; see also
  /// [followBottom]. Defaults to `0.5`, the middle of the screen.
  final double? holdReadingAt;

  /// The farthest an animated [TurnScrollController.scrollTo] or
  /// [TurnScrollController.scrollToBottom] visibly travels, in viewport
  /// heights.
  ///
  /// An animated scroll lays out every item it passes. A longer one first
  /// skips ahead to this far from its target, laying out only what lands on
  /// screen, and animates the rest of the way, so it stays as cheap as a
  /// short one however far it goes. Larger values look farther traveled and
  /// build more items on the way; `0` jumps straight to the target and
  /// settles there. Defaults to `3`.
  final double maxAnimatedViewports;

  /// How the viewport clips its content (see [CustomScrollView.clipBehavior]).
  final Clip clipBehavior;

  /// How drags dismiss the keyboard (see
  /// [CustomScrollView.keyboardDismissBehavior]); `null` uses
  /// [ScrollConfiguration].
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;

  /// How drag gestures are recognized (see
  /// [CustomScrollView.dragStartBehavior]).
  final DragStartBehavior dragStartBehavior;

  bool get _isSectioned => sectionId != null && sectionHeaderBuilder != null;

  @override
  State<TurnScrollView<S>> createState() => TurnScrollViewState<S>();
}

/// A built section header: its item's index and id, and where its slot's
/// top is on screen.
typedef _HeaderSlot = ({int index, Object id, double slotTop});

/// Which headers the sticky overlay shows, and which inline header is stuck
/// under it. Changes only when one of them does, not while a header is
/// pushed: that is [_StickyPush], so a push moves the headers without
/// building them again.
@immutable
class _StickyHeaderState<S extends Object> {
  const _StickyHeaderState({
    this.section,
    this.stuckHeaderItemId,
    this.outgoingSection,
  });

  final S? section;
  final Object? stuckHeaderItemId;

  /// The previous section's sticky header, still sliding out above
  /// [section]'s: once pushed off the sticky line it rides on the content
  /// until it has left the viewport (only when the overlay sits below the
  /// viewport's top edge).
  final S? outgoingSection;

  @override
  bool operator ==(Object other) =>
      other is _StickyHeaderState<S> &&
      other.section == section &&
      other.stuckHeaderItemId == stuckHeaderItemId &&
      other.outgoingSection == outgoingSection;

  @override
  int get hashCode => Object.hash(section, stuckHeaderItemId, outgoingSection);
}

/// How far the sticky header is pushed up by the next one, and where the
/// outgoing one is, relative to the sticky line.
typedef _StickyPush = ({double push, double outgoing});

/// State for [TurnScrollView].
class TurnScrollViewState<S extends Object> extends State<TurnScrollView<S>>
    with
        TickerProviderStateMixin<TurnScrollView<S>>,
        TurnScrollEngineMixin<TurnScrollView<S>> {
  static const _maxInitialPasses = 4;

  final _topKey = GlobalKey(debugLabel: 'TurnScrollView.top');
  final _belowKey = GlobalKey(debugLabel: 'TurnScrollView.below');
  var _belowListKey = GlobalKey(debugLabel: 'TurnScrollView.belowList');

  /// Bumped (with a fresh [_belowListKey]) to give both item lists new render
  /// objects on a teleport.
  ///
  /// `RenderSliverList` has no index-to-offset map: moving its scroll offset
  /// far from its current children lays out every child in between. Fresh
  /// lists start empty at the new center, so a jump lays out only what lands
  /// in the viewport.
  var _listGeneration = 0;

  /// Split index between above-center (reverse) and below-center (forward)
  /// slivers.
  var _centerIndex = 0;
  Object? _centerItemId;
  var _builtWithAbove = false;

  /// Hint map from item id to its last-built index for O(1) index resolution.
  final _indexHints = <Object, int>{};

  /// Measured inline section header heights keyed by the section's first item
  /// id.
  final _sectionHeaderExtents = <Object, double>{};

  /// The one estimate of unbuilt extents: sliver delegates, jump offsets and
  /// the bottom all ask it. It is rebuilt (O(n)) when the item set changes and
  /// updated (O(log n)) on every measurement; see [TurnExtentEstimator].
  final _estimator = TurnExtentEstimator();
  ({int count, Object? first, Object? last, double spacing, double header})?
  _estimatorSignature;

  /// Currently attached inline section header boxes keyed by first item id.
  final _mountedSectionHeaders = <Object, RenderBox>{};

  /// Measured height of the active sticky overlay header.
  double _stickyHeaderHeight = 0;

  /// Reactive sticky header state driving the overlay and which inline header
  /// is stuck under it.
  final _stickyState = ValueNotifier<_StickyHeaderState<S>>(
    const _StickyHeaderState(),
  );
  final _stickyPush = ValueNotifier<_StickyPush>((push: 0, outgoing: 0));
  var _stickySyncScheduled = false;
  TurnScrollController? _stickyListenedController;

  /// What the mounted inline headers show in their [TurnSectionHeader],
  /// keyed by the id of the item that starts their section.
  final _inlineHeaderData = <Object, ValueNotifier<TurnSectionHeaderData>>{};

  /// What the sticky copy shows in its [TurnSectionHeader].
  final _stickyHeaderData = ValueNotifier(
    const TurnSectionHeaderData(isSticky: true),
  );

  /// What the outgoing sticky copy (sliding out above the sticky one) shows.
  final _outgoingHeaderData = ValueNotifier(
    const TurnSectionHeaderData(
      isSticky: true,
      slotOffset: double.negativeInfinity,
    ),
  );

  /// One-shot pixel adjustment applied before the viewport lays out when
  /// the viewport center key moves between `_topKey` and `_belowKey` (or items
  /// move across `_centerIndex`) so visible items stay frozen to 0.0px.
  double _pendingCenterShift = 0;

  /// Last measured total scroll extent of [TurnScrollView.leadingSlivers],
  /// used as a fallback if reverse-side leading slivers have not been laid out
  /// yet when computing center shifts or split-0 coordinate estimates.
  double _lastLeadingExtent = 0;

  @override
  TurnScrollController? get widgetController => widget.controller;

  @override
  Object? get widgetPinnedId => widget.pinnedId;

  @override
  bool get widgetFollowBottom => widget.followBottom;

  @override
  bool get widgetShiftWithBottomEdge => widget.shiftWithBottomEdge;

  @override
  double? get widgetHoldReadingAt => widget.holdReadingAt;

  @override
  int get maxBottomSettlePasses => _maxInitialPasses;

  @override
  double get widgetJumpThreshold => widget.jumpThreshold;

  @override
  Motion? get widgetAutoScrollMotion => widget.autoScrollMotion;

  @override
  TurnAnchorConfig get effectiveAnchorConfig =>
      activeTurnStage?.anchorConfig ?? widget.anchorConfig;

  @override
  EdgeInsetsGeometry? get widgetPadding => widget.padding;

  @override
  bool canPinId(Object id) => _indexOfId(id) >= 0;

  /// Where the sticky overlay sits (and where an inline header counts as
  /// stuck under it).
  double get _stickyTop => widget.stickyHeaderTopOffset ?? effectiveTop;

  @override
  RenderViewport? get turnViewport {
    final below = _belowKey.currentContext?.findRenderObject();
    final viewport = below?.parent;
    return viewport is RenderViewport ? viewport : null;
  }

  @override
  double get extraTopObstruction {
    if (!_hasStickyHeaders || !widget.stickyHeaderClearsContent) return 0;
    final h = _stickyHeaderHeight > 0
        ? _stickyHeaderHeight
        : _meanSectionHeaderExtent;
    // Items clear the overlay's bottom, and never go above the top clearance.
    return math.max(
      0,
      _stickyTop + h + widget.sectionHeaderSpacing - effectiveTop,
    );
  }

  double get _topSpacer => effectiveTop;

  double get _bottomSpacer => effectiveBottom;

  bool get _hasStickyHeaders =>
      widget._isSectioned && widget.stickySectionHeaders;

  @override
  void initState() {
    super.initState();
    _initCenter(initial: true);
    _syncEstimator();
    initEngine();
    _syncStickyListener();
    _seedInitialStickyState();
    if (_hasStickyHeaders) {
      _scheduleStickySync();
    }
  }

  @override
  void didUpdateWidget(TurnScrollView<S> oldWidget) {
    super.didUpdateWidget(oldWidget);
    updateEngineController(oldWidget.controller);
    _syncEstimator();
    _syncStickyListener();
    _reconcileCenter(oldWidget);
    updateEnginePinnedId(oldWidget.pinnedId);
    updateEngineFollowBottom(wasFollowing: oldWidget.followBottom);
    syncAutoScrolling();
    if (_hasStickyHeaders) {
      if (widget.itemCount == 0) {
        _setStickyState(const _StickyHeaderState());
      } else {
        _scheduleStickySync();
      }
    } else if (_stickyState.value.section != null ||
        _stickyState.value.stuckHeaderItemId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_hasStickyHeaders) {
          _stickyState.value = const _StickyHeaderState();
        }
      });
    }
  }

  @override
  void dispose() {
    _detachStickyListener();
    _stickyState.dispose();
    _stickyPush.dispose();
    _stickyHeaderData.dispose();
    _outgoingHeaderData.dispose();
    _mountedSectionHeaders.clear();
    _indexHints.clear();
    disposeEngine();
    super.dispose();
  }

  void _syncStickyListener() {
    final desired = _hasStickyHeaders ? turnController : null;
    if (identical(_stickyListenedController, desired)) return;
    _detachStickyListener();
    if (desired != null) {
      desired.addListener(_onScrollForSticky);
      _stickyListenedController = desired;
    }
  }

  void _detachStickyListener() {
    _stickyListenedController?.removeListener(_onScrollForSticky);
    _stickyListenedController = null;
  }

  void _seedInitialStickyState() {
    if (!_hasStickyHeaders || widget.itemCount == 0) return;
    final sectionOf = widget.sectionId!;
    if (widget.initialItemId case final initId?) {
      final idx = _indexOfId(initId);
      if (idx >= 0) {
        final hidden = _isSectionStart(idx) && widget.initialAlignment <= 0
            ? initId
            : null;
        _stickyState.value = _StickyHeaderState<S>(
          section: sectionOf(idx),
          stuckHeaderItemId: hidden,
        );
        return;
      }
    }
    if (!widget.initialAtBottom &&
        widget.pinnedId == null &&
        widget.leadingSlivers.isEmpty) {
      _stickyState.value = _StickyHeaderState<S>(
        section: sectionOf(0),
        stuckHeaderItemId: widget.itemId(0),
      );
    }
  }

  void _onScrollForSticky() {
    if (!_hasStickyHeaders || !mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _scheduleStickySync();
      return;
    }
    _syncStickyHeader();
  }

  void _scheduleStickySync() {
    if (_stickySyncScheduled || !_hasStickyHeaders) return;
    _stickySyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _stickySyncScheduled = false;
      if (!mounted || !_hasStickyHeaders) return;
      _syncStickyHeader();
    });
  }

  void _setStickyState(
    _StickyHeaderState<S> next, {
    _StickyPush push = (push: 0, outgoing: 0),
  }) {
    final pushed =
        (push.push - _stickyPush.value.push).abs() > 0.25 ||
        (push.outgoing - _stickyPush.value.outgoing).abs() > 0.25;
    if (_stickyState.value == next && !pushed) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _scheduleStickySync();
      return;
    }
    _stickyState.value = next;
    if (pushed) _stickyPush.value = push;
  }

  bool _isSectionStart(int index) {
    final sectionOf = widget.sectionId;
    if (sectionOf == null || index < 0 || index >= widget.itemCount) {
      return false;
    }
    return index == 0 || sectionOf(index) != sectionOf(index - 1);
  }

  /// Running sum of [_sectionHeaderExtents] values (O(1) mean).
  double _sectionHeaderExtentSum = 0;

  double get _meanSectionHeaderExtent {
    if (_sectionHeaderExtents.isEmpty) return 32;
    return _sectionHeaderExtentSum / _sectionHeaderExtents.length;
  }

  void _clearSectionHeaderExtents() {
    _sectionHeaderExtents.clear();
    _sectionHeaderExtentSum = 0;
    _estimator.markStale();
  }

  double? _extentOf(Object id) => extents[id];

  double? _headerExtentOf(Object id) => _sectionHeaderExtents[id];

  TurnExtentEstimator get _extents {
    if (_estimator.isStale) {
      _estimator.rebuild(
        count: widget.itemCount,
        itemId: widget.itemId,
        spacing: widget.itemSpacing,
        extentOf: _extentOf,
        headerExtentOf: _headerExtentOf,
        isSectionStart: _isSectionStart,
        headerSpacing: widget.sectionHeaderSpacing,
      );
    }
    return _estimator;
  }

  bool _centerMatchesEstimator(int prevCount) {
    final id = _centerItemId;
    if (id == null || _centerIndex < 0 || _centerIndex >= prevCount) {
      return true;
    }
    return widget.itemId(_centerIndex) == id;
  }

  /// Updates or marks the estimate stale when the item set (or what shapes an
  /// item's slot) changed.
  void _syncEstimator() {
    final count = widget.itemCount;
    final next = (
      count: count,
      first: count == 0 ? null : widget.itemId(0),
      last: count == 0 ? null : widget.itemId(count - 1),
      spacing: widget.itemSpacing,
      header: widget._isSectioned ? widget.sectionHeaderSpacing : -1.0,
    );
    final prev = _estimatorSignature;
    if (prev == next) return;
    _estimatorSignature = next;
    if (prev != null &&
        !_estimator.isStale &&
        prev.count > 0 &&
        count > prev.count &&
        prev.spacing == next.spacing &&
        prev.header == next.header &&
        prev.first == next.first &&
        widget.itemId(prev.count - 1) == prev.last &&
        _centerMatchesEstimator(prev.count)) {
      _estimator.append(
        newCount: count,
        itemId: widget.itemId,
        extentOf: _extentOf,
        headerExtentOf: _headerExtentOf,
        isSectionStart: _isSectionStart,
      );
      return;
    }
    _estimator.markStale();
  }

  /// Records a measurement, or notices the item moved from where it was
  /// built (an insert or removal), which makes the estimate stale.
  void _recordMeasurement(
    Object id,
    double extent, {
    required bool isHeader,
  }) {
    if (_estimator.isStale) return;
    final index = _indexHints[id];
    if (index == null ||
        index >= widget.itemCount ||
        widget.itemId(index) != id) {
      _estimator.markStale();
      return;
    }
    if (isHeader) {
      _estimator.setHeaderExtent(index, extent);
    } else {
      _estimator.setItemExtent(index, extent);
    }
  }

  @override
  bool canClearEntryExtent(Object id) =>
      !_mountedSectionHeaders.containsKey(id);

  void _onSectionHeaderLayout(Object itemId, double height, RenderBox box) {
    final moved =
        _sectionHeaderExtents[itemId] != height ||
        !identical(_mountedSectionHeaders[itemId], box);
    _sectionHeaderExtentSum += height - (_sectionHeaderExtents[itemId] ?? 0);
    _sectionHeaderExtents[itemId] = height;
    _mountedSectionHeaders[itemId] = box;
    _recordMeasurement(itemId, height, isHeader: true);
    // A header that is new, or a new size, moves what the sticky state is
    // worked out from; one laid out again as it was does not.
    if (moved && _hasStickyHeaders) _scheduleStickySync();
  }

  void _onSectionHeaderDetach(Object itemId, RenderBox box) {
    if (identical(_mountedSectionHeaders[itemId], box)) {
      _mountedSectionHeaders.remove(itemId);
      if (!mountedBoxes.containsKey(itemId)) entryExtents.remove(itemId);
    }
  }

  void _onStickyHeaderHeight(double height) {
    if ((_stickyHeaderHeight - height).abs() > 0.25) {
      _stickyHeaderHeight = height;
      if (_hasStickyHeaders) _scheduleStickySync();
    }
  }

  @override
  void onItemLayout(Object id, double extent, RenderBox box) {
    final resized = extents[id] != extent;
    super.onItemLayout(id, extent, box);
    _recordMeasurement(id, extent, isHeader: false);
    // An item that changed size moves the headers after it. A scroll alone
    // is synced as it happens, by the scroll listener.
    if (resized && _hasStickyHeaders) _scheduleStickySync();
  }

  /// Works out which section is sticky, which inline header is stuck under
  /// it, how far the next header pushes it, and where every built header is.
  ///
  /// Only the section headers that are built are looked at: between two
  /// headers every item belongs to the same section, so the headers alone
  /// say which section is at the sticky line. With no header built, any
  /// built item says it.
  void _syncStickyHeader() {
    if (!_hasStickyHeaders) return;
    final count = widget.itemCount;
    if (count == 0) {
      _setStickyState(const _StickyHeaderState());
      return;
    }
    final pos = turnPosition;
    if (pos == null || !pos.hasPixels || !pos.hasViewportDimension) return;

    final pixels = pos.pixels;
    final pinY = _stickyTop;
    final sectionOf = widget.sectionId!;

    // The built headers, top to bottom, with where their slot is on screen.
    final headers = <_HeaderSlot>[];
    for (final MapEntry(key: id, value: box)
        in _mountedSectionHeaders.entries) {
      final extent = _sectionHeaderExtents[id];
      if (extent == null ||
          !box.attached ||
          !box.hasSize ||
          isKeptAliveOffscreen(box)) {
        continue;
      }
      final top = laidOutTopOf(box, entryId: id, extent: extent);
      final index = _indexOfId(id, hint: _indexHints[id]);
      if (top == null || index < 0) continue;
      _indexHints[id] = index;
      headers.add((index: index, id: id, slotTop: top - pixels));
    }
    headers.sort((a, b) => a.index.compareTo(b.index));

    // The last header at or above the sticky line is the active section's,
    // and it is stuck; the first one below it is what pushes.
    final above = headers.lastIndexWhere((h) => h.slotTop <= pinY + 0.5);
    final next = above + 1 < headers.length ? headers[above + 1] : null;
    final stuck = above >= 0 ? headers[above] : null;

    final S activeSection;
    if (stuck != null) {
      activeSection = sectionOf(stuck.index);
    } else if (next != null) {
      // Item 0's inline header is below the sticky line (leading slivers, or
      // an overscroll pull-down): nothing sticks.
      if (next.index == 0) {
        _setStickyState(const _StickyHeaderState());
        return;
      }
      activeSection = sectionOf(next.index - 1);
    } else {
      final item = _itemAtStickyLine(pixels: pixels, pinY: pinY);
      if (item == null) return;
      activeSection = sectionOf(item);
    }

    final stickyHeight = _stickyHeaderHeight > 0
        ? _stickyHeaderHeight
        : (stuck == null ? null : _sectionHeaderExtents[stuck.id]) ??
              _meanSectionHeaderExtent;
    final pushOffset = next != null && next.slotTop < pinY + stickyHeight
        ? (next.slotTop - (pinY + stickyHeight)).clamp(-stickyHeight, 0.0)
        : 0.0;

    // The header that was just pushed off the sticky line keeps riding on top
    // of the one that pushed it, until it is out of the viewport.
    final outgoing = stuck != null && stuck.index > 0 && stuck.slotTop > 0
        ? (
            section: sectionOf(stuck.index - 1),
            offset: stuck.slotTop - (pinY + stickyHeight),
          )
        : null;

    _publishHeaderData(
      headers: headers,
      pinY: pinY,
      stuck: stuck,
      pushOffset: pushOffset,
      outgoingOffset: outgoing?.offset,
    );
    _setStickyState(
      _StickyHeaderState<S>(
        section: activeSection,
        stuckHeaderItemId: stuck?.id,
        outgoingSection: outgoing?.section,
      ),
      push: (push: pushOffset, outgoing: outgoing?.offset ?? 0),
    );
  }

  /// The index of the built item nearest the sticky line, or `null` when
  /// none is built.
  ///
  /// A sliver list keeps some items laid out far off screen, such as the
  /// first item of the list the view is centered on, so not any built item
  /// will do: far into the history, the newest message is still built.
  int? _itemAtStickyLine({required double pixels, required double pinY}) {
    int? nearest;
    var distance = double.infinity;
    for (final MapEntry(key: id, value: box) in mountedBoxes.entries) {
      if (!box.attached || isKeptAliveOffscreen(box)) continue;
      final extent = extents[id];
      final top = extent == null
          ? null
          : laidOutTopOf(box, entryId: id, extent: extent);
      final index = _indexOfId(id, hint: _indexHints[id]);
      if (index < 0) continue;
      if (top == null || extent == null) {
        // Where it is is unknown: only good when nothing better is built.
        nearest ??= index;
        continue;
      }
      final slotTop = top - pixels;
      final gap = slotTop > pinY
          ? slotTop - pinY
          : math.max(0, pinY - (slotTop + extent)).toDouble();
      if (gap < distance) {
        distance = gap;
        nearest = index;
      }
    }
    return nearest;
  }

  /// Whether a header has read a value that changes while scrolling
  /// ([TurnSectionHeader.slotOffsetOf], [TurnSectionHeader.pushOffsetOf]).
  /// Until one does, those values are not worked out on every frame.
  var _offsetsRead = false;

  void _onOffsetsRead() {
    if (_offsetsRead) return;
    _offsetsRead = true;
    // The values were not kept up to date: work them out now.
    if (_hasStickyHeaders) _scheduleStickySync();
  }

  /// Tells each built header where it is: the inline ones where their slot is
  /// relative to the sticky line, the sticky copy the same for its section,
  /// and how far it is pushed. Nothing to do until a header reads it.
  void _publishHeaderData({
    required List<_HeaderSlot> headers,
    required double pinY,
    required _HeaderSlot? stuck,
    required double pushOffset,
    required double? outgoingOffset,
  }) {
    if (!_offsetsRead) return;
    for (final h in headers) {
      final inline = _inlineHeaderData[h.id];
      if (inline != null) {
        inline.value = inline.value.copyWith(slotOffset: h.slotTop - pinY);
      }
    }
    _stickyHeaderData.value = _stickyHeaderData.value.copyWith(
      slotOffset: stuck == null
          ? double.negativeInfinity
          : stuck.slotTop - pinY,
      pushOffset: pushOffset,
    );
    if (outgoingOffset != null) {
      _outgoingHeaderData.value = _outgoingHeaderData.value.copyWith(
        pushOffset: outgoingOffset,
      );
    }
  }

  void _initCenter({required bool initial}) {
    _pendingCenterShift = 0;
    _releaseUnlessPinned();

    final count = widget.itemCount;
    if (count == 0) {
      _centerIndex = 0;
      _centerItemId = null;
      _builtWithAbove = false;
      lastUsableBottom = null;
      return;
    }

    final pinnedIndex = _pinnedIndex;
    final initialIndex =
        initial && pinnedIndex < 0 && widget.initialItemId != null
        ? _indexOfId(widget.initialItemId!)
        : -1;

    final openAtTop =
        !widget.initialAtBottom && initialIndex < 0 && pinnedIndex < 0;
    // The center: the item opened on, the top, or the newest item, from
    // which everything older is built upward only as it comes into view.
    var index = initialIndex >= 0 ? initialIndex : (openAtTop ? 0 : count - 1);
    if (pinnedIndex >= 0 && index > pinnedIndex) {
      index = pinnedIndex;
    }
    _centerIndex = index;
    _centerItemId = widget.itemId(index);
    _builtWithAbove = index > 0;

    // An item to open on that is not here yet is waited for.
    _awaitedItemId =
        initial &&
            pinnedIndex < 0 &&
            initialIndex < 0 &&
            widget.initialItemId != null
        ? widget.initialItemId
        : null;

    if (initialIndex >= 0) {
      setAnchor(_openingAnchor(), sync: false);
    } else if (initial && widget.initialAtBottom && pinnedIndex < 0) {
      setAnchor(BottomAnchor(settling: true), sync: false);
    }
  }

  /// An [TurnScrollView.initialItemId] that was not in the list when it
  /// opened: the view opens on it when it arrives, unless the user or the app
  /// scrolled first.
  Object? _awaitedItemId;

  /// Places the view on the item it opens on, at its alignment. Once it is
  /// laid out there, the engine holds it while what is around it settles
  /// (images, link previews), until the user or the app scrolls.
  ItemAnchor _openingAnchor() =>
      ItemAnchor(widget.initialItemId!, widget.initialAlignment.clamp(0, 1));

  /// Opens on the awaited item, which has just arrived at [index]: fresh
  /// lists split on it, as when a view opens on an item.
  void _openOnArrivedItem(int index) {
    _awaitedItemId = null;
    _splitOn(index, _openingAnchor());
  }

  /// Starts fresh item lists split on item [index], for [anchor] to place it:
  /// the offset starts where the item is estimated to be, so the first layout
  /// builds what is around it, and the anchor places it exactly once it is
  /// laid out.
  void _splitOn(int index, ItemAnchor anchor) {
    final pos = turnPosition;
    if (pos != null && pos.hasViewportDimension && pos.hasContentDimensions) {
      pos.correctPixels(
        _estimatedOffsetFor(
          index,
          alignment: anchor.alignment,
          minScrollExtent: pos.minScrollExtent,
          maxScrollExtent: pos.maxScrollExtent,
          viewportDimension: pos.viewportDimension,
          centerIndex: index,
          clamp: false,
        ),
      );
    }
    _resetItemLists();
    _pendingCenterShift = 0;
    _centerIndex = index;
    _centerItemId = widget.itemId(index);
    _builtWithAbove = index > 0;
    setAnchor(anchor, sync: false);
  }

  @override
  void resetAutoScrollState() {
    // Scrolled before the awaited item arrived: it is no longer wanted.
    _awaitedItemId = null;
    super.resetAutoScrollState();
  }

  /// Drops whatever the view was holding on to, except a pin (which belongs to
  /// `pinnedId`, not to the thread).
  void _releaseUnlessPinned() {
    if (anchor is! PinAnchor) setAnchor(const FreeAnchor(), sync: false);
  }

  void _reconcileCenter(TurnScrollView<S> oldWidget) {
    final count = widget.itemCount;
    if (count == 0) {
      clearExtents();
      _clearSectionHeaderExtents();
      _indexHints.clear();
      _initCenter(initial: false);
      return;
    }

    if (oldWidget.itemCount == 0 && count > 0) {
      _initCenter(initial: widget.pinnedId == null);
      return;
    }

    if (_awaitedItemId case final awaited?) {
      final index = _indexOfId(awaited);
      if (index >= 0) {
        _openOnArrivedItem(index);
        return;
      }
    }

    final prevId = _centerItemId;
    var nextCenter = -1;
    if (prevId != null) {
      nextCenter = _indexOfId(prevId, hint: _centerIndex);
    }
    if (nextCenter < 0) {
      final sameThread = _hasAnyKnownItem();
      if (!sameThread) {
        clearExtents();
        _clearSectionHeaderExtents();
        _indexHints.clear();
        _initCenter(initial: widget.pinnedId == null);
        return;
      }
      nextCenter = (_centerWithout() ?? _centerIndex).clamp(0, count - 1);
    }

    final delta = nextCenter - _centerIndex;
    if (delta != 0 && _indexHints.isNotEmpty) {
      _indexHints.updateAll((_, v) => v + delta);
    }

    _centerIndex = nextCenter;
    _centerItemId = widget.itemId(nextCenter);
  }

  /// Where the center is once its item is gone: still between the rows it
  /// was between, so every built row stays in the list it is in.
  int? _centerWithout() {
    final built = [
      for (final entry in _indexHints.entries)
        if (mountedBoxes.containsKey(entry.key)) entry,
    ]..sort((a, b) => a.value.compareTo(b.value));
    for (final MapEntry(key: id, value: was) in built) {
      if (was < _centerIndex) continue;
      final index = _indexOfId(id, hint: was);
      if (index >= 0) return index;
    }
    for (final MapEntry(key: id, value: was) in built.reversed) {
      if (was > _centerIndex) continue;
      final index = _indexOfId(id, hint: was);
      if (index >= 0) return index + 1;
    }
    return null;
  }

  bool _hasAnyKnownItem() {
    if (extents.isEmpty) return false;
    final count = widget.itemCount;
    for (var i = count - 1; i >= 0; i--) {
      if (extents.containsKey(widget.itemId(i))) return true;
    }
    return false;
  }

  int _indexOfId(Object id, {int? hint}) => indexOfItemId(
    count: widget.itemCount,
    itemId: widget.itemId,
    id: id,
    hint: hint,
  );

  /// Maps a delegate child key back to the current global item index, for
  /// `findChildIndexCallback`.
  int? _indexOfKey(Key key) {
    if (key is! ValueKey<Object>) return null;
    final id = key.value;
    final index = _indexOfId(id, hint: _indexHints[id]);
    return index < 0 ? null : index;
  }

  /// Returns the rendered total scroll extent of `widget.leadingSlivers`
  /// between `_topKey` and the `above` sliver, falling back to the last
  /// measured value when slivers are not yet attached/laid out.
  double _leadingSliversExtent() {
    if (widget.leadingSlivers.isEmpty) {
      _lastLeadingExtent = 0;
      return 0;
    }
    final topSliver = _topKey.currentContext?.findRenderObject();
    final belowSliver = _belowKey.currentContext?.findRenderObject();
    if (topSliver is RenderSliver &&
        belowSliver is RenderSliver &&
        topSliver.attached &&
        belowSliver.attached) {
      final parent = belowSliver.parent;
      if (parent is RenderViewport && identical(topSliver.parent, parent)) {
        final aboveSliver = parent.childBefore(belowSliver);
        var extent = 0.0;
        var allLaidOut = true;
        var current = parent.childAfter(topSliver);
        while (current != null && !identical(current, aboveSliver)) {
          final geom = current.geometry;
          if (geom == null) {
            allLaidOut = false;
            break;
          }
          extent += geom.scrollExtent;
          current = parent.childAfter(current);
        }
        if (allLaidOut) {
          _lastLeadingExtent = extent;
          return extent;
        }
      }
    }
    return _lastLeadingExtent;
  }

  /// Reads `_belowKey`'s exact pre-switch scroll offset from `RenderViewport`
  /// (`topSpacer + sum(leadingSlivers.scrollExtent)`) before flipping
  /// `Viewport.center` from `_topKey` to `_belowKey`.
  double _preSwitchBelowOffset(double fallbackTopSpacer) {
    final belowSliver = _belowKey.currentContext?.findRenderObject();
    if (belowSliver is RenderSliver &&
        belowSliver.attached &&
        belowSliver.geometry != null) {
      final parent = belowSliver.parent;
      if (parent is RenderViewport) {
        final offset = parent.scrollOffsetOf(belowSliver, 0);
        if (offset.isFinite) {
          final topSliver = _topKey.currentContext?.findRenderObject();
          final topExtent =
              (topSliver is RenderSliver
                  ? topSliver.geometry?.scrollExtent
                  : null) ??
              fallbackTopSpacer;
          _lastLeadingExtent = math.max(0, offset - topExtent);
          return offset;
        }
      }
    }
    return fallbackTopSpacer + _leadingSliversExtent();
  }

  double _estimatedOffsetFor(
    int index, {
    required double alignment,
    required double minScrollExtent,
    required double maxScrollExtent,
    required double viewportDimension,
    int? centerIndex,
    bool clamp = true,
  }) {
    final coord = _estimatedTopOf(index, centerIndex: centerIndex);
    final estHeight = _extents.itemExtentAt(index);
    final topInset = effectiveTop + extraTopObstruction;
    final usable = math.max<double>(
      0,
      viewportDimension - topInset - effectiveBottom,
    );
    final raw =
        coord -
        topInset -
        TurnScrollEngineMixin.alignmentInset(
          alignment,
          usable: usable,
          extent: estHeight,
        );
    return clamp ? raw.clamp(minScrollExtent, maxScrollExtent) : raw;
  }

  @override
  double takePendingCenterShift() {
    final shift = _pendingCenterShift;
    _pendingCenterShift = 0;
    return shift;
  }

  bool _sliverListReachedEnd(GlobalKey listKey, int childCount) {
    if (childCount <= 0) return true;
    final list = listKey.currentContext?.findRenderObject();
    if (list is! RenderSliverList) return false;
    final last = list.lastChild;
    return last != null && list.indexOf(last) == childCount - 1;
  }

  int get _pinnedIndex =>
      widget.pinnedId == null ? -1 : _indexOfId(widget.pinnedId!);

  /// The center index, within the items.
  int get _safeCenterIndex {
    final count = widget.itemCount;
    return count == 0 ? 0 : _centerIndex.clamp(0, count - 1);
  }

  /// Where item [index]'s top is estimated to be, in scroll offset, with the
  /// list split at [centerIndex] (by default the current one): exact for
  /// what has been measured, the mean for the rest.
  double _estimatedTopOf(int index, {int? centerIndex}) {
    final split = centerIndex ?? _safeCenterIndex;
    final estimate = _extents;
    return (split == 0 ? _topSpacer + _leadingSliversExtent() : 0.0) +
        (index >= split
            ? estimate.rangeExtent(split, index)
            : -estimate.rangeExtent(index, split)) +
        estimate.headerExtraAt(index);
  }

  @override
  ({double top, double extent})? estimatedItem(Object id) {
    final index = _indexOfId(id, hint: _indexHints[id]);
    return index < 0
        ? null
        : (top: _estimatedTopOf(index), extent: _extents.itemExtentAt(index));
  }

  @override
  bool hasExactBottomExtent() {
    final count = widget.itemCount;
    if (count == 0) return true;
    final lastId = widget.itemId(count - 1);
    final lastBox = mountedBoxes[lastId];
    if (lastBox == null ||
        !lastBox.attached ||
        !lastBox.hasSize ||
        isKeptAliveOffscreen(lastBox)) {
      return false;
    }
    return _sliverListReachedEnd(_belowListKey, count - _safeCenterIndex);
  }

  /// The offset of the bottom as estimated from what has been measured.
  double _estimatedBottomOffset(TurnScrollPosition pos) {
    final count = widget.itemCount;
    if (count == 0) return pos.minScrollExtent;
    final pinnedIndex = _pinnedIndex;
    final centerIndex = _safeCenterIndex;
    final estimate = _extents;

    // The last item has no gap below it; the tail sliver follows it.
    var total =
        (centerIndex == 0 ? _topSpacer + _leadingSliversExtent() : 0.0) +
        estimate.rangeExtent(centerIndex, count) -
        widget.itemSpacing +
        _tailSliverExtent;
    if (pinnedIndex >= 0) {
      final anchorTop = _estimatedTopOf(pinnedIndex, centerIndex: centerIndex);
      final usable = math.max<double>(
        0,
        pos.viewportDimension - effectiveTop - effectiveBottom,
      );
      final minTurn = RenderSliverTurnStage.computeMinExtent(
        usableExtent: usable,
        anchorExtent: estimate.itemExtentAt(pinnedIndex),
        anchorConfig: widget.anchorConfig,
      );
      total = math.max(total, anchorTop + minTurn);
    }

    total += _bottomSpacer;
    return math.max(pos.minScrollExtent, total - pos.viewportDimension);
  }

  /// The tail sliver's extent as last laid out (it follows the list inside
  /// the reserve), or `0` without one.
  double get _tailSliverExtent {
    if (widget.tailSliver == null) return 0;
    final reserve = _belowKey.currentContext?.findRenderObject();
    if (reserve is! RenderSliverTurnStage) return 0;
    final tail = reserve.lastChild;
    if (tail == null || identical(tail, reserve.firstChild)) return 0;
    return tail.geometry?.scrollExtent ?? 0;
  }

  /// Swaps in fresh item lists so the next layout starts at the new center
  /// instead of walking from the old children. Call inside `setState`.
  void _resetItemLists() {
    _listGeneration++;
    _belowListKey = GlobalKey(debugLabel: 'TurnScrollView.belowList');
    // The offset is corrected without telling the scroll listener.
    if (_hasStickyHeaders) _scheduleStickySync();
  }

  /// Index the bottom is laid out from on a teleport: the newest item.
  int _tailCenterIndex() => widget.itemCount - 1;

  /// Jumps to the bottom, teleporting when the last item isn't laid out.
  ///
  /// Cost is O(viewport) layout however far away the bottom is.
  Future<bool> _jumpToBottom(TurnScrollPosition pos, int epoch) async {
    double landing() => pos.maxScrollExtent;
    // Near the bottom, jump: the lists lay out only what is in between. Far
    // from it, a jump would lay out everything in between, however exactly
    // the bottom is known: lay out fresh lists from the bottom instead.
    final travel = pos.maxScrollExtent - pos.pixels;
    if (hasExactBottomExtent() && !_isLongFlight(pos, travel)) {
      programmaticJumpTo(pos, landing());
      return true;
    }
    final nextCenter = _tailCenterIndex();
    // Lay the fresh lists out from the new center's top edge; the initial
    // bottom passes then settle on the exact maxScrollExtent.
    pos.correctPixels(0);
    setState(() {
      _resetItemLists();
      _centerIndex = nextCenter;
      _centerItemId = widget.itemId(nextCenter);
      _builtWithAbove = nextCenter > 0;
      _pendingCenterShift = 0;
      setAnchor(BottomAnchor(settling: true), sync: false);
    });
    syncAutoScrolling();
    await nextFrame();
    if (!mounted || epoch != navEpoch || !pos.hasContentDimensions) {
      return false;
    }
    programmaticJumpTo(pos, landing());
    return mounted && epoch == navEpoch;
  }

  /// Jumps to [itemId] at [alignment], teleporting when it isn't laid out.
  ///
  /// Cost is O(viewport) layout plus an O(log n) estimate over cached
  /// extents, however far away the item is.
  Future<bool> _jumpToItem(
    TurnScrollPosition pos,
    int epoch,
    Object itemId,
    int targetIndex,
    double alignment,
  ) async {
    double clamped(double offset) =>
        offset.clamp(pos.minScrollExtent, pos.maxScrollExtent);
    final exact = exactOffsetFor(
      itemId,
      alignment: alignment,
      minScrollExtent: pos.minScrollExtent,
      maxScrollExtent: pos.maxScrollExtent,
      viewportDimension: pos.viewportDimension,
    );
    if (exact != null) {
      programmaticJumpTo(pos, clamped(exact));
      return true;
    }

    // The lists split on the item: its anchor places it exactly in the
    // layout that lays it out, and then holds it.
    setState(() => _splitOn(targetIndex, ItemAnchor(itemId, alignment)));
    await nextFrame();
    if (!mounted || epoch != navEpoch || !pos.hasContentDimensions) {
      return false;
    }
    syncAutoScrolling();
    return true;
  }

  /// Teleports to where a long flight's animated stretch starts: fresh lists
  /// split on item [index], shown at [alignment].
  ///
  /// The lists split on that item, not on the flight's target, so the first
  /// frame lays out only what is on screen there, however far the flight
  /// then animates: a split anywhere else would lay out everything between
  /// the split and the screen in that one frame.
  Future<bool> _teleportToFlightStart(
    TurnScrollPosition pos,
    int epoch,
    int index,
    double alignment,
  ) async {
    final start = ItemAnchor(
      widget.itemId(index),
      alignment,
      startsFlight: true,
    );
    setState(() => _splitOn(index, start));
    await nextFrame();
    if (!mounted || epoch != navEpoch || !pos.hasContentDimensions) {
      return false;
    }
    // The start was shown: the flight takes it from there, aiming at its
    // target as it is measured by then.
    if (identical(anchor, start)) setAnchor(const FreeAnchor());
    syncAutoScrolling();
    return true;
  }

  /// How far a flight may visibly travel: see
  /// [TurnScrollView.maxAnimatedViewports].
  double _maxAnimated(TurnScrollPosition pos) =>
      pos.viewportDimension * widget.maxAnimatedViewports;

  /// The item a long flight of [travel] toward item [index] teleports to:
  /// about as far from [index] as a flight may visibly travel, on the side
  /// the flight comes from, so the rest still reads as motion.
  ///
  /// Teleporting (recentering with fresh lists) is what keeps a 3,000-item
  /// flight from laying out all 3,000 items.
  int _flightStartIndex(TurnScrollPosition pos, int index, double travel) {
    final distance = _maxAnimated(pos);
    final extents = _extents;
    var start = index;
    var covered = 0.0;
    if (travel > 0) {
      // Coming down from older items.
      while (start > 0 && covered < distance) {
        start--;
        covered += extents.rangeExtent(start, start + 1);
      }
    } else {
      // Coming up from newer items.
      final last = widget.itemCount - 1;
      while (start < last && covered < distance) {
        covered += extents.rangeExtent(start, start + 1);
        start++;
      }
    }
    return start;
  }

  bool _isLongFlight(TurnScrollPosition pos, double travel) =>
      travel.abs() > _maxAnimated(pos);

  @override
  Future<bool> scrollToBottom({required bool animate, Motion? motion}) async {
    final pos = turnPosition;
    if (pos == null || !pos.hasContentDimensions) return false;
    if (widget.itemCount == 0) return false;

    resetAutoScrollState();
    final epoch = navEpoch;

    final shouldAnimate = animate && !MediaQuery.disableAnimationsOf(context);
    final flightMotion = motion ?? resolvedMotion;

    if (!shouldAnimate) return _jumpToBottom(pos, epoch);

    final travel = pos.maxScrollExtent - pos.pixels;
    // Far away, teleport next to the bottom first, whatever is known about
    // it: a flight would lay out everything it passes.
    if (_isLongFlight(pos, travel)) {
      beginNavigation(epoch);
      // The newest item at the bottom of the screen is where the bottom is.
      final landed = await _teleportToFlightStart(
        pos,
        epoch,
        _flightStartIndex(pos, widget.itemCount - 1, travel),
        1,
      );
      if (!landed) {
        endNavigation(epoch);
        return false;
      }
    }

    // A view that follows the bottom flies after it: the bottom it lands on is
    // wherever the content has grown to by then.
    if (widget.followBottom) {
      final bottom = BottomAnchor(settling: false);
      setAnchor(bottom);
      final future = followBottomFlight(
        pos,
        bottom,
        motion: flightMotion,
        estimate: () => _estimatedBottomOffset(pos),
      );
      endNavigation(epoch);
      syncAutoScrolling();
      final arrived = await future;
      return arrived && mounted && identical(anchor, bottom);
    }

    // Freeze where the content ends, not the offset: the bottom inset may
    // still be growing (a keyboard opening) and must count when it lands. A
    // frozen end also keeps a streaming reply from being chased.
    double? frozenContentEnd;
    if (hasExactBottomExtent()) {
      frozenContentEnd = contentEndOf(pos);
    }

    bottomFlightEpoch = epoch;
    final future = pos.animateToTarget(
      motion: flightMotion,
      vsync: this,
      resolveTarget: () {
        if (!mounted || epoch != navEpoch || !pos.hasContentDimensions) {
          return null;
        }
        if (frozenContentEnd == null && hasExactBottomExtent()) {
          frozenContentEnd = contentEndOf(pos);
        }
        if (frozenContentEnd case final end?) {
          return bottomOffsetFor(pos, end);
        }
        return _estimatedBottomOffset(pos);
      },
    );
    endNavigation(epoch);
    if (!pos.isTrackingTarget) {
      syncAutoScrolling();
    }
    final arrived = await future;
    return arrived && mounted && epoch == navEpoch;
  }

  @override
  Future<bool> scrollTo(
    Object itemId, {
    required double alignment,
    required bool animate,
    Motion? motion,
  }) async {
    final pos = turnPosition;
    if (pos == null || !pos.hasContentDimensions) return false;
    final targetIndex = _indexOfId(itemId);
    if (targetIndex < 0) return false;

    resetAutoScrollState();
    navigationTarget = itemId;
    final epoch = navEpoch;

    final shouldAnimate = animate && !MediaQuery.disableAnimationsOf(context);
    final flightMotion = motion ?? resolvedMotion;
    final clampedAlignment = alignment.clamp(0.0, 1.0);

    double? exact(Object id) => exactOffsetFor(
      id,
      alignment: clampedAlignment,
      minScrollExtent: pos.minScrollExtent,
      maxScrollExtent: pos.maxScrollExtent,
      viewportDimension: pos.viewportDimension,
    );

    double estimated(int index) {
      final ex = exact(itemId);
      if (ex != null) return ex;
      return _estimatedOffsetFor(
        index,
        alignment: clampedAlignment,
        minScrollExtent: pos.minScrollExtent,
        maxScrollExtent: pos.maxScrollExtent,
        viewportDimension: pos.viewportDimension,
      );
    }

    if (!shouldAnimate) {
      return _jumpToItem(pos, epoch, itemId, targetIndex, clampedAlignment);
    }

    if (exact(itemId) == null) {
      final travel =
          _estimatedOffsetFor(
            targetIndex,
            alignment: clampedAlignment,
            minScrollExtent: pos.minScrollExtent,
            maxScrollExtent: pos.maxScrollExtent,
            viewportDimension: pos.viewportDimension,
            clamp: false,
          ) -
          pos.pixels;
      if (_isLongFlight(pos, travel)) {
        beginNavigation(epoch);
        final landed = await _teleportToFlightStart(
          pos,
          epoch,
          _flightStartIndex(pos, targetIndex, travel),
          clampedAlignment,
        );
        if (!landed) {
          endNavigation(epoch);
          return false;
        }
      }
    }

    final future = pos.animateToTarget(
      motion: flightMotion,
      vsync: this,
      resolveTarget: () {
        if (!mounted || epoch != navEpoch || !pos.hasContentDimensions) {
          return null;
        }
        final currentIndex = _indexOfId(itemId, hint: targetIndex);
        if (currentIndex < 0) return null;
        return estimated(currentIndex);
      },
    );
    endNavigation(epoch);
    if (!pos.isTrackingTarget) {
      syncAutoScrolling();
    }
    final arrived = await future;
    return arrived && mounted && epoch == navEpoch;
  }

  Widget _buildInlineHeader(BuildContext context, int index, Object itemId) {
    final section = widget.sectionId!(index);
    // Always the same wrapper, sticky or not, so toggling the sticky overlay
    // never changes the shape of the tree.
    return TurnItemExtentObserver(
      itemId: itemId,
      onLayout: _onSectionHeaderLayout,
      onDetach: _onSectionHeaderDetach,
      child: _InlineSectionHeader<S>(
        sticky: _stickyState,
        itemId: itemId,
        registry: _inlineHeaderData,
        stickyEnabled: _hasStickyHeaders,
        onOffsetsRead: _onOffsetsRead,
        builder: (context, {required isStuck}) {
          final whileStuck = widget.stuckSectionHeaderBuilder;
          if (whileStuck != null) {
            return isStuck
                ? whileStuck(context, section)
                : widget.sectionHeaderBuilder!(context, section);
          }
          // The sticky copy stands in for a stuck inline header: hide it,
          // keeping its space and its state.
          return Visibility.maintain(
            visible: !isStuck,
            child: widget.sectionHeaderBuilder!(context, section),
          );
        },
      ),
    );
  }

  // Every item gets the same wrapper shape (key -> Padding -> [Column] ->
  // keyed item), whether or not it starts a section or sits next to a gap, so
  // an item's element (and `State`) survives gaining or losing a header, a
  // neighbour or a trailing gap.
  static const _itemSlotKey = ValueKey('TurnScrollView.item');
  static const _headerSlotKey = ValueKey('TurnScrollView.header');
  static const _headerGapKey = ValueKey('TurnScrollView.headerGap');

  Widget _buildObservedItem(
    BuildContext context,
    int index, {
    required double bottomGap,
  }) {
    final id = widget.itemId(index);
    _indexHints[id] = index;
    Widget child = TurnScrollItem(
      id: id,
      child: widget.itemBuilder(context, index),
    );
    if (widget._isSectioned) {
      final hasHeader = _isSectionStart(index);
      child = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasHeader)
            KeyedSubtree(
              key: _headerSlotKey,
              child: _buildInlineHeader(context, index, id),
            ),
          if (hasHeader && widget.sectionHeaderSpacing > 0)
            SizedBox(
              key: _headerGapKey,
              height: widget.sectionHeaderSpacing,
            ),
          KeyedSubtree(key: _itemSlotKey, child: child),
        ],
      );
    }
    return KeyedSubtree(
      key: ValueKey(id),
      // The entry, header and gap included: where the item sits in it.
      child: TurnItemExtentObserver(
        itemId: id,
        onLayout: onEntryLayout,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomGap),
          child: child,
        ),
      ),
    );
  }

  (List<Widget> slivers, Key? center) _buildSlivers() {
    final horizontal = EdgeInsets.only(
      left: effectiveLeft,
      right: effectiveRight,
    );
    final count = widget.itemCount;
    final pinnedIndex = _pinnedIndex;
    final centerIndex = _safeCenterIndex;
    final aboveCount = centerIndex;
    final belowCount = count - centerIndex;

    final spacing = widget.itemSpacing;
    final topSpacer = _topSpacer;
    final bottomSpacer = _bottomSpacer;
    final hasAbove = aboveCount > 0;
    if (!_builtWithAbove && hasAbove) {
      _pendingCenterShift -= _preSwitchBelowOffset(topSpacer);
    } else if (_builtWithAbove && !hasAbove) {
      _pendingCenterShift += topSpacer + _leadingSliversExtent();
    }
    _builtWithAbove = hasAbove;

    final leading = hasAbove
        ? widget.leadingSlivers.reversed
        : widget.leadingSlivers;

    final slivers = <Widget>[
      SliverToBoxAdapter(
        key: _topKey,
        child: SizedBox(height: topSpacer),
      ),

      ...leading,

      SliverPadding(
        key: ValueKey(('TurnScrollView.above', _listGeneration)),
        padding: horizontal,
        sliver: SeekingSliverList(
          delegate: TurnChildDelegate(
            // Local reverse indices `[from, to)` are the global indices
            // `[centerIndex - to, centerIndex - from)`.
            unbuiltExtent: (from, to) =>
                _extents.rangeExtent(centerIndex - to, centerIndex - from),
            findChildIndexCallback: (key) {
              final index = _indexOfKey(key);
              if (index == null) return null;
              final reverse = centerIndex - 1 - index;
              return reverse >= 0 && reverse < aboveCount ? reverse : null;
            },
            (context, reverseIndex) {
              final index = centerIndex - 1 - reverseIndex;
              return _buildObservedItem(
                context,
                index,
                bottomGap: spacing,
              );
            },
            childCount: aboveCount,
          ),
        ),
      ),

      // Always the whole forward list, pinned or not, so pinning and unpinning
      // never move an item to another sliver (which would remount it). The
      // reserve after the list is what a pinned turn rests in.
      SliverTurnReserve(
        key: _belowKey,
        anchorId: pinnedIndex >= 0 ? widget.pinnedId : null,
        anchorOf: anchorIn,
        anchorConfig: widget.anchorConfig,
        children: [
          SliverPadding(
            padding: horizontal,
            sliver: SeekingSliverList(
              key: _belowListKey,
              delegate: TurnChildDelegate(
                // The last item of the list has no gap below it.
                unbuiltExtent: (from, to) =>
                    _extents.rangeExtent(centerIndex + from, centerIndex + to) -
                    (to >= belowCount ? spacing : 0),
                findChildIndexCallback: (key) {
                  final index = _indexOfKey(key);
                  if (index == null) return null;
                  final local = index - centerIndex;
                  return local >= 0 && local < belowCount ? local : null;
                },
                (context, localIndex) {
                  final index = centerIndex + localIndex;
                  return _buildObservedItem(
                    context,
                    index,
                    bottomGap: index < count - 1 ? spacing : 0,
                  );
                },
                childCount: belowCount,
              ),
            ),
          ),
          if (widget.tailSliver != null)
            SliverPadding(
              padding: horizontal,
              sliver: widget.tailSliver,
            ),
        ],
      ),

      if (bottomSpacer > 0)
        SliverToBoxAdapter(child: SizedBox(height: bottomSpacer)),
    ];

    return (slivers, hasAbove ? _belowKey : _topKey);
  }

  @override
  Widget build(BuildContext context) {
    resolveClearances(
      context,
      applyTopPadding: widget.applyTopPadding,
      applyBottomPadding: widget.applyBottomPadding,
    );
    final (slivers, center) = _buildSlivers();

    Widget scrollView = CustomScrollView(
      controller: turnController,
      center: center,
      physics: widget.physics,
      scrollCacheExtent: widget.scrollCacheExtent,
      clipBehavior: widget.clipBehavior,
      keyboardDismissBehavior: widget.keyboardDismissBehavior,
      dragStartBehavior: widget.dragStartBehavior,
      slivers: slivers,
    );

    // The Stack is part of every sectioned view, sticky or not, so toggling
    // [TurnScrollView.stickySectionHeaders] never remounts the scroll view.
    if (widget._isSectioned) {
      scrollView = Stack(
        fit: StackFit.passthrough,
        children: [
          scrollView,
          if (_hasStickyHeaders)
            Positioned(
              top: _stickyTop,
              left: effectiveLeft,
              right: effectiveRight,
              child: IgnorePointer(
                ignoring: widget.stickyHeaderIgnoresPointer,
                child: ValueListenableBuilder<_StickyHeaderState<S>>(
                  valueListenable: _stickyState,
                  builder: (context, sticky, _) {
                    final section = sticky.section;
                    if (section == null) return const SizedBox.shrink();
                    // Pushed up, the sticky header slides out at the edge of
                    // the viewport like the content does, not at its own top.
                    final outgoing = sticky.outgoingSection;
                    return ClipRect(
                      clipper: _ViewportClipper(
                        left: effectiveLeft,
                        top: _stickyTop,
                        right: effectiveRight,
                      ),
                      child: Stack(
                        // The header gets the overlay's full width, as when
                        // it was the only child.
                        fit: StackFit.passthrough,
                        clipBehavior: Clip.none,
                        children: [
                          _Pushed(
                            push: _stickyPush,
                            outgoing: false,
                            child: _StickyHeightObserver(
                              onHeight: _onStickyHeaderHeight,
                              child: TurnSectionHeaderScope(
                                onOffsetsRead: _onOffsetsRead,
                                data: _stickyHeaderData,
                                child: Builder(
                                  builder: (context) =>
                                      widget.sectionHeaderBuilder!(
                                        context,
                                        section,
                                      ),
                                ),
                              ),
                            ),
                          ),
                          if (outgoing != null)
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              child: _Pushed(
                                push: _stickyPush,
                                outgoing: true,
                                child: TurnSectionHeaderScope(
                                  onOffsetsRead: _onOffsetsRead,
                                  data: _outgoingHeaderData,
                                  child: Builder(
                                    builder: (context) =>
                                        widget.sectionHeaderBuilder!(
                                          context,
                                          outgoing,
                                        ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            )
          else
            const SizedBox.shrink(),
        ],
      );
    }

    return TurnScrollScope(
      // The space reserved below a pinned turn counts the sticky overlay
      // above it, like the pin's resting place does.
      topClearance: effectiveTop + extraTopObstruction,
      bottomClearance: effectiveBottom,
      onItemLayout: onItemLayout,
      onEntryLayout: onEntryLayout,
      onItemDetach: onItemDetach,
      onTurnStageAttach: onTurnStageAttach,
      onTurnStageDetach: onTurnStageDetach,
      child: wrapWithTurnNotification(scrollView),
    );
  }
}

/// Builds an inline section header below a [TurnSectionHeader] with its
/// data. The header itself rebuilds only when it starts or stops being stuck;
/// the scope below updates on every scroll frame for the widgets that read a
/// changing value.
class _InlineSectionHeader<S extends Object> extends StatefulWidget {
  const _InlineSectionHeader({
    required this.sticky,
    required this.itemId,
    required this.registry,
    required this.stickyEnabled,
    required this.onOffsetsRead,
    required this.builder,
  });

  final ValueListenable<_StickyHeaderState<S>> sticky;
  final Object itemId;

  /// Where the view finds this header's data to update it.
  final Map<Object, ValueNotifier<TurnSectionHeaderData>> registry;
  final bool stickyEnabled;
  final VoidCallback onOffsetsRead;
  final Widget Function(BuildContext context, {required bool isStuck}) builder;

  @override
  State<_InlineSectionHeader<S>> createState() =>
      _InlineSectionHeaderState<S>();
}

class _InlineSectionHeaderState<S extends Object>
    extends State<_InlineSectionHeader<S>> {
  late final _data = ValueNotifier(
    TurnSectionHeaderData(isStuck: _computeStuck()),
  );

  /// The header as last built, kept so a scroll frame does not rebuild it.
  late Widget _child;

  bool _computeStuck() =>
      widget.stickyEnabled &&
      widget.sticky.value.stuckHeaderItemId == widget.itemId;

  @override
  void initState() {
    super.initState();
    widget.sticky.addListener(_onSticky);
    widget.registry[widget.itemId] = _data;
    _child = _buildChild();
  }

  @override
  void didUpdateWidget(_InlineSectionHeader<S> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sticky != widget.sticky) {
      oldWidget.sticky.removeListener(_onSticky);
      widget.sticky.addListener(_onSticky);
    }
    if (oldWidget.itemId != widget.itemId ||
        !identical(oldWidget.registry, widget.registry)) {
      _unregister(oldWidget);
      widget.registry[widget.itemId] = _data;
    }
    _data.value = _data.value.copyWith(
      isStuck: _computeStuck(),
      slotOffset: widget.stickyEnabled ? null : 0,
    );
    _child = _buildChild();
  }

  @override
  void dispose() {
    widget.sticky.removeListener(_onSticky);
    _unregister(widget);
    _data.dispose();
    super.dispose();
  }

  void _unregister(_InlineSectionHeader<S> of) {
    if (identical(of.registry[of.itemId], _data)) {
      of.registry.remove(of.itemId);
    }
  }

  void _onSticky() {
    final stuck = _computeStuck();
    if (stuck == _data.value.isStuck) return;
    _data.value = _data.value.copyWith(isStuck: stuck);
    setState(() => _child = _buildChild());
  }

  Widget _buildChild() {
    final isStuck = _data.value.isStuck;
    return Builder(
      builder: (context) => widget.builder(context, isStuck: isStuck),
    );
  }

  @override
  Widget build(BuildContext context) => TurnSectionHeaderScope(
    data: _data,
    onOffsetsRead: widget.onOffsetsRead,
    child: _child,
  );
}

/// Moves [child] by how far [push] says the sticky header (or, when
/// [outgoing], the outgoing one) is pushed, without building it again.
class _Pushed extends StatelessWidget {
  const _Pushed({
    required this.push,
    required this.outgoing,
    required this.child,
  });

  final ValueListenable<_StickyPush> push;
  final bool outgoing;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<_StickyPush>(
    valueListenable: push,
    builder: (context, push, child) => Transform.translate(
      offset: Offset(0, outgoing ? push.outgoing : push.push),
      child: child,
    ),
    child: child,
  );
}

class _StickyHeightObserver extends SingleChildRenderObjectWidget {
  const _StickyHeightObserver({
    required this.onHeight,
    required super.child,
  });

  final ValueChanged<double> onHeight;

  @override
  _RenderStickyHeightObserver createRenderObject(BuildContext context) =>
      _RenderStickyHeightObserver(onHeight: onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderStickyHeightObserver renderObject,
  ) {
    renderObject.onHeight = onHeight;
  }
}

class _RenderStickyHeightObserver extends RenderProxyBox {
  _RenderStickyHeightObserver({required this.onHeight});

  ValueChanged<double> onHeight;

  @override
  void performLayout() {
    super.performLayout();
    onHeight(size.height);
  }
}

/// Clips the sticky overlay to the viewport around it: the overlay sits
/// [left], [top] and [right] in from the viewport's edges.
class _ViewportClipper extends CustomClipper<Rect> {
  const _ViewportClipper({
    required this.left,
    required this.top,
    required this.right,
  });

  final double left;
  final double top;
  final double right;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    -left,
    -top,
    size.width + right,
    // Nothing pushes the overlay down: leave room below it for a shadow.
    size.height * 2,
  );

  @override
  bool shouldReclip(_ViewportClipper oldClipper) =>
      oldClipper.left != left ||
      oldClipper.top != top ||
      oldClipper.right != right;
}
