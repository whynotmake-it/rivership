import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';
import 'package:turns/src/scroll/turn_child_delegate.dart';
import 'package:turns/src/scroll/turn_extent_estimator.dart';
import 'package:turns/src/scroll/turn_scroll_controller.dart';
import 'package:turns/src/scroll/turn_scroll_engine.dart';
import 'package:turns/src/scroll/turn_section_header.dart';
import 'package:turns/src/scroll/turn_sliver.dart';

/// Signature for building a section header in [TurnScrollView.sectioned].
///
/// The same builder builds a section's inline header, which scrolls with the
/// timeline, and, when [TurnScrollView.stickySectionHeaders] is `true`, its
/// sticky copy held at the top. Most headers look the same in both roles.
/// To adapt, read the role and position from [context] with
/// [TurnSectionHeader]: [TurnSectionHeader.isStickyOf] for a shadowed pill
/// only while sticky, say, or [TurnSectionHeader.slotOffsetOf] to blend
/// between looks while scrolling.
typedef TurnSectionHeaderBuilder<S> =
    Widget Function(BuildContext context, S section);

/// A first-principles, turn-anchored bidirectional scroll view built for AI
/// chat transcripts, streaming timelines, and messaging feeds.
///
/// Backed by a two-sliver `Viewport(center:)` for O(1) open at bottom or any
/// [initialItemId], `0.0px`-shift prepend pagination with preserved widget
/// `State`, and turn pinning that reserves blank trailing space instead of
/// moving items between slivers.
///
/// Use the unnamed constructor for flat chronological lists, or
/// [TurnScrollView.sectioned] for typed section headers (e.g. date dividers)
/// with optional scroll-synced sticky push-up headers.
///
/// For arbitrary Flutter sliver compositions (`SliverAppBar`,
/// `SliverMainAxisGroup`, `SliverPersistentHeader`), see
/// `CustomTurnScrollView`.
class TurnScrollView<S extends Object> extends StatefulWidget {
  /// Creates a turn-anchored chronological list with O(1) initial positioning
  /// (at bottom or [initialItemId]) and `0.0px`-shift prepend pagination.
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
    this.holdReadingPosition = true,
    this.clipBehavior = Clip.hardEdge,
    this.keyboardDismissBehavior,
    this.dragStartBehavior = DragStartBehavior.start,
  }) : assert(itemCount >= 0, 'itemCount must be non-negative'),
       assert(itemSpacing >= 0, 'itemSpacing must be non-negative'),
       sectionId = null,
       sectionHeaderBuilder = null,
       stuckSectionHeaderBuilder = null,
       stickySectionHeaders = false,
       stickyHeaderIgnoresPointer = true,
       stickyHeaderTopOffset = null,
       stickyHeaderClearsContent = true,
       sectionHeaderSpacing = 0;

  /// Creates a turn-anchored chronological list grouped into typed sections of
  /// type [S].
  ///
  /// Inline headers render above each section boundary
  /// (`i == 0 || sectionId(i) != sectionId(i - 1)`) outside [TurnScrollItem] so
  /// [TurnScrollController.scrollTo] lands cleanly below the header.
  ///
  /// When [stickySectionHeaders] is `true`, a scroll-synced header overlay pins
  /// at top clearance (or [stickyHeaderTopOffset]), derives the active section
  /// from the top visible item (preserving O(1) open at any [initialItemId]),
  /// smoothly pushes up as the next section's inline header approaches. The
  /// inline header of that section is stuck meanwhile: it is hidden (keeping
  /// its space) so the header never shows twice, or shows what
  /// [stuckSectionHeaderBuilder] builds.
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
    this.holdReadingPosition = true,
    this.clipBehavior = Clip.hardEdge,
    this.keyboardDismissBehavior,
    this.dragStartBehavior = DragStartBehavior.start,
  }) : assert(itemCount >= 0, 'itemCount must be non-negative'),
       assert(itemSpacing >= 0, 'itemSpacing must be non-negative'),
       assert(
         sectionHeaderSpacing >= 0,
         'sectionHeaderSpacing must be non-negative',
       );

  /// Total number of items in chronological order (oldest first).
  final int itemCount;

  /// Stable, cheap identity for the item at `index`.
  final Object Function(int index) itemId;

  /// Builds the item widget at `index`.
  final IndexedWidgetBuilder itemBuilder;

  /// Optional section key for the item at `index` (set by
  /// [TurnScrollView.sectioned]).
  final S Function(int index)? sectionId;

  /// Builds the header of a section, inline and as the sticky copy (set by
  /// [TurnScrollView.sectioned]); [TurnSectionHeader] in its `context` says
  /// which, and where the header is.
  ///
  /// When [stickySectionHeaders] is `true`, the sticky overlay is clipped to
  /// the viewport while the next header pushes it out, like the content.
  final TurnSectionHeaderBuilder<S>? sectionHeaderBuilder;

  /// Builds what an inline section header shows while it is stuck: while the
  /// sticky copy of the same section is shown at the top in its place.
  ///
  /// Defaults to `null`: the stuck inline header is hidden (it keeps its
  /// space), so a header never shows twice. Pass a builder when only part of
  /// the inline header is repeated by the sticky copy: a divider with a rule,
  /// a label and a date pill, whose sticky copy is only the pill, keeps the
  /// rule and the label. [TurnSectionHeader.isStuckOf] is `true` in what it
  /// builds, so passing [sectionHeaderBuilder] here too lets one header
  /// widget handle all three roles.
  ///
  /// What it builds must be as tall as the inline header, or the timeline
  /// shifts when a header sticks. Return the same widget type as
  /// [sectionHeaderBuilder] does inline to keep the header's `State`.
  final TurnSectionHeaderBuilder<S>? stuckSectionHeaderBuilder;

  /// Whether to pin the active section header at the top clearance while
  /// scrolling.
  final bool stickySectionHeaders;

  /// Whether the sticky section header overlay ignores pointer events so touch
  /// drags over floating date pills scroll the underlying list smoothly.
  ///
  /// Defaults to `true`. Set to `false` if section headers contain interactive
  /// controls.
  final bool stickyHeaderIgnoresPointer;

  /// Distance from the top of the view to the top of the sticky section
  /// header overlay, independent of the top padding and safe area.
  ///
  /// Defaults to `null`: the overlay sits at the top clearance (safe area plus
  /// `padding.top`), where items rest at `alignment: 0`. Set it to float the
  /// overlay somewhere else, such as under a translucent app bar that is
  /// taller or shorter than the content padding. The point where an inline
  /// header counts as stuck, how the next header pushes the overlay up and
  /// the clearance [TurnScrollController.scrollTo] leaves below it all follow
  /// this offset.
  final double? stickyHeaderTopOffset;

  /// Whether content that comes to rest at the top keeps clear of the sticky
  /// header: an item [TurnScrollController.scrollTo] or [initialItemId]
  /// places at `alignment: 0`, and the prompt of a pinned turn.
  ///
  /// Defaults to `true`: the header covers what is under it. Set it to
  /// `false` for a header that is not there at rest, one that only shows
  /// while scrolling, so items rest at the top clearance instead of a
  /// header's height below it.
  final bool stickyHeaderClearsContent;

  /// Vertical gap between a section header and the first item in that section.
  final double sectionHeaderSpacing;

  /// Identity of the active turn's anchor item (e.g. the newest user message),
  /// or `null` when no turn is pinned / reserving trailing space.
  final Object? pinnedId;

  /// Optional item identity to open directly on in O(1).
  final Object? initialItemId;

  /// Usable-viewport alignment (`0.0` top .. `1.0` bottom) for [initialItemId].
  ///
  /// An item taller than the usable viewport shows its top whatever the
  /// alignment.
  final double initialAlignment;

  /// Whether a fresh non-empty list opens scrolled to the bottom (when no
  /// [pinnedId] or [initialItemId] is set).
  final bool initialAtBottom;

  /// Optional full-bleed slivers placed above item `0` (in natural
  /// top-to-bottom order; reverse-growth ordering is handled internally).
  ///
  /// Unlike [tailSliver], [leadingSlivers] are inserted without horizontal
  /// [padding] so full-bleed banners and headers span the full viewport width.
  final List<Widget> leadingSlivers;

  /// Optional trailing sliver rendered directly below the last item, wrapped
  /// in the horizontal content [padding].
  final Widget? tailSliver;

  /// Optional controller exposing [TurnScrollController.scrollToBottom],
  /// [TurnScrollController.scrollTo], [TurnScrollController.isAwayFromBottom],
  /// [TurnScrollController.distanceFromBottom],
  /// [TurnScrollController.isPinActive], and
  /// [TurnScrollController.isAutoScrolling].
  final TurnScrollController? controller;

  /// Content padding added on top of `MediaQuery.paddingOf(context)` and
  /// `MediaQuery.viewInsetsOf(context).bottom`.
  final EdgeInsetsGeometry? padding;

  /// Whether to add `MediaQuery.paddingOf(context).top` on top of
  /// `padding.top`.
  ///
  /// Set `false` when an outer scaffold or header already consumed the top
  /// safe-area inset. Explicit `padding.top` is always preserved and kept in
  /// sync between the top spacer, [TurnScrollScope.topClearance], and sticky
  /// section headers.
  final bool applyTopPadding;

  /// Whether to add `max(MediaQuery.paddingOf(context).bottom,
  /// MediaQuery.viewInsetsOf(context).bottom)` on top of `padding.bottom`.
  ///
  /// Set `false` when an outer widget already accounts for bottom safe area or
  /// keyboard insets. Explicit `padding.bottom` (such as a floating composer's
  /// measured height) is always preserved.
  final bool applyBottomPadding;

  /// Vertical spacing between consecutive items.
  final double itemSpacing;

  /// Distance above the bottom at which [TurnScrollController.isAwayFromBottom]
  /// becomes `true`.
  final double jumpThreshold;

  /// Controls where a pinned anchor rests within the usable viewport and how
  /// much trailing space is preserved below tall anchors.
  ///
  /// Defaults to [TurnAnchorConfig.standard].
  final TurnAnchorConfig anchorConfig;

  /// Motor spring used for automatic and programmatic scroll flights
  /// (`pinnedId`, `scrollTo`, and `scrollToBottom`).
  ///
  /// This controls only automatic scroll animations and never affects user drag
  /// [physics]. Under `MediaQuery.disableAnimationsOf(context)`, all
  /// transitions jump instantaneously.
  final Motion? autoScrollMotion;

  /// Optional custom scroll physics.
  final ScrollPhysics? physics;

  /// Optional viewport cache extent.
  final ScrollCacheExtent? scrollCacheExtent;

  /// Whether the view stays at the bottom when the user is at the bottom and
  /// the content grows (a new item, a streaming reply, an embed finishing
  /// loading) or shrinks.
  ///
  /// The view flies after the bottom with [autoScrollMotion], redirecting as
  /// the content keeps growing, so a streaming reply is followed smoothly
  /// rather than line by line. With [Motion.instant] or reduced motion it
  /// stays exactly at the bottom on every frame instead.
  ///
  /// With a [pinnedId], the pinned turn comes first: its prompt flies to the
  /// top and holds there while the reply fits below it. Once the reply
  /// outgrows the screen, the view follows the bottom from there. Leave this
  /// `false` to keep the prompt in place and let a long reply run off the
  /// bottom.
  ///
  /// Any scroll by the user releases it, and so does an app's `jumpTo`;
  /// coming to rest at the bottom again, or
  /// [TurnScrollController.scrollToBottom], re-arms it. Defaults to `false`:
  /// content that grows at the bottom leaves the offset alone.
  final bool followBottom;

  /// Whether the content moves with the bottom edge of the view when that
  /// edge moves: a keyboard opening or closing under a view that extends
  /// behind it, the view itself getting shorter or taller (a composer laid
  /// out below it, lifted by the keyboard), the bottom safe area, or the
  /// bottom padding changing.
  ///
  /// When `true`, what sat just above the edge stays just above it, the way
  /// a chat keeps its latest messages above a keyboard that opens; a view
  /// resting at the bottom stays at the bottom. When `false` (the default),
  /// the content keeps its offset like any scroll view, and only never rests
  /// past the bottom: a keyboard opening covers what was under it.
  ///
  /// A view that follows the bottom ([followBottom]) stays at the bottom
  /// either way, and a fling carries on through the change.
  final bool shiftWithBottomEdge;

  /// Whether a view at rest away from the bottom holds what the reader is
  /// looking at in place while content around it changes size: an image or a
  /// link preview loading, an edit, a reply growing above or below it.
  ///
  /// The top message on screen is held when a scroll comes to rest, and the
  /// message [TurnScrollController.scrollTo] or an initial item lands on.
  /// Any scroll by the user or the app lets go. At the bottom, the view
  /// stays at the bottom instead (see [followBottom]). Defaults to `true`.
  final bool holdReadingPosition;

  /// How the scroll view clips its content (see
  /// [CustomScrollView.clipBehavior]).
  final Clip clipBehavior;

  /// How a drag dismisses the keyboard (see
  /// [CustomScrollView.keyboardDismissBehavior]); `null` leaves it to the
  /// ambient [ScrollConfiguration].
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;

  /// How a drag gesture is recognized (see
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

/// State of [TurnScrollView].
class TurnScrollViewState<S extends Object> extends State<TurnScrollView<S>>
    with
        FixedTickerProviderStateMixin<TurnScrollView<S>>,
        TurnScrollEngineMixin<TurnScrollView<S>> {
  static const _maxInitialPasses = 4;

  /// Animated flights longer than this many viewports teleport (recenter with
  /// fresh lists) to [_glideViewports] short of the target before animating,
  /// so a 3,000-item flight builds ~2 viewports of items, not all 3,000.
  static const _maxFlightViewports = 3.0;

  /// Distance, in viewports, left to animate after a long-flight teleport.
  static const _glideViewports = 1.0;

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

  /// One-shot pixel adjustment applied in [adjustPixelsOnDimensions] when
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
  bool get widgetHoldReadingPosition => widget.holdReadingPosition;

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
    _withoutCache.dispose();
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

  TurnExtentEstimator get _extents {
    if (_estimator.isStale) {
      _estimator.rebuild(
        count: widget.itemCount,
        itemId: widget.itemId,
        spacing: widget.itemSpacing,
        extentOf: (id) => extents[id],
        headerExtentOf: (id) => _sectionHeaderExtents[id],
        isSectionStart: _isSectionStart,
        headerSpacing: widget.sectionHeaderSpacing,
      );
    }
    return _estimator;
  }

  /// Marks the estimate stale when the item set (or what shapes an item's
  /// slot) changed.
  void _syncEstimator() {
    final count = widget.itemCount;
    final next = (
      count: count,
      first: count == 0 ? null : widget.itemId(0),
      last: count == 0 ? null : widget.itemId(count - 1),
      spacing: widget.itemSpacing,
      header: widget._isSectioned ? widget.sectionHeaderSpacing : -1.0,
    );
    if (_estimatorSignature != next) {
      _estimatorSignature = next;
      _estimator.markStale();
    }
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
      if (!box.attached || !box.hasSize || isKeptAliveOffscreen(box)) continue;
      final viewport = RenderAbstractViewport.maybeOf(box);
      final index = _indexOfId(id, hint: _indexHints[id]);
      if (viewport == null || index < 0) continue;
      _indexHints[id] = index;
      headers.add((
        index: index,
        id: id,
        slotTop: viewport.getOffsetToReveal(box, 0).offset - pixels,
      ));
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
      final anyItem = _anyBuiltItemIndex();
      if (anyItem == null) return;
      activeSection = sectionOf(anyItem);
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

  /// The index of any item that is built, or `null` when none is.
  int? _anyBuiltItemIndex() {
    for (final MapEntry(key: id, value: box) in mountedBoxes.entries) {
      if (!box.attached || isKeptAliveOffscreen(box)) continue;
      final index = _indexOfId(id, hint: _indexHints[id]);
      if (index >= 0) return index;
    }
    return null;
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
      _holdOpenedItem();
    } else if (initial && widget.initialAtBottom && pinnedIndex < 0) {
      setAnchor(BottomAnchor(settling: true), sync: false);
    }
  }

  /// An [TurnScrollView.initialItemId] that was not in the list when it
  /// opened: the view opens on it when it arrives, unless the user or the app
  /// scrolled first.
  Object? _awaitedItemId;

  /// Places the view on the item it opens on, at its alignment, then holds
  /// it there while what is around it settles (images, link previews), until
  /// the user or the app scrolls.
  void _holdOpenedItem() {
    final target = ItemAnchor(
      widget.initialItemId!,
      widget.initialAlignment.clamp(0, 1),
    );
    setAnchor(target, sync: false);
    final epoch = navEpoch;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Still where it was put: nobody scrolled in between.
      if (!mounted || navEpoch != epoch) return;
      final pos = turnPosition;
      if (pos == null || !pos.hasContentDimensions) return;
      setAnchor(const FreeAnchor());
      final exact = exactOffsetFor(
        target.id,
        alignment: target.alignment,
        minScrollExtent: pos.minScrollExtent,
        maxScrollExtent: pos.maxScrollExtent,
        viewportDimension: pos.viewportDimension,
      );
      if (exact != null && (exact - pos.pixels).abs() > 0.5) {
        programmaticJumpTo(pos, exact);
      }
      if (widget.holdReadingPosition) holdItem(target.id);
      if (_hasStickyHeaders) _syncStickyHeader();
    });
  }

  /// Opens on the awaited item, which has just arrived at [index]: fresh
  /// lists split on it, as when a view opens on an item.
  void _openOnArrivedItem(int index) {
    _awaitedItemId = null;
    _pendingCenterShift = 0;
    _resetItemLists();
    _centerIndex = index;
    _centerItemId = widget.itemId(index);
    _builtWithAbove = index > 0;
    final pos = turnPosition;
    if (pos != null && pos.hasViewportDimension && pos.hasContentDimensions) {
      pos.correctPixels(
        _estimatedOffsetFor(
          index,
          alignment: widget.initialAlignment.clamp(0, 1),
          minScrollExtent: pos.minScrollExtent,
          maxScrollExtent: pos.maxScrollExtent,
          viewportDimension: pos.viewportDimension,
          centerIndex: index,
          clamp: false,
        ),
      );
    }
    _holdOpenedItem();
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
      nextCenter = _centerIndex.clamp(0, count - 1);
    }

    final delta = nextCenter - _centerIndex;
    if (delta != 0 && _indexHints.isNotEmpty) {
      _indexHints.updateAll((_, v) => v + delta);
    }

    _centerIndex = nextCenter;
    _centerItemId = widget.itemId(nextCenter);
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

  @override
  double? resolveItemAnchor(
    ItemAnchor anchor, {
    required double minScrollExtent,
    required double maxScrollExtent,
    required double viewportDimension,
  }) {
    final idx = _indexOfId(anchor.id, hint: _indexHints[anchor.id]);
    if (idx < 0) return null;
    final target =
        _estimatedOffsetFor(
          idx,
          alignment: anchor.alignment,
          minScrollExtent: minScrollExtent,
          maxScrollExtent: maxScrollExtent,
          viewportDimension: viewportDimension,
        ) -
        anchor.lead;
    // An item at the top that has no header above it is placed exactly by the
    // first estimate: nothing left to measure.
    if (anchor.alignment == 0 && !_isSectionStart(idx) && !_hasStickyHeaders) {
      setAnchor(const FreeAnchor(), sync: false);
    }
    return target;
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
  double trailingSpaceOf(Object id) {
    final index = _indexOfId(id, hint: _indexHints[id]);
    return index >= 0 && index < widget.itemCount - 1 ? widget.itemSpacing : 0;
  }

  @override
  double? estimatedItemTop(Object id) {
    final index = _indexOfId(id, hint: _indexHints[id]);
    return index < 0 ? null : _estimatedTopOf(index);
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

  /// Whether this frame builds fresh item lists without a cache extent.
  final _withoutCache = ValueNotifier(false);

  /// Swaps in fresh item lists so the next layout starts at the new center
  /// instead of walking from the old children. Call inside `setState`.
  void _resetItemLists() {
    _listGeneration++;
    _belowListKey = GlobalKey(debugLabel: 'TurnScrollView.belowList');
    // Build only what lands on screen in the frame the lists are new, and
    // the cache around it in the next: not both in one frame.
    if (!_withoutCache.value) {
      _withoutCache.value = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _withoutCache.value = false;
      });
    }
    // The offset is corrected without telling the scroll listener.
    if (_hasStickyHeaders) _scheduleStickySync();
  }

  /// Index the bottom is laid out from on a teleport: the newest item.
  int _tailCenterIndex() => widget.itemCount - 1;

  /// Jumps to the bottom, teleporting when the last item isn't laid out.
  ///
  /// Cost is O(viewport) layout however far away the bottom is.
  /// Jumps to the bottom, or [lead] short of it: where a long flight's glide
  /// starts. The first frame shows that place, never the bottom.
  Future<bool> _jumpToBottom(
    TurnScrollPosition pos,
    int epoch, {
    double lead = 0,
  }) async {
    double landing() => (pos.maxScrollExtent - lead).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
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
      setAnchor(BottomAnchor(settling: true, lead: lead), sync: false);
    });
    syncAutoScrolling();
    await nextFrame();
    if (!mounted || epoch != navEpoch || !pos.hasContentDimensions) {
      return false;
    }
    if (lead != 0) {
      // Where the glide starts was shown; the flight takes it from there,
      // aiming at the bottom as it is by then.
      if (anchor case BottomAnchor(settling: true)) {
        setAnchor(const FreeAnchor());
      }
      return true;
    }
    programmaticJumpTo(pos, landing());
    return mounted && epoch == navEpoch;
  }

  /// Jumps to [itemId] at [alignment], teleporting when it isn't laid out,
  /// or [lead] short of it (in scroll offset): where a long flight's glide
  /// starts. The first frame shows that place, never the item itself.
  ///
  /// Cost is O(viewport) layout plus an O(distance) arithmetic estimate over
  /// cached extents, however far away the item is.
  Future<bool> _jumpToItem(
    TurnScrollPosition pos,
    int epoch,
    Object itemId,
    int targetIndex,
    double alignment, {
    double lead = 0,
  }) async {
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
      programmaticJumpTo(pos, clamped(exact - lead));
      return true;
    }

    final nextCenter = targetIndex;
    final initialOffset = _estimatedOffsetFor(
      targetIndex,
      alignment: alignment,
      minScrollExtent: pos.minScrollExtent,
      maxScrollExtent: pos.maxScrollExtent,
      viewportDimension: pos.viewportDimension,
      centerIndex: nextCenter,
      clamp: false,
    );

    final target = ItemAnchor(itemId, alignment, lead: lead);
    pos.correctPixels(initialOffset - lead);
    setState(() {
      _resetItemLists();
      _centerIndex = nextCenter;
      _centerItemId = widget.itemId(nextCenter);
      _builtWithAbove = nextCenter > 0;
      _pendingCenterShift = 0;
      setAnchor(target, sync: false);
    });
    await nextFrame();
    if (!mounted || epoch != navEpoch || !pos.hasContentDimensions) {
      return false;
    }
    if (lead != 0) {
      // Where the glide starts was shown; the flight takes it from there,
      // aiming at the item as it is measured by then.
      if (identical(anchor, target)) setAnchor(const FreeAnchor());
      return true;
    }
    final refined =
        exactOffsetFor(
          itemId,
          alignment: alignment,
          minScrollExtent: pos.minScrollExtent,
          maxScrollExtent: pos.maxScrollExtent,
          viewportDimension: pos.viewportDimension,
        ) ??
        _estimatedOffsetFor(
          _indexOfId(itemId, hint: targetIndex),
          alignment: alignment,
          minScrollExtent: pos.minScrollExtent,
          maxScrollExtent: pos.maxScrollExtent,
          viewportDimension: pos.viewportDimension,
        );
    final landing = clamped(refined - lead);
    if ((landing - pos.pixels).abs() > 0.5) {
      programmaticJumpTo(pos, landing);
    } else {
      syncAutoScrolling();
    }
    if (identical(anchor, target)) setAnchor(const FreeAnchor());
    return mounted && epoch == navEpoch;
  }

  /// Where a long flight of [travel] lands its teleport: [_glideViewports]
  /// short of the target, so the rest still reads as motion.
  double _glideLead(TurnScrollPosition pos, double travel) =>
      travel.sign * pos.viewportDimension * _glideViewports;

  bool _isLongFlight(TurnScrollPosition pos, double travel) =>
      travel.abs() > pos.viewportDimension * _maxFlightViewports;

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
      final landed = await _jumpToBottom(
        pos,
        epoch,
        lead: _glideLead(pos, travel),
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
        final landed = await _jumpToItem(
          pos,
          epoch,
          itemId,
          targetIndex,
          clampedAlignment,
          lead: _glideLead(pos, travel),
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
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomGap),
        child: child,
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
        sliver: SliverList(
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
        anchorBoxOf: anchorFor,
        anchorConfig: widget.anchorConfig,
        children: [
          SliverPadding(
            padding: horizontal,
            sliver: SliverList(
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

    // Only the cache extent listens to [_withoutCache]: turning the cache
    // back on passes the same slivers again, so no item is built again.
    Widget scrollView = ValueListenableBuilder<bool>(
      valueListenable: _withoutCache,
      builder: (context, withoutCache, _) => CustomScrollView(
        controller: turnController,
        center: center,
        physics: widget.physics,
        scrollCacheExtent: withoutCache
            ? const ScrollCacheExtent.pixels(0)
            : widget.scrollCacheExtent,
        clipBehavior: widget.clipBehavior,
        keyboardDismissBehavior: widget.keyboardDismissBehavior,
        dragStartBehavior: widget.dragStartBehavior,
        slivers: slivers,
      ),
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
