import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:turns/src/scroll/turn_child_delegate.dart';

/// A [SliverList] whose layout costs the same however far it scrolled since
/// the last frame.
///
/// [RenderSliverList] lays out every child between the children it has and
/// the scroll offset it is asked for, so a scrollbar dragged across 10,000
/// messages lays out hundreds of them each frame. This list seeks instead:
/// when the offset is more than a viewport from the children it has, it
/// drops them and starts again at the child its [TurnChildDelegate]'s
/// estimate puts there.
///
/// It works on the offset alone, so every way of scrolling gets it: a
/// scrollbar, a fling, a wheel, a `jumpTo` or an `animateTo`. The scroll
/// position is never touched to seek.
@internal
class SeekingSliverList extends SliverList {
  /// Creates the list.
  const SeekingSliverList({
    required TurnChildDelegate super.delegate,
    super.key,
  });

  @override
  TurnChildDelegate get delegate => super.delegate as TurnChildDelegate;

  @override
  RenderSeekingSliverList createRenderObject(BuildContext context) =>
      RenderSeekingSliverList(
        childManager: context as SliverMultiBoxAdaptorElement,
        extentOf: delegate.unbuiltExtent,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSeekingSliverList renderObject,
  ) {
    renderObject
      .._rememberOffsets()
      ..extentOf = delegate.unbuiltExtent;
  }
}

/// The render object of a [SeekingSliverList].
///
/// Like [RenderSliverList], but offsets are corrected for reflow in the
/// leading cache as well as for errors in a seek. Seeking keeps three
/// promises:
///
/// - **A layout lays out at most a viewport of children it won't show.**
///   Children farther than that from the scroll offset are dropped, and
///   layout starts at the child whose estimated top ([extentOf] the children
///   before it) is at or before the offset: the same estimate the list
///   reports for the children it hasn't laid out.
/// - **The end of the list lands where the list said it was.** Seeking to
///   the end lays out the last child first, ending at the scroll extent the
///   list last reported, so a view that scrolls to its end lands on it
///   exactly, not short of it or past it.
/// - **The start of the list is exact before it is in reach.** Children
///   placed by an estimate carry its error. Once the offset comes within a
///   viewport of the start, the list lays out every child up to the first,
///   puts it at zero, and corrects the scroll offset by the error: what is
///   on screen stays where it is, and the start is off screen when it moves.
@internal
class RenderSeekingSliverList extends RenderSliverList {
  /// Creates the render object.
  RenderSeekingSliverList({
    required super.childManager,
    required this.extentOf,
  });

  /// The estimated extent of the children `[from, to)`: never negative, so it
  /// grows with `to`.
  double Function(int from, int to) extentOf;

  /// Whether the children are placed by an estimate: since a seek, until the
  /// first child is laid out again.
  var _estimated = false;

  // A rebuild hands each index's old offset to its new occupant. Keep the
  // offsets of the actual rows until layout, before Flutter remaps the keys.
  Map<RenderBox, double?>? _beforeRebuild;

  void _rememberOffsets() {
    _beforeRebuild ??= {
      for (var child = firstChild; child != null; child = childAfter(child))
        child: childScrollOffset(child),
    };
  }

  /// A list at most this many viewports long never seeks: laying it out
  /// whole costs no more than a seek, and is exact.
  static const smallListViewports = 4;

  /// How far, in viewports, children placed by an estimate may drift from
  /// it before they are moved back onto it.
  static const driftViewports = 0.5;

  /// The scroll extent the list last reported, or the estimate of it.
  double get _wholeExtent => switch (geometry) {
    final reported? when reported.scrollOffsetCorrection == null =>
      reported.scrollExtent,
    _ => extentOf(0, childManager.childCount),
  };

  @override
  void performLayout() {
    final previous = _beforeRebuild;
    _beforeRebuild = null;
    final run = _laidOutRun();
    if (run == null) _estimated = false;
    if (firstChild != null) {
      childManager
        ..didStartLayout()
        ..setDidUnderflow(false);
      final constraints = this.constraints;
      final start = constraints.scrollOffset + constraints.cacheOrigin;
      final end = start + constraints.remainingCacheExtent;
      final viewport = constraints.viewportMainAxisExtent;
      final gap = run == null ? 0 : math.max(start - run.end, run.start - end);
      if (gap > viewport && _wholeExtent > smallListViewports * viewport) {
        _estimated = _seek(start, end);
      } else if (_correctLeadingCache(previous)) {
        return;
      }
      if (_estimated && firstChild != null && _walkToStart(start)) return;
    }
    super.performLayout();
    if (firstChild case final first? when indexOf(first) == 0) {
      _estimated = false;
    }
  }

  /// [RenderSliverList] lays out from the cache edge. Lay out that prefix
  /// contiguously and measure how far the first visible row would move.
  /// Do this before a large change can evict the row; the list reuses the
  /// layouts. Resizing, inserting and removing rows are the same operation.
  ///
  /// The viewport applies the sign for reverse growth and corrects pixels
  /// before physics sees new dimensions, preserving any drag, fling or bounce.
  bool _correctLeadingCache(Map<RenderBox, double?>? previous) {
    final edge = constraints.scrollOffset;
    if (edge == 0 || constraints.remainingPaintExtent == 0) return false;
    final childConstraints = constraints.asBoxConstraints();
    var next = childScrollOffset(firstChild!);
    var nextIndex = indexOf(firstChild!);
    var prefix = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      // A whole page can move rows beyond the old index range. Resume
      // from the next run as on a seek, without building the gap.
      final index = indexOf(child);
      if (next == null || index != nextIndex) {
        collectGarbage(prefix, 0);
        prefix = 0;
        next = extentOf(0, index);
        _estimated = true;
      }
      final data = child.parentData! as SliverMultiBoxAdaptorParentData;
      final old = previous == null ? data.layoutOffset : previous[child];
      data.layoutOffset = next;
      if (old != null && child.hasSize && old + paintExtentOf(child) > edge) {
        final shift = next - old;
        if (shift.abs() <= precisionErrorTolerance) return false;
        _correctFrom(childAfter(child), shift, previous: previous);
        return true;
      }
      child.layout(childConstraints, parentUsesSize: true);
      next += paintExtentOf(child);
      nextIndex = index + 1;
      prefix++;
    }
    return false;
  }

  /// Where the children are laid out, or `null` when that isn't known (there
  /// are none, or they were reordered since they were laid out).
  ({double start, double end})? _laidOutRun() {
    final first = firstChild;
    final last = lastChild;
    if (first == null || last == null || !last.hasSize) return null;
    final start = childScrollOffset(first);
    final lastStart = childScrollOffset(last);
    if (start == null || lastStart == null) return null;
    return (start: start, end: lastStart + paintExtentOf(last));
  }

  /// Drops every child and starts again from the ones estimated to be in
  /// `[start, end)`.
  ///
  /// Where that includes the end of the list, the last child is laid out
  /// first and ends where this list last said it ends. Elsewhere, layout
  /// starts at the last child whose estimated top is at or before [start],
  /// placed there: a binary search over the estimate, O(log n) estimates.
  ///
  /// Returns whether it placed a child; when it didn't, there are none.
  bool _seek(double start, double end) {
    final count = childManager.childCount;
    if (count == 0) return false;
    final reported = geometry;
    collectGarbage(childCount, 0);
    if (reported != null &&
        reported.scrollOffsetCorrection == null &&
        end >= reported.scrollExtent) {
      if (!addInitialChild(index: count - 1)) return false;
      final last = firstChild!
        ..layout(constraints.asBoxConstraints(), parentUsesSize: true);
      (last.parentData! as SliverMultiBoxAdaptorParentData).layoutOffset = math
          .max(0, reported.scrollExtent - paintExtentOf(last));
      return true;
    }
    var low = 0;
    var high = count - 1;
    while (low < high) {
      final mid = (low + high + 1) >> 1;
      if (extentOf(0, mid) <= start) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return addInitialChild(index: low, layoutOffset: extentOf(0, low));
  }

  /// Lays out children placed by an estimate back toward the first one, and
  /// returns whether that corrected the scroll offset, ending this layout.
  ///
  /// It lays out children before the first until they reach [start], as
  /// [RenderSliverList] does, and all the way to the first child once
  /// [start] is within a viewport of zero. It then corrects where the
  /// children are, moving every child by as much as it corrects the scroll
  /// offset, so the content stays where it is on screen:
  ///
  /// - Having reached the first child, it puts it at zero.
  /// - Otherwise, when the first child laid out has drifted from its
  ///   estimated top by more than [driftViewports], or above zero, it puts
  ///   it back on its estimated top. Each child laid out carries the
  ///   estimate's error for its own extent; the error a scroll back toward
  ///   the start gathers stays under the limit, so reaching the first child
  ///   lays out about a viewport of children however far the list sought.
  bool _walkToStart(double start) {
    final childConstraints = constraints.asBoxConstraints();
    final viewport = constraints.viewportMainAxisExtent;
    final reattach = start <= viewport;
    var first = firstChild!;
    var offset = childScrollOffset(first)!;
    while (indexOf(first) > 0 && (reattach || offset > start)) {
      final child = insertAndLayoutLeadingChild(
        childConstraints,
        parentUsesSize: true,
      );
      if (child == null) break;
      offset -= paintExtentOf(child);
      (child.parentData! as SliverMultiBoxAdaptorParentData).layoutOffset =
          offset;
      first = child;
    }
    final index = indexOf(first);
    final double error;
    if (index == 0) {
      error = offset;
    } else {
      final drift = offset - extentOf(0, index);
      error = offset < 0 || drift.abs() > driftViewports * viewport ? drift : 0;
    }
    if (error.abs() <= precisionErrorTolerance) return false;
    if (index == 0) _estimated = false;
    _correctFrom(firstChild, -error);
    return true;
  }

  /// Move the remaining children and the viewport together, keeping the
  /// run's offsets consistent for the next layout (including seek decisions).
  void _correctFrom(
    RenderBox? first,
    double shift, {
    Map<RenderBox, double?>? previous,
  }) {
    for (var child = first; child != null; child = childAfter(child)) {
      final data = child.parentData! as SliverMultiBoxAdaptorParentData;
      if (previous?[child] ?? data.layoutOffset case final layoutOffset?) {
        data.layoutOffset = layoutOffset + shift;
      }
    }
    geometry = SliverGeometry(scrollOffsetCorrection: shift);
  }
}
