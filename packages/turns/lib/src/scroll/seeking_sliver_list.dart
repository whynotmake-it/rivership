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
    renderObject.extentOf = delegate.unbuiltExtent;
  }
}

/// The render object of a [SeekingSliverList].
///
/// Until it seeks, it lays out exactly as [RenderSliverList] does. Seeking
/// keeps three promises:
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

  @override
  void performLayout() {
    final run = _laidOutRun();
    if (run == null) {
      _estimated = false;
    } else {
      childManager
        ..didStartLayout()
        ..setDidUnderflow(false);
      final constraints = this.constraints;
      final start = constraints.scrollOffset + constraints.cacheOrigin;
      final end = start + constraints.remainingCacheExtent;
      final gap = math.max(start - run.end, run.start - end);
      if (gap > constraints.viewportMainAxisExtent) {
        _seek(start, end);
        _estimated = true;
      }
      if (_estimated && _walkToStart(start)) return;
    }
    super.performLayout();
    if (firstChild case final first? when indexOf(first) == 0) {
      _estimated = false;
    }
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
  void _seek(double start, double end) {
    final count = childManager.childCount;
    if (count == 0) return;
    final reported = geometry;
    collectGarbage(childCount, 0);
    if (reported != null &&
        reported.scrollOffsetCorrection == null &&
        end >= reported.scrollExtent) {
      if (!addInitialChild(index: count - 1)) return;
      final last = firstChild!
        ..layout(constraints.asBoxConstraints(), parentUsesSize: true);
      (last.parentData! as SliverMultiBoxAdaptorParentData).layoutOffset = math
          .max(0, reported.scrollExtent - paintExtentOf(last));
      return;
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
    addInitialChild(index: low, layoutOffset: extentOf(0, low));
  }

  /// Lays out children placed by an estimate back toward the first one, and
  /// returns whether that corrected the scroll offset, ending this layout.
  ///
  /// It lays out children before the first until they reach [start], as
  /// [RenderSliverList] does, and all the way to the first child once
  /// [start] is within a viewport of zero. Where the first child lands
  /// anywhere but zero, or any child lands above zero, it moves every child
  /// by the difference and corrects the scroll offset by as much, so the
  /// content stays where it is on screen.
  bool _walkToStart(double start) {
    final childConstraints = constraints.asBoxConstraints();
    final reattach = start <= constraints.viewportMainAxisExtent;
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
    final error = indexOf(first) == 0 ? offset : math.min<double>(0, offset);
    if (error.abs() <= precisionErrorTolerance) return false;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as SliverMultiBoxAdaptorParentData;
      if (data.layoutOffset case final layoutOffset?) {
        data.layoutOffset = layoutOffset - error;
      }
    }
    if (indexOf(first) == 0) _estimated = false;
    geometry = SliverGeometry(scrollOffsetCorrection: -error);
    return true;
  }
}
