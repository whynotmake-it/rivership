import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';
import 'package:turns/src/scroll/turn_scroll_controller.dart';
import 'package:turns/src/scroll/turn_scroll_engine.dart';
import 'package:turns/src/scroll/turn_sliver.dart';

/// A turn scroll view that accepts arbitrary Flutter slivers.
///
/// Use this when you need `SliverAppBar`, `SliverMainAxisGroup`, or
/// `SliverPersistentHeader` alongside chat items. Place one or more
/// `SliverTurnList`s inside [slivers] for offscreen
/// [TurnScrollController.scrollTo] and exact
/// [TurnScrollController.scrollToBottom].
///
/// Shares [TurnScrollController], [TurnScrollScope], [TurnScrollItem], and
/// [SliverTurnStage] with `TurnScrollView`.
class CustomTurnScrollView extends StatefulWidget {
  /// Creates a sliver-based turn scroll view.
  const CustomTurnScrollView({
    required this.slivers,
    super.key,
    this.center,
    this.pinnedId,
    this.controller,
    this.padding,
    this.applyTopPadding = true,
    this.applyBottomPadding = true,
    this.initialAtBottom = true,
    this.jumpThreshold = 160,
    this.autoScrollMotion,
    this.physics,
    this.scrollCacheExtent,
    this.followBottom = false,
    this.shiftWithBottomEdge = false,
    this.holdReadingAt = 0.5,
    this.clipBehavior = Clip.hardEdge,
    this.keyboardDismissBehavior,
    this.dragStartBehavior = DragStartBehavior.start,
  }) : assert(
         holdReadingAt == null || (holdReadingAt >= 0 && holdReadingAt <= 1),
         'holdReadingAt must be null or in [0.0, 1.0]',
       );

  /// Slivers displayed inside the viewport.
  final List<Widget> slivers;

  /// Optional `Viewport.center` key.
  ///
  /// Offscreen `SliverTurnList` estimation assumes forward growth. Use
  /// `TurnScrollView` for bidirectional centering, O(1) deep-link opening, or
  /// shift-free prepend pagination.
  final Key? center;

  /// ID of the active turn's anchor item, or `null` when no turn is pinned.
  final Object? pinnedId;

  /// Optional controller for programmatic scrolling and bottom-distance state.
  final TurnScrollController? controller;

  /// Extra content padding added on top of safe-area and keyboard insets.
  final EdgeInsetsGeometry? padding;

  /// Whether to add `MediaQuery.paddingOf(context).top` and a top spacer
  /// sliver above [slivers].
  ///
  /// Defaults to `true`. Set to `false` when using a pinned `SliverAppBar`
  /// first or when an outer widget already consumes the top safe area.
  final bool applyTopPadding;

  /// Whether to include bottom safe-area and keyboard insets in the bottom
  /// clearance.
  ///
  /// Uses `max(padding.bottom, viewInsets.bottom)` from `MediaQuery`. Defaults
  /// to `true`. Explicit `padding.bottom` is always kept in
  /// [TurnScrollScope.bottomClearance] and the trailing spacer.
  final bool applyBottomPadding;

  /// Whether a fresh view opens scrolled to the bottom when [pinnedId] is
  /// `null`. Defaults to `true`.
  final bool initialAtBottom;

  /// Distance above the bottom (in logical pixels) where
  /// [TurnScrollController.isAwayFromBottom] turns `true`. Defaults to `160`.
  final double jumpThreshold;

  /// Motor motion used for programmatic scrolls (`pinnedId`, `scrollTo`, and
  /// `scrollToBottom`).
  ///
  /// Defaults to `defaultTurnAutoScrollMotion`. Never affects user drag
  /// [physics]. Jumps immediately when `MediaQuery.disableAnimationsOf` is
  /// `true`.
  final Motion? autoScrollMotion;

  /// Optional custom scroll physics.
  final ScrollPhysics? physics;

  /// Optional viewport cache extent.
  final ScrollCacheExtent? scrollCacheExtent;

  /// Whether the view stays at the bottom as content grows or shrinks while at
  /// the bottom.
  ///
  /// Animates after new content with [autoScrollMotion], or snaps each frame
  /// under [Motion.instant] or reduced motion. With [pinnedId], the pinned
  /// turn holds while it fits, then follows once it overflows the viewport.
  ///
  /// User scrolls release it; resting at the bottom or calling
  /// [TurnScrollController.scrollToBottom] re-arms it. Defaults to `false`.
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

  /// How the viewport clips its content (see [CustomScrollView.clipBehavior]).
  final Clip clipBehavior;

  /// How drags dismiss the keyboard (see
  /// [CustomScrollView.keyboardDismissBehavior]); `null` uses
  /// [ScrollConfiguration].
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;

  /// How drag gestures are recognized (see
  /// [CustomScrollView.dragStartBehavior]).
  final DragStartBehavior dragStartBehavior;

  @override
  State<CustomTurnScrollView> createState() => CustomTurnScrollViewState();
}

/// State for [CustomTurnScrollView].
class CustomTurnScrollViewState extends State<CustomTurnScrollView>
    with
        TickerProviderStateMixin<CustomTurnScrollView>,
        TurnScrollEngineMixin<CustomTurnScrollView> {
  static const _maxInitialPasses = 12;
  static const _maxConvergencePasses = 16;

  final _registeredLists = <TurnListRegistration>[];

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
  EdgeInsetsGeometry? get widgetPadding => widget.padding;

  @override
  void initState() {
    super.initState();
    if (widget.initialAtBottom && widget.pinnedId == null) {
      setAnchor(BottomAnchor(settling: true), sync: false);
    }
    initEngine();
  }

  @override
  void didUpdateWidget(CustomTurnScrollView oldWidget) {
    super.didUpdateWidget(oldWidget);
    updateEngineController(oldWidget.controller);
    updateEnginePinnedId(oldWidget.pinnedId);
    updateEngineFollowBottom(wasFollowing: oldWidget.followBottom);
  }

  @override
  void dispose() {
    _registeredLists.clear();
    disposeEngine();
    super.dispose();
  }

  void _onListAttach(TurnListRegistration list) {
    if (!_registeredLists.contains(list)) {
      _registeredLists.add(list);
    }
  }

  void _onListDetach(TurnListRegistration list) {
    _registeredLists.remove(list);
  }

  @override
  bool hasExactBottomExtent() {
    final turnStage = activeTurnStage;
    if (turnStage != null &&
        turnStage.attached &&
        (turnStage.geometry?.paintExtent ?? 0) <= 0) {
      return false;
    }

    final pos = turnPosition;
    if (pos == null || !pos.hasContentDimensions || !pos.hasViewportDimension) {
      return false;
    }

    // Verify all non-empty registered SliverTurnLists have been laid out, and
    // that the bottom-most non-empty list has reached its last item.
    TurnListRegistration? lastNonEmpty;
    var maxPreceding = double.negativeInfinity;
    for (final list in _registeredLists) {
      if (list.itemCount <= 0) continue;
      final sliver = list.renderSliver;
      if (sliver == null || !sliver.attached) return false;
      final scrollExtent = sliver.geometry?.scrollExtent ?? 0;
      if (scrollExtent <= 0) return false;
      final preceding = sliver.constraints.precedingScrollExtent;
      if (preceding >= maxPreceding) {
        maxPreceding = preceding;
        lastNonEmpty = list;
      }
    }

    if (lastNonEmpty != null && turnStage == null) {
      if (!lastNonEmpty.reachedEnd) return false;
      final lastId = lastNonEmpty.itemId(lastNonEmpty.itemCount - 1);
      final lastBox = mountedBoxes[lastId];
      if (lastBox == null ||
          !lastBox.attached ||
          !lastBox.hasSize ||
          isKeptAliveOffscreen(lastBox)) {
        return false;
      }
    }

    return (pos.maxScrollExtent - pos.pixels) <= pos.viewportDimension;
  }

  double? _estimatedOffsetForRegisteredItem(
    Object itemId, {
    required double alignment,
    required double viewportDimension,
  }) {
    TurnListRegistration? targetList;
    var targetIndex = -1;
    for (final list in _registeredLists) {
      final idx = list.indexOfId(itemId);
      if (idx >= 0) {
        targetList = list;
        targetIndex = idx;
        break;
      }
    }
    if (targetList == null || targetIndex < 0) return null;

    final sliver = targetList.renderSliver;
    if (sliver == null || !sliver.attached) return null;

    double estItemExtent(int index) =>
        extents[targetList!.itemId(index)] ?? meanExtent;

    final sliverStart = sliver.constraints.precedingScrollExtent;
    final firstChild = sliver.firstChild;
    final lastChild = sliver.lastChild;

    double itemOffsetInSliver;
    if (firstChild != null && lastChild != null) {
      final firstIndex = sliver.indexOf(firstChild);
      final lastIndex = sliver.indexOf(lastChild);
      if (targetIndex < firstIndex) {
        final firstLayoutOffset =
            (firstChild.parentData! as SliverMultiBoxAdaptorParentData)
                .layoutOffset ??
            0;
        itemOffsetInSliver = math.max(
          0,
          firstLayoutOffset -
              targetList.estimateExtent(targetIndex, firstIndex),
        );
      } else if (targetIndex > lastIndex) {
        final lastLayoutOffset =
            (lastChild.parentData! as SliverMultiBoxAdaptorParentData)
                .layoutOffset ??
            0;
        final lastExtent = sliver.constraints.axis == Axis.vertical
            ? lastChild.size.height
            : lastChild.size.width;
        itemOffsetInSliver =
            lastLayoutOffset +
            lastExtent +
            targetList.estimateExtent(lastIndex + 1, targetIndex);
      } else {
        // Should normally be mounted, fall back to an estimate from the top.
        itemOffsetInSliver = targetList.estimateExtent(0, targetIndex);
      }
    } else {
      itemOffsetInSliver = targetList.estimateExtent(0, targetIndex);
    }

    final estHeight = estItemExtent(targetIndex);
    final obstruction = pinnedObstructionFor(sliver);
    final topInset = math.max(effectiveTop, obstruction);
    final usable = math.max<double>(
      0,
      viewportDimension - topInset - effectiveBottom,
    );
    return sliverStart +
        itemOffsetInSliver -
        topInset -
        TurnScrollEngineMixin.alignmentInset(
          alignment,
          usable: usable,
          extent: estHeight,
        );
  }

  @override
  Future<bool> scrollToBottom({required bool animate, Motion? motion}) async {
    final pos = turnPosition;
    if (pos == null || !pos.hasContentDimensions) return false;

    resetAutoScrollState();
    final epoch = navEpoch;
    final shouldAnimate = animate && !MediaQuery.disableAnimationsOf(context);
    final flightMotion = motion ?? resolvedMotion;

    if (hasExactBottomExtent() &&
        (pos.maxScrollExtent - pos.pixels).abs() <= 0.5) {
      syncAutoScrolling();
      return true;
    }

    beginNavigation(epoch);
    try {
      if (!shouldAnimate) {
        for (var pass = 0; pass < _maxConvergencePasses; pass++) {
          final prevMax = pos.maxScrollExtent;
          if ((pos.maxScrollExtent - pos.pixels).abs() > 0.5) {
            programmaticJumpTo(pos, pos.maxScrollExtent);
          }
          if (hasExactBottomExtent()) return true;
          await nextFrame();
          if (!mounted || epoch != navEpoch || !pos.hasContentDimensions) {
            return false;
          }
          if (hasExactBottomExtent() &&
              (pos.maxScrollExtent - pos.pixels).abs() <= 0.5) {
            return true;
          }
          if ((pos.maxScrollExtent - prevMax).abs() <= 0.5 &&
              (pos.maxScrollExtent - pos.pixels).abs() <= 0.5) {
            return true;
          }
        }
        return mounted && epoch == navEpoch;
      }

      // A view that follows the bottom flies after it: the bottom it lands on
      // is wherever the content has grown to by then.
      if (widget.followBottom) {
        final bottom = BottomAnchor(settling: false);
        setAnchor(bottom);
        final future = followBottomFlight(pos, bottom, motion: flightMotion);
        endNavigation(epoch);
        final arrived = await future;
        return arrived && mounted && identical(anchor, bottom);
      }

      // Freeze where the content ends, not the offset, so a bottom inset that
      // is still growing counts when the flight lands.
      bottomFlightEpoch = epoch;
      double? frozenContentEnd;
      if (hasExactBottomExtent()) {
        frozenContentEnd = contentEndOf(pos);
      }

      for (var pass = 0; pass < _maxConvergencePasses; pass++) {
        final arrived = await pos.animateToTarget(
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
            return pos.maxScrollExtent;
          },
        );
        if (!arrived ||
            !mounted ||
            epoch != navEpoch ||
            !pos.hasContentDimensions) {
          return false;
        }
        if (frozenContentEnd != null || hasExactBottomExtent()) return true;
        final prevMax = pos.maxScrollExtent;
        await nextFrame();
        if (!mounted || epoch != navEpoch || !pos.hasContentDimensions) {
          return false;
        }
        if ((pos.maxScrollExtent - prevMax).abs() <= 0.5 &&
            (pos.maxScrollExtent - pos.pixels).abs() <= 1) {
          return true;
        }
      }
      return mounted && epoch == navEpoch;
    } finally {
      endNavigation(epoch);
    }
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

    resetAutoScrollState();
    navigationTarget = itemId;
    final epoch = navEpoch;
    final shouldAnimate = animate && !MediaQuery.disableAnimationsOf(context);
    final flightMotion = motion ?? resolvedMotion;
    final clampedAlignment = alignment.clamp(0.0, 1.0);

    double? exact() => exactOffsetFor(
      itemId,
      alignment: clampedAlignment,
      minScrollExtent: pos.minScrollExtent,
      maxScrollExtent: pos.maxScrollExtent,
      viewportDimension: pos.viewportDimension,
    );

    double? resolveOffset() {
      final ex = exact();
      if (ex != null) return ex;
      final est = _estimatedOffsetForRegisteredItem(
        itemId,
        alignment: clampedAlignment,
        viewportDimension: pos.viewportDimension,
      );
      return est?.clamp(pos.minScrollExtent, pos.maxScrollExtent);
    }

    if (resolveOffset() == null) {
      syncAutoScrolling();
      return false;
    }

    final initialExact = exact();
    if (initialExact != null && (initialExact - pos.pixels).abs() <= 0.5) {
      syncAutoScrolling();
      return true;
    }

    beginNavigation(epoch);
    try {
      if (!shouldAnimate) {
        for (var pass = 0; pass < _maxConvergencePasses; pass++) {
          final ex = exact();
          if (ex != null) {
            if ((ex - pos.pixels).abs() > 0.5) programmaticJumpTo(pos, ex);
            return true;
          }
          final target = resolveOffset();
          if (target == null) return false;
          final prevPixels = pos.pixels;
          final prevMax = pos.maxScrollExtent;
          if ((target - prevPixels).abs() > 0.5) {
            programmaticJumpTo(pos, target);
          }
          await nextFrame();
          if (!mounted || epoch != navEpoch || !pos.hasContentDimensions) {
            return false;
          }
          final afterExact = exact();
          if (afterExact != null) {
            if ((afterExact - pos.pixels).abs() > 0.5) {
              programmaticJumpTo(pos, afterExact);
            }
            return true;
          }
          if ((pos.pixels - prevPixels).abs() <= 0.5 &&
              (pos.maxScrollExtent - prevMax).abs() <= 0.5) {
            return exact() != null;
          }
        }
        return mounted && epoch == navEpoch && exact() != null;
      }

      for (var pass = 0; pass < _maxConvergencePasses; pass++) {
        final arrived = await pos.animateToTarget(
          motion: flightMotion,
          vsync: this,
          resolveTarget: () {
            if (!mounted || epoch != navEpoch || !pos.hasContentDimensions) {
              return null;
            }
            return resolveOffset();
          },
        );
        if (!arrived ||
            !mounted ||
            epoch != navEpoch ||
            !pos.hasContentDimensions) {
          return false;
        }
        final ex = exact();
        if (ex != null && (ex - pos.pixels).abs() <= 1.5) return true;
        final prevMax = pos.maxScrollExtent;
        await nextFrame();
        if (!mounted || epoch != navEpoch || !pos.hasContentDimensions) {
          return false;
        }
        final afterEx = exact();
        if (afterEx != null && (afterEx - pos.pixels).abs() <= 1.5) return true;
        final nextTarget = resolveOffset();
        if (nextTarget == null) return false;
        if ((nextTarget - pos.pixels).abs() <= 1 &&
            (pos.maxScrollExtent - prevMax).abs() <= 0.5) {
          return afterEx != null;
        }
      }
      return mounted && epoch == navEpoch;
    } finally {
      endNavigation(epoch);
    }
  }

  // A method tear-off compares equal across builds, so the scope doesn't
  // notify on every build.
  double _meanItemExtent() => meanExtent;

  double? _extentOf(Object id) => extents[id];

  @override
  Widget build(BuildContext context) {
    resolveClearances(
      context,
      applyTopPadding: widget.applyTopPadding,
      applyBottomPadding: widget.applyBottomPadding,
    );

    final slivers = <Widget>[
      if (widget.applyTopPadding && effectiveTop > 0)
        SliverToBoxAdapter(child: SizedBox(height: effectiveTop)),
      ...widget.slivers,
      if (effectiveBottom > 0)
        SliverToBoxAdapter(child: SizedBox(height: effectiveBottom)),
    ];

    return TurnScrollScope(
      topClearance: effectiveTop,
      bottomClearance: effectiveBottom,
      onItemLayout: onItemLayout,
      onEntryLayout: onEntryLayout,
      onItemDetach: onItemDetach,
      onTurnStageAttach: onTurnStageAttach,
      onTurnStageDetach: onTurnStageDetach,
      onListAttach: _onListAttach,
      onListDetach: _onListDetach,
      meanItemExtent: _meanItemExtent,
      extentOf: _extentOf,
      child: wrapWithTurnNotification(
        CustomScrollView(
          controller: turnController,
          center: widget.center,
          physics: widget.physics,
          scrollCacheExtent: widget.scrollCacheExtent,
          clipBehavior: widget.clipBehavior,
          keyboardDismissBehavior: widget.keyboardDismissBehavior,
          dragStartBehavior: widget.dragStartBehavior,
          slivers: slivers,
        ),
      ),
    );
  }
}
