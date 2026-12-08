// RenderObjects keep fields behind setters that mark layout dirty.
// ignore_for_file: prefer_initializing_formals

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// Registration handle connecting a `SliverTurnList` to its enclosing
/// [TurnScrollScope] so offscreen `scrollTo` and exact `scrollToBottom` work
/// across multiple sliver lists.
@internal
abstract interface class TurnListRegistration {
  /// The underlying sliver multi-box adaptor render object, if attached.
  RenderSliverMultiBoxAdaptor? get renderSliver;

  /// Total number of items in this list.
  int get itemCount;

  /// Stable identity for the item at [index].
  Object itemId(int index);

  /// Spacing between consecutive items in this list.
  double get itemSpacing;

  /// Returns the index of [id] in this list, or `-1` if absent.
  int indexOfId(Object id);

  /// Whether the last item of this list is currently laid out in the sliver.
  bool get reachedEnd;

  /// The estimated scroll extent of the items `[from, to)` (measured heights
  /// where known, the mean elsewhere, spacing included).
  double estimateExtent(int from, int to);
}

/// Provides layout clearances and item-tracking callbacks to descendants of
/// `TurnScrollView` and `CustomTurnScrollView`.
///
/// Used internally by [SliverTurnStage], `SliverTurnList`, and
/// [TurnScrollItem].
class TurnScrollScope extends InheritedWidget {
  /// Creates a turn scroll scope.
  const TurnScrollScope({
    required this.topClearance,
    required this.bottomClearance,
    required this.onItemLayout,
    required this.onItemDetach,
    required this.onTurnStageAttach,
    required this.onTurnStageDetach,
    required super.child,
    this.onEntryLayout,
    this.onListAttach,
    this.onListDetach,
    this.meanItemExtent,
    this.extentOf,
    super.key,
  });

  /// Top clearance in logical pixels (safe area plus top padding).
  final double topClearance;

  /// Bottom clearance in logical pixels (`max(safe area, keyboard)` plus
  /// bottom padding).
  final double bottomClearance;

  /// Registers a laid-out item's extent and [RenderBox].
  final void Function(Object id, double extent, RenderBox box) onItemLayout;

  /// Registers the full entry extent (item plus header and spacing) for
  /// wrapped items.
  final void Function(Object id, double extent, RenderBox box)? onEntryLayout;

  /// Unregisters a detached item's [RenderBox].
  final void Function(Object id, RenderBox box) onItemDetach;

  /// Registers an attached [RenderSliverTurnStage].
  final void Function(RenderSliverTurnStage stage) onTurnStageAttach;

  /// Unregisters a detached [RenderSliverTurnStage].
  final void Function(RenderSliverTurnStage stage) onTurnStageDetach;

  /// Registers an indexed `SliverTurnList`.
  final void Function(TurnListRegistration list)? onListAttach;

  /// Unregisters an indexed `SliverTurnList`.
  final void Function(TurnListRegistration list)? onListDetach;

  /// Returns the mean measured item extent for estimating unbuilt items.
  final double Function()? meanItemExtent;

  /// Returns the last measured extent for an item ID, or `null` if unseen.
  final double? Function(Object id)? extentOf;

  /// Returns the nearest [TurnScrollScope], or `null` if none exists.
  static TurnScrollScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TurnScrollScope>();

  @override
  bool updateShouldNotify(TurnScrollScope oldWidget) =>
      topClearance != oldWidget.topClearance ||
      bottomClearance != oldWidget.bottomClearance ||
      onItemLayout != oldWidget.onItemLayout ||
      onEntryLayout != oldWidget.onEntryLayout ||
      onItemDetach != oldWidget.onItemDetach ||
      onTurnStageAttach != oldWidget.onTurnStageAttach ||
      onTurnStageDetach != oldWidget.onTurnStageDetach ||
      onListAttach != oldWidget.onListAttach ||
      onListDetach != oldWidget.onListDetach ||
      meanItemExtent != oldWidget.meanItemExtent ||
      extentOf != oldWidget.extentOf;
}

/// Tags a widget with a stable [id] inside a `TurnScrollView` or
/// `CustomTurnScrollView`.
///
/// Wrap items in [TurnScrollItem] inside custom slivers (such as `SliverList`
/// or [SliverTurnStage]) so `TurnScrollController.scrollTo`, `pinnedId`, and
/// extent caching can locate them. `SliverTurnList` adds this automatically.
class TurnScrollItem extends StatelessWidget {
  /// Creates an identifiable scroll item.
  const TurnScrollItem({
    required this.id,
    required this.child,
    super.key,
  });

  /// Stable identity for this item.
  final Object id;

  /// The item widget.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = TurnScrollScope.maybeOf(context);
    if (scope == null) return child;
    return TurnItemExtentObserver(
      itemId: id,
      onLayout: scope.onItemLayout,
      onDetach: scope.onItemDetach,
      child: child,
    );
  }
}

/// Controls where a pinned turn's anchor rests and how much room is reserved
/// below it.
///
/// Given usable viewport height `V` and anchor height `H`:
/// - `base = V * (1.0 - alignment)` places the anchor's top at
///   `topClearance + V * alignment`.
/// - When [minTrailingFraction] is set, the reserved extent is
///   `max(base, H + V * minTrailingFraction)`, scrolling tall anchors up to
///   keep room below them for a reply.
/// - When [minTrailingFraction] is `null`, the reserved extent is always
///   `base`, pinning the anchor at [alignment] regardless of its height.
@immutable
final class TurnAnchorConfig {
  /// Creates a turn anchor configuration.
  const TurnAnchorConfig({
    this.alignment = 0,
    this.minTrailingFraction,
  }) : assert(
         alignment >= 0.0 && alignment <= 1.0,
         'alignment must be in [0.0, 1.0]',
       ),
       assert(
         minTrailingFraction == null ||
             (minTrailingFraction >= 0.0 && minTrailingFraction <= 1.0),
         'minTrailingFraction must be null or in [0.0, 1.0]',
       );

  /// Aligns short anchors to the top (`0.0`) and scrolls tall ones up to keep
  /// at least 50% of the usable viewport clear below them.
  static const standard = TurnAnchorConfig(minTrailingFraction: 0.5);

  /// Pins every anchor flush to the top (`0.0`) with no trailing floor.
  static const top = TurnAnchorConfig();

  static const _keep = Object();

  /// Resting position of the anchor's top edge in the usable viewport, from
  /// `0.0` (top) to `1.0` (bottom).
  final double alignment;

  /// Minimum fraction (`0.0` to `1.0`) of the usable viewport kept clear below
  /// the anchor, or `null` for no floor.
  final double? minTrailingFraction;

  /// Returns a copy with the given fields replaced.
  ///
  /// Pass `minTrailingFraction: null` to clear the trailing floor.
  TurnAnchorConfig copyWith({
    double? alignment,
    Object? minTrailingFraction = _keep,
  }) => TurnAnchorConfig(
    alignment: alignment ?? this.alignment,
    minTrailingFraction: identical(minTrailingFraction, _keep)
        ? this.minTrailingFraction
        : minTrailingFraction as double?,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TurnAnchorConfig &&
          other.alignment == alignment &&
          other.minTrailingFraction == minTrailingFraction;

  @override
  int get hashCode => Object.hash(alignment, minTrailingFraction);

  @override
  String toString() =>
      'TurnAnchorConfig(alignment: $alignment, '
      'minTrailingFraction: $minTrailingFraction)';
}

/// A sliver that groups an active turn's anchor, reply slivers, and optional
/// tail sliver while reserving trailing scroll space.
///
/// Computes its minimum scroll extent from [anchorConfig] via
/// [RenderSliverTurnStage.computeMinExtent] and reports
/// `max(minExtent, actualContentExtent)`. As a reply streams in,
/// `maxScrollExtent` stays fixed until the content fills the reserved space,
/// then grows normally.
///
/// Inside `TurnScrollView` or `CustomTurnScrollView`, [topClearance] and
/// [bottomClearance] default to the ambient [TurnScrollScope] values.
class SliverTurnStage extends MultiChildRenderObjectWidget {
  /// Creates a turn stage with [anchorSliver], [afterSliver], and an optional
  /// [tailSliver] placed after [afterSliver].
  SliverTurnStage({
    required Widget anchorSliver,
    required Widget afterSliver,
    this.topClearance,
    this.bottomClearance,
    this.anchorConfig = TurnAnchorConfig.standard,
    Widget? tailSliver,
    super.key,
  }) : super(children: [anchorSliver, afterSliver, ?tailSliver]);

  /// Top clearance in logical pixels where a `0.0`-aligned anchor rests.
  ///
  /// Defaults to [TurnScrollScope.topClearance].
  final double? topClearance;

  /// Bottom clearance in logical pixels.
  ///
  /// Defaults to [TurnScrollScope.bottomClearance].
  final double? bottomClearance;

  /// Resting position and trailing space rules for the pinned anchor.
  ///
  /// Defaults to [TurnAnchorConfig.standard].
  final TurnAnchorConfig anchorConfig;

  @override
  RenderSliverTurnStage createRenderObject(BuildContext context) {
    final scope = TurnScrollScope.maybeOf(context);
    return RenderSliverTurnStage(
      topClearance: topClearance ?? scope?.topClearance ?? 0,
      bottomClearance: bottomClearance ?? scope?.bottomClearance ?? 0,
      anchorConfig: anchorConfig,
      onAttach: scope?.onTurnStageAttach,
      onDetach: scope?.onTurnStageDetach,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSliverTurnStage renderObject,
  ) {
    final scope = TurnScrollScope.maybeOf(context);
    renderObject
      ..topClearance = topClearance ?? scope?.topClearance ?? 0
      ..bottomClearance = bottomClearance ?? scope?.bottomClearance ?? 0
      ..anchorConfig = anchorConfig
      ..onAttach = scope?.onTurnStageAttach
      ..onDetach = scope?.onTurnStageDetach;
  }
}

/// Resolves an item's laid-out scroll offset (`top`) and `extent` in a
/// [RenderViewport], or `null` if not currently laid out.
///
/// Must compute values from sliver layout offsets and extents rather than
/// reading another render box's `size` during layout.
typedef TurnAnchorResolver =
    ({double top, double extent})? Function(Object id, RenderViewport viewport);

/// Lays out the whole item list of a `TurnScrollView` (and its tail sliver) and
/// reserves blank scroll extent after it, so the pinned turn can rest at its
/// anchor position without anything moving.
///
/// Unlike [SliverTurnStage], the anchor is not a child: it is one of the items
/// of the list inside [children], found through [anchorOf]. Pinning or
/// unpinning therefore never changes which sliver an item lives in, and no
/// item is remounted.
///
/// The reserve is `max(0, minExtent - (contentEnd - anchorTop))`, where
/// `minExtent` comes from [RenderSliverTurnStage.computeMinExtent]. It is
/// computed in the same layout pass as the list. This is one sliver around
/// the list, not a sibling after it, because a sibling is skipped when its own
/// constraints are unchanged, even though the anchor moved or resized (for
/// example one item growing while another shrinks). Layout dirtiness of the
/// list propagates to its parent, so the reserve is always recomputed when
/// the anchor can have changed.
@internal
class SliverTurnReserve extends MultiChildRenderObjectWidget {
  /// Creates a reserve around [children] (the item list and an optional tail).
  const SliverTurnReserve({
    required super.children,
    required this.anchorOf,
    this.anchorId,
    this.anchorConfig = TurnAnchorConfig.standard,
    super.key,
  });

  /// Identity of the pinned anchor item, or `null` when nothing is pinned
  /// (nothing is reserved).
  final Object? anchorId;

  /// Finds where the anchor item is laid out.
  final TurnAnchorResolver anchorOf;

  /// Where the anchor rests and how much room is kept below it.
  final TurnAnchorConfig anchorConfig;

  @override
  RenderSliverTurnStage createRenderObject(BuildContext context) {
    final scope = TurnScrollScope.maybeOf(context);
    return RenderSliverTurnStage(
      topClearance: scope?.topClearance ?? 0,
      bottomClearance: scope?.bottomClearance ?? 0,
      anchorConfig: anchorConfig,
      anchorOf: anchorOf,
      anchorId: anchorId,
      onAttach: scope?.onTurnStageAttach,
      onDetach: scope?.onTurnStageDetach,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSliverTurnStage renderObject,
  ) {
    final scope = TurnScrollScope.maybeOf(context);
    renderObject
      ..topClearance = scope?.topClearance ?? 0
      ..bottomClearance = scope?.bottomClearance ?? 0
      ..anchorConfig = anchorConfig
      ..anchorOf = anchorOf
      ..anchorId = anchorId
      ..onAttach = scope?.onTurnStageAttach
      ..onDetach = scope?.onTurnStageDetach;
  }
}

class _TurnSliverParentData extends SliverPhysicalParentData
    with ContainerParentDataMixin<RenderSliver> {
  double layoutOffset = 0;
}

/// Render object for [SliverTurnStage].
class RenderSliverTurnStage extends RenderSliver
    with
        ContainerRenderObjectMixin<RenderSliver, _TurnSliverParentData>,
        RenderSliverHelpers {
  /// Creates the render sliver.
  RenderSliverTurnStage({
    required double topClearance,
    required double bottomClearance,
    TurnAnchorConfig anchorConfig = TurnAnchorConfig.standard,
    this.onAttach,
    this.onDetach,
    this.anchorOf,
    Object? anchorId,
  }) : _topClearance = topClearance,
       _bottomClearance = bottomClearance,
       _anchorConfig = anchorConfig,
       _anchorId = anchorId;

  /// Computes the minimum scroll extent for a turn stage from [usableExtent],
  /// [anchorExtent], and [anchorConfig].
  static double computeMinExtent({
    required double usableExtent,
    required double anchorExtent,
    TurnAnchorConfig anchorConfig = TurnAnchorConfig.standard,
  }) {
    final base = usableExtent * (1.0 - anchorConfig.alignment);
    final minTrailing = anchorConfig.minTrailingFraction;
    return minTrailing == null
        ? base
        : math.max(base, anchorExtent + usableExtent * minTrailing);
  }

  /// Called when this sliver attaches to the render pipeline.
  void Function(RenderSliverTurnStage stage)? onAttach;

  /// Called when this sliver detaches from the render pipeline.
  void Function(RenderSliverTurnStage stage)? onDetach;

  double _topClearance;

  /// Top viewport clearance in logical pixels.
  double get topClearance => _topClearance;

  set topClearance(double value) {
    if (_topClearance == value) return;
    _topClearance = value;
    markNeedsLayout();
  }

  double _bottomClearance;

  /// Bottom viewport clearance in logical pixels.
  double get bottomClearance => _bottomClearance;

  set bottomClearance(double value) {
    if (_bottomClearance == value) return;
    _bottomClearance = value;
    markNeedsLayout();
  }

  TurnAnchorConfig _anchorConfig;

  /// Anchor positioning and trailing-room configuration.
  TurnAnchorConfig get anchorConfig => _anchorConfig;

  set anchorConfig(TurnAnchorConfig value) {
    if (_anchorConfig == value) return;
    _anchorConfig = value;
    markNeedsLayout();
  }

  /// Finds where the pinned item is laid out when this sliver wraps the item
  /// list ([SliverTurnReserve]). When `null`, the first child is the anchor
  /// ([SliverTurnStage]).
  @internal
  TurnAnchorResolver? anchorOf;

  Object? _anchorId;

  /// Identity of the anchor item when this sliver wraps the item list.
  @internal
  Object? get anchorId => _anchorId;

  set anchorId(Object? value) {
    if (_anchorId == value) return;
    _anchorId = value;
    _reserved = 0;
    _anchorOffset = 0;
    _actualContentExtent = 0;
    _minExtent = 0;
    markNeedsLayout();
  }

  double _actualContentExtent = 0;

  /// Measured extent from the anchor's top to the end of content, before
  /// applying [minExtent].
  double get actualContentExtent => _actualContentExtent;

  double _minExtent = 0;

  /// Last computed minimum scroll extent for this turn.
  double get minExtent => _minExtent;

  double _anchorOffset = 0;

  /// Scroll offset of the anchor's top from this sliver's leading edge (`0`
  /// for [SliverTurnStage]).
  double get anchorOffset => _anchorOffset;

  var _anchorMeasured = false;

  /// Whether the anchor was mounted and measured in the last layout, so
  /// [anchorOffset] is current.
  @internal
  bool get anchorMeasured => _anchorMeasured;

  double _reserved = 0;

  /// Trailing empty space currently reserved below the turn's content.
  ///
  /// Retains the last value while the anchor is scrolled out of cache.
  double get reservedTrailingSpace => _reserved;

  /// Measures the anchor item's top (from this sliver's leading edge) and
  /// height, or `null` when it is not laid out.
  ///
  /// The anchor is either in the list inside this sliver, or, when this
  /// sliver is the viewport's center, in a list that grows upward from the
  /// center: the viewport lays those out first, so either way the anchor's
  /// list is laid out before this is called.
  ({double top, double height})? _measureAnchor() {
    final id = _anchorId;
    final resolve = anchorOf;
    final viewport = parent;
    if (id == null ||
        resolve == null ||
        viewport is! RenderViewport ||
        constraints.growthDirection != GrowthDirection.forward) {
      return null;
    }
    final anchor = resolve(id, viewport);
    if (anchor == null) return null;
    return (
      top: anchor.top - viewport.scrollOffsetOf(this, 0),
      height: anchor.extent,
    );
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    onAttach?.call(this);
  }

  @override
  void detach() {
    onDetach?.call(this);
    super.detach();
  }

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! _TurnSliverParentData) {
      child.parentData = _TurnSliverParentData();
    }
  }

  @override
  void performLayout() {
    final constraints = this.constraints;
    assert(
      constraints.growthDirection == GrowthDirection.forward,
      'SliverTurnStage only supports forward growth direction.',
    );
    final usable = math.max<double>(
      0,
      constraints.viewportMainAxisExtent - _topClearance - _bottomClearance,
    );

    var offset = 0.0;
    var anchorExtent = 0.0;
    var maxPaintExtent = 0.0;
    var childHasVisualOverflow = false;
    var childIndex = 0;

    final cacheStartInParent =
        constraints.scrollOffset + constraints.cacheOrigin;
    final cacheEndInParent =
        cacheStartInParent + constraints.remainingCacheExtent;

    var child = firstChild;
    while (child != null) {
      final beforeOffsetPaintExtent = calculatePaintOffset(
        constraints,
        from: 0,
        to: offset,
      );
      final childScrollOffset = math.max<double>(
        0,
        constraints.scrollOffset - offset,
      );
      final childOverlap = math.max<double>(
        0,
        constraints.overlap - beforeOffsetPaintExtent,
      );
      final childRemainingPaintExtent = math.max<double>(
        0,
        constraints.remainingPaintExtent - beforeOffsetPaintExtent,
      );

      final childCacheStart = math.max<double>(0, cacheStartInParent - offset);
      final childCacheOrigin = math.min<double>(
        0,
        childCacheStart - childScrollOffset,
      );
      final childCacheEnd = math.max(
        childCacheStart,
        cacheEndInParent - offset,
      );
      final childRemainingCacheExtent = math.max(
        childRemainingPaintExtent,
        childCacheEnd - childCacheStart,
      );

      child.layout(
        constraints.copyWith(
          scrollOffset: childScrollOffset,
          overlap: childOverlap,
          precedingScrollExtent: constraints.precedingScrollExtent + offset,
          remainingPaintExtent: childRemainingPaintExtent,
          cacheOrigin: childCacheOrigin,
          remainingCacheExtent: childRemainingCacheExtent,
        ),
        parentUsesSize: true,
      );

      final childGeometry = child.geometry!;
      if (childGeometry.scrollOffsetCorrection != null) {
        geometry = SliverGeometry(
          scrollOffsetCorrection: childGeometry.scrollOffsetCorrection,
        );
        return;
      }

      final parentData = child.parentData! as _TurnSliverParentData
        ..layoutOffset = offset
        ..paintOffset = switch (constraints.axis) {
          Axis.vertical => Offset(0, beforeOffsetPaintExtent),
          Axis.horizontal => Offset(beforeOffsetPaintExtent, 0),
        };

      if (childIndex == 0) {
        anchorExtent = childGeometry.scrollExtent;
      }
      offset += childGeometry.scrollExtent;
      maxPaintExtent += childGeometry.maxPaintExtent;
      childHasVisualOverflow =
          childHasVisualOverflow || childGeometry.hasVisualOverflow;

      child = parentData.nextSibling;
      childIndex++;
    }

    _anchorMeasured = false;
    if (anchorOf == null) {
      // The first child is the anchor and starts this sliver.
      _anchorOffset = 0;
      _actualContentExtent = offset;
      _minExtent = computeMinExtent(
        usableExtent: usable,
        anchorExtent: anchorExtent,
        anchorConfig: _anchorConfig,
      );
      _reserved = math.max(0, _minExtent - _actualContentExtent);
    } else if (_anchorId == null) {
      _anchorOffset = 0;
      _actualContentExtent = offset;
      _minExtent = 0;
      _reserved = 0;
    } else if (_measureAnchor() case final anchor?) {
      _anchorMeasured = true;
      _anchorOffset = anchor.top;
      _actualContentExtent = offset - anchor.top;
      _minExtent = computeMinExtent(
        usableExtent: usable,
        anchorExtent: anchor.height,
        anchorConfig: _anchorConfig,
      );
      _reserved = math.max(0, _minExtent - _actualContentExtent);
    }
    // Otherwise the anchor is not mounted: the last reserve stays.
    final totalScrollExtent = offset + _reserved;

    final paintExtent = math.min(
      calculatePaintOffset(constraints, from: 0, to: totalScrollExtent),
      constraints.remainingPaintExtent,
    );
    final rawCacheExtent = calculateCacheOffset(
      constraints,
      from: 0,
      to: totalScrollExtent,
    );
    final cacheExtent = math.max(
      paintExtent,
      math.min(rawCacheExtent, constraints.remainingCacheExtent),
    );
    final totalMaxPaintExtent = math.max(totalScrollExtent, maxPaintExtent);

    geometry = SliverGeometry(
      scrollExtent: totalScrollExtent,
      paintExtent: paintExtent,
      maxPaintExtent: totalMaxPaintExtent,
      cacheExtent: cacheExtent,
      hasVisualOverflow:
          childHasVisualOverflow ||
          totalScrollExtent > constraints.remainingPaintExtent ||
          constraints.scrollOffset > 0,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    var child = firstChild;
    while (child != null) {
      final parentData = child.parentData! as _TurnSliverParentData;
      if (child.geometry!.visible) {
        context.paintChild(child, offset + parentData.paintOffset);
      }
      child = parentData.nextSibling;
    }
  }

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) {
    var child = lastChild;
    while (child != null) {
      final parentData = child.parentData! as _TurnSliverParentData;
      if (child.geometry!.hitTestExtent > 0) {
        final childPos = childMainAxisPosition(child);
        final isHit = result.addWithAxisOffset(
          paintOffset: parentData.paintOffset,
          mainAxisOffset: childPos,
          crossAxisOffset: 0,
          mainAxisPosition: mainAxisPosition,
          crossAxisPosition: crossAxisPosition,
          hitTest: child.hitTest,
        );
        if (isHit) return true;
      }
      child = parentData.previousSibling;
    }
    return false;
  }

  @override
  double childMainAxisPosition(RenderSliver child) {
    final parentData = child.parentData! as _TurnSliverParentData;
    return switch (constraints.axis) {
      Axis.vertical => parentData.paintOffset.dy,
      Axis.horizontal => parentData.paintOffset.dx,
    };
  }

  @override
  double childScrollOffset(RenderSliver child) =>
      (child.parentData! as _TurnSliverParentData).layoutOffset;

  @override
  void applyPaintTransform(RenderSliver child, Matrix4 transform) {
    (child.parentData! as _TurnSliverParentData).applyPaintTransform(transform);
  }
}

/// Reports a list item's (or a list entry's) laid-out main-axis extent and
/// mounted [RenderBox] directly during layout, with zero `GlobalKey`s or
/// post-frame callbacks.
@internal
class TurnItemExtentObserver extends SingleChildRenderObjectWidget {
  /// Creates an observer for item [itemId].
  const TurnItemExtentObserver({
    required this.itemId,
    required this.onLayout,
    required super.child,
    this.onDetach,
    super.key,
  });

  /// Stable identity of the observed item.
  final Object itemId;

  /// Called during layout with the item's height and [RenderBox].
  final void Function(Object id, double extent, RenderBox box) onLayout;

  /// Called when the item's [RenderBox] detaches from the render tree.
  final void Function(Object id, RenderBox box)? onDetach;

  @override
  RenderTurnItemExtentObserver createRenderObject(BuildContext context) =>
      RenderTurnItemExtentObserver(
        itemId: itemId,
        onLayout: onLayout,
        onDetach: onDetach,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderTurnItemExtentObserver renderObject,
  ) {
    renderObject
      ..itemId = itemId
      ..onLayout = onLayout
      ..onDetach = onDetach;
  }
}

/// Render proxy box for [TurnItemExtentObserver].
@internal
class RenderTurnItemExtentObserver extends RenderProxyBox {
  /// Creates the proxy box.
  RenderTurnItemExtentObserver({
    required Object itemId,
    required this.onLayout,
    this.onDetach,
  }) : _itemId = itemId;

  Object _itemId;

  /// Stable identity of the observed item.
  Object get itemId => _itemId;

  set itemId(Object value) {
    if (_itemId == value) return;
    if (attached) onDetach?.call(_itemId, this);
    _itemId = value;
    markNeedsLayout();
  }

  /// Called during layout with the item's height and [RenderBox].
  void Function(Object id, double extent, RenderBox box) onLayout;

  /// Called when this box detaches from the render tree.
  void Function(Object id, RenderBox box)? onDetach;

  @override
  void performLayout() {
    super.performLayout();
    onLayout(_itemId, size.height, this);
  }

  @override
  void detach() {
    onDetach?.call(_itemId, this);
    super.detach();
  }
}
