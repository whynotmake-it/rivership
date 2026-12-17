import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:turns/src/scroll/turn_child_delegate.dart';
import 'package:turns/src/scroll/turn_scroll_controller.dart';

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
/// [RenderSliverList] lays out from its first child, so whatever changes size
/// before the rows on screen pushes them. This list holds one row where it is
/// instead (see [TurnHold]): it measures how far that row would move and
/// moves the scroll offset as far, in the same layout. It does so on every
/// layout, whatever the scroll position is doing: at rest, under a finger,
/// in a fling or a bounce.
///
/// Seeking keeps three more promises:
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

  // A rebuild hands each index's old offset to its new occupant. Keep the
  // offsets of the actual rows until layout, before Flutter remaps the keys.
  Map<RenderBox, double?>? _beforeRebuild;

  /// The row a correction was just made for.
  RenderBox? _held;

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
    final again = _held;
    _held = null;
    if (firstChild == null) {
      super.performLayout();
      return;
    }
    childManager
      ..didStartLayout()
      ..setDidUnderflow(false);
    final constraints = this.constraints;
    final start = constraints.scrollOffset + constraints.cacheOrigin;
    final end = start + constraints.remainingCacheExtent;
    final viewport = constraints.viewportMainAxisExtent;
    final run = _laidOutRun();
    // After a rebuild the offsets are those of other rows: nothing to tell a
    // jump by.
    final gap = run == null || previous != null
        ? 0.0
        : math.max(start - run.end, run.start - end);

    // Put the rows where they are, as far as that is known. Then move the
    // scroll offset as far as that moved the row to hold: one correction,
    // whatever moved the row.
    RenderBox? held;
    var heldTop = 0.0;
    if (gap > viewport && _wholeExtent > smallListViewports * viewport) {
      _seek(start, end);
      // Nothing is left of what was on screen: the row the seek put there
      // is the one to hold.
      held = firstChild;
      if (held != null) heldTop = _topOf(held, childScrollOffset(held)!);
    } else {
      // The pass after a correction holds the same row: by now it is where
      // it was put.
      held = again != null && again.parent == this && previous == null
          ? again
          : _rowToHold(previous);
      if (held != null) {
        heldTop = _topOf(
          held,
          previous == null ? childScrollOffset(held)! : previous[held]!,
        );
      }
      if (held != null || previous != null) _settle(held);
    }
    if (firstChild != null) _walkToStart(start);
    if (held != null) {
      final shift = _topOf(held, childScrollOffset(held)!) - heldTop;
      if (shift.abs() > precisionErrorTolerance) {
        _held = held;
        geometry = SliverGeometry(scrollOffsetCorrection: shift);
        return;
      }
    }
    super.performLayout();
  }

  /// Whether the rows run down the screen, not up it from the viewport's
  /// center.
  bool get _down =>
      applyGrowthDirectionToAxisDirection(
        constraints.axisDirection,
        constraints.growthDirection,
      ) ==
      AxisDirection.down;

  /// The scroll offset of the top of [row], laid out at [offset]: a row is
  /// always held by its top, as a row that grows grows down the screen.
  double _topOf(RenderBox row, double offset) =>
      _down ? offset : offset + paintExtentOf(row);

  /// The row to hold where it is on screen, picked from where the rows were
  /// before this layout.
  ///
  /// With a reading line, that is the row [TurnHold] describes. Without one
  /// it is the first row to reach into the viewport: only what changes off
  /// screen is made up for.
  RenderBox? _rowToHold(
    Map<RenderBox, double?>? previous,
  ) {
    final constraints = this.constraints;
    if (constraints.remainingPaintExtent == 0) return null;
    final edge = constraints.scrollOffset;
    final hold = switch (RenderAbstractViewport.maybeOf(this)) {
      RenderViewport(offset: final TurnScrollPosition position) =>
        position.readingHold,
      _ => null,
    };
    double? was(RenderBox child) =>
        previous == null ? childScrollOffset(child) : previous[child];
    final down = _down;

    if (hold?.item case final item?) {
      // An item of the other list is held by that list.
      RenderObject? row = item;
      while (row != null && row.parent != this) {
        row = row.parent;
      }
      if (row is! RenderBox || was(row) == null || !row.hasSize) return null;
      return row;
    }

    if (hold == null) {
      if (edge == 0) return null;
      for (var child = firstChild; child != null; child = childAfter(child)) {
        final offset = was(child);
        if (offset != null &&
            child.hasSize &&
            offset + paintExtentOf(child) > edge) {
          return child;
        }
      }
      return null;
    }

    // Where the viewport starts for this list, and so where a row is on
    // screen. The line is this list's to hold when it is past where the
    // list starts: rows of a list the line is before grow away from it.
    final viewport = constraints.viewportMainAxisExtent;
    final start = viewport - constraints.remainingPaintExtent;
    if ((down ? hold.line : viewport - hold.line) < start) return null;
    final origin = start - edge;
    RenderBox? reading;
    RenderBox? across;
    var readingDistance = double.infinity;
    var readingTop = double.infinity;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final offset = was(child);
      if (offset == null || !child.hasSize) continue;
      final extent = paintExtentOf(child);
      final top = down
          ? origin + offset
          : viewport - (origin + offset + extent);
      final bottom = top + extent;
      if (bottom <= hold.top) continue;
      if (top < hold.top) {
        across = child;
        continue;
      }
      if (top >= hold.bottom) continue;
      final distance = top > hold.line
          ? top - hold.line
          : bottom > hold.line
          ? 0.0
          : hold.line - bottom;
      if (distance > readingDistance ||
          (distance == readingDistance && top >= readingTop)) {
        continue;
      }
      reading = child;
      readingDistance = distance;
      readingTop = top;
    }
    // A list that starts on screen coming up from the center has the other
    // list's rows below it: those start on screen.
    if (!down && start > viewport - hold.bottom) across = null;
    return reading ?? across;
  }

  /// Lays out the rows there are, one after the other from where the first
  /// is. Rows resizing, coming and going are the same thing here: a rebuild
  /// leaves each row with the offset another had.
  ///
  /// A whole page coming in can leave the rows in two runs. The one with
  /// [keep] stays, or else the first: the rows before it are dropped and it
  /// resumes from its estimate as on a seek, the rows after it are dropped
  /// for [RenderSliverList] to build what comes next.
  void _settle(RenderBox? keep) {
    final childConstraints = constraints.asBoxConstraints();
    var next = childScrollOffset(firstChild!);
    var nextIndex = indexOf(firstChild!);
    var run = 0;
    var kept = keep == null;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final index = indexOf(child);
      if (next != null && run > 0) {
        // Rows that came in between two built ones are built, as long as
        // the two could still be within reach of each other.
        var built = 0.0;
        while (nextIndex < index && built <= constraints.remainingCacheExtent) {
          final row = insertAndLayoutChild(
            childConstraints,
            after: childBefore(child),
            parentUsesSize: true,
          );
          if (row == null) break;
          (row.parentData! as SliverMultiBoxAdaptorParentData).layoutOffset =
              next;
          final extent = paintExtentOf(row);
          next = next! + extent;
          built += extent;
          nextIndex++;
          run++;
        }
      }
      if (next == null || index != nextIndex) {
        if (kept && run > 0) {
          collectGarbage(0, childCount - run);
          return;
        }
        collectGarbage(run, 0);
        run = 0;
        next = extentOf(0, index);
      }
      (child.parentData! as SliverMultiBoxAdaptorParentData).layoutOffset =
          next;
      child.layout(childConstraints, parentUsesSize: true);
      next += paintExtentOf(child);
      nextIndex = index + 1;
      kept |= child == keep;
      run++;
    }
  }

  /// Where the children are laid out, or `null` when that isn't known (there
  /// are none, or they were reordered since they were laid out).
  ({double start, double end})? _laidOutRun() {
    final first = firstChild;
    if (first == null) return null;
    final start = childScrollOffset(first);
    if (start == null) return null;
    // Rows that just came in at the end are not laid out yet.
    for (var last = lastChild; last != null; last = childBefore(last)) {
      final lastStart = childScrollOffset(last);
      if (last.hasSize && lastStart != null) {
        return (start: start, end: lastStart + paintExtentOf(last));
      }
    }
    return null;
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
    if (!addInitialChild(index: low, layoutOffset: extentOf(0, low))) {
      return false;
    }
    firstChild!.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    return true;
  }

  /// Lays out children back toward the first one, and puts them where they
  /// are known to be. Until the first child is laid out, where the others
  /// are is an estimate: a row that isn't built may have any size.
  ///
  /// It lays out children before the first until they reach [start], and
  /// all the way to the first child once [start] is within a viewport of
  /// zero. [RenderSliverList] would do the first itself, and correct the
  /// scroll offset on its own when they don't fit. Then:
  ///
  /// - Having reached the first child, it puts it at zero.
  /// - Otherwise, when the first child laid out has drifted from its
  ///   estimated top by more than [driftViewports], or above zero, it puts
  ///   it back on its estimated top. Each child laid out carries the
  ///   estimate's error for its own extent; the error a scroll back toward
  ///   the start gathers stays under the limit, so reaching the first child
  ///   lays out about a viewport of children however far the list sought.
  ///
  /// Every child moves by as much, and the row this layout holds with them:
  /// the scroll offset follows it, so what is on screen stays where it is.
  void _walkToStart(double start) {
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
    if (error.abs() <= precisionErrorTolerance) return;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as SliverMultiBoxAdaptorParentData;
      data.layoutOffset = data.layoutOffset! - error;
    }
  }
}
