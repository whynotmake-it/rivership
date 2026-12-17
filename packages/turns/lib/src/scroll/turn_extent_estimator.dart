import 'dart:math' as math;
import 'dart:typed_data';

/// Estimates the scroll extent of runs of items that are not built, from what
/// has been measured so far.
///
/// An item measured before counts for its real height (plus its section
/// header, if it starts a section, and the spacing after it); only items never
/// measured use the mean of the measured ones. Every consumer asks this one
/// object: the sliver delegates (extent of the unbuilt rest of a list), offset
/// estimates for jumps, and the bottom of the list.
///
/// A run of any length is answered in O(log n), and a new measurement or a
/// tail append is recorded in O(log n) using unboxed typed-array Fenwick
/// trees with amortized power-of-two capacity growth rather than walking or
/// reallocating on every append. Only a non-append change of the item set (a
/// prepend, an insert, a removal, a new thread) rebuilds the trees, once, in
/// O(n) at the next query.
class TurnExtentEstimator {
  /// Creates an estimator that falls back to [fallbackItemExtent] until
  /// anything has been measured.
  TurnExtentEstimator({
    this.fallbackItemExtent = 72,
    this.fallbackHeaderExtent = 32,
  });

  /// Item extent assumed before anything is measured.
  double fallbackItemExtent;

  /// Section header extent assumed before any header is measured.
  final double fallbackHeaderExtent;

  var _count = 0;
  var _capacity = 0;
  var _spacing = 0.0;
  var _headerSpacing = 0.0;
  var _stale = true;

  final _itemSum = _Fenwick();
  final _itemCount = _Fenwick();
  final _headerSum = _Fenwick();
  final _headerCount = _Fenwick();

  /// Prefix counts of section starts: `_starts[i]` is how many of the items
  /// before `i` start a section.
  var _starts = Int32List(1);
  var _itemMeasured = Float64List(0);
  var _headerMeasured = Float64List(0);

  /// The owner's item set at the last [sync], to tell an append from any
  /// other change.
  ({int count, Object? first, Object? last, Object shape})? _signature;

  /// Marks the item set as changed: the next query rebuilds from the owner.
  void markStale() => _stale = true;

  /// Whether the next query will rebuild.
  bool get isStale => _stale;

  /// Number of items the estimator was last built for.
  int get count => _count;

  static Float64List _growDoubles(Float64List src, int count, int capacity) {
    final next = Float64List(capacity);
    if (count > 0) next.setRange(0, count, src);
    return next;
  }

  void _ensureCapacity(int needed, {required bool preserve}) {
    if (preserve && needed <= _capacity) return;
    if (!preserve &&
        needed <= _capacity &&
        !(_capacity > 256 && needed * 4 < _capacity)) {
      _itemSum.reset(_capacity, preserve: false);
      _itemCount.reset(_capacity, preserve: false);
      _headerSum.reset(_capacity, preserve: false);
      _headerCount.reset(_capacity, preserve: false);
      _starts[0] = 0;
      return;
    }
    var nextCap = needed <= 0
        ? 0
        : (preserve && _capacity > 0 ? _capacity : 16);
    while (nextCap < needed) {
      nextCap *= 2;
    }
    _capacity = nextCap;
    _itemSum.reset(nextCap, preserve: preserve);
    _itemCount.reset(nextCap, preserve: preserve);
    _headerSum.reset(nextCap, preserve: preserve);
    _headerCount.reset(nextCap, preserve: preserve);

    final nextStarts = Int32List(nextCap + 1);
    if (preserve && _count > 0) nextStarts.setRange(0, _count + 1, _starts);
    _starts = nextStarts;
    _itemMeasured = preserve
        ? _growDoubles(_itemMeasured, _count, nextCap)
        : Float64List(nextCap);
    _headerMeasured = preserve
        ? _growDoubles(_headerMeasured, _count, nextCap)
        : Float64List(nextCap);
  }

  /// Rebuilds from the owner's measurements.
  ///
  /// [extentOf] and [headerExtentOf] return what was measured for an item id
  /// (or `null`); [isSectionStart] says which items carry a header.
  void rebuild({
    required int count,
    required Object Function(int index) itemId,
    required double spacing,
    required double? Function(Object id) extentOf,
    double? Function(Object id)? headerExtentOf,
    bool Function(int index)? isSectionStart,
    double headerSpacing = 0,
  }) {
    _count = count;
    _spacing = spacing;
    _headerSpacing = headerSpacing;
    _ensureCapacity(count, preserve: false);
    if (count == 0) {
      _stale = false;
      return;
    }
    _populateRange(
      0,
      count,
      itemId: itemId,
      extentOf: extentOf,
      headerExtentOf: headerExtentOf,
      isSectionStart: isSectionStart,
      incremental: false,
    );
    if (_itemCount.total > 0) {
      _itemSum.build(_capacity);
      _itemCount.build(_capacity);
    }
    if (_headerCount.total > 0) {
      _headerSum.build(_capacity);
      _headerCount.build(_capacity);
    }
    _stale = false;
  }

  /// Incrementally appends items `[count, newCount)` when the prefix
  /// `[0, count)` and spacings are unchanged.
  void append({
    required int newCount,
    required Object Function(int index) itemId,
    required double? Function(Object id) extentOf,
    double? Function(Object id)? headerExtentOf,
    bool Function(int index)? isSectionStart,
  }) {
    assert(!_stale, 'Cannot append to a stale TurnExtentEstimator.');
    assert(newCount >= _count, 'newCount must be >= current count.');
    if (newCount <= _count) return;
    _ensureCapacity(newCount, preserve: true);
    _populateRange(
      _count,
      newCount,
      itemId: itemId,
      extentOf: extentOf,
      headerExtentOf: headerExtentOf,
      isSectionStart: isSectionStart,
      incremental: true,
    );
    _count = newCount;
  }

  void _populateRange(
    int from,
    int to, {
    required Object Function(int index) itemId,
    required double? Function(Object id) extentOf,
    required double? Function(Object id)? headerExtentOf,
    required bool Function(int index)? isSectionStart,
    required bool incremental,
  }) {
    for (var i = from; i < to; i++) {
      final id = itemId(i);
      final start = isSectionStart?.call(i) ?? false;
      _starts[i + 1] = _starts[i] + (start ? 1 : 0);
      _recordSlot(
        i,
        extentOf(id),
        _itemMeasured,
        _itemSum,
        _itemCount,
        incremental: incremental,
      );
      _recordSlot(
        i,
        start ? headerExtentOf?.call(id) : null,
        _headerMeasured,
        _headerSum,
        _headerCount,
        incremental: incremental,
      );
    }
  }

  static void _recordSlot(
    int index,
    double? extent,
    Float64List measured,
    _Fenwick sumTree,
    _Fenwick countTree, {
    required bool incremental,
  }) {
    if (extent != null && !extent.isNaN) {
      measured[index] = extent;
      if (incremental) {
        sumTree.add(index, extent);
        countTree.add(index, 1);
      } else {
        sumTree.setLeaf(index, extent);
        countTree.setLeaf(index, 1);
      }
    } else {
      measured[index] = double.nan;
    }
  }

  bool _setExtent(
    int index,
    double extent,
    Float64List measured,
    _Fenwick sumTree,
    _Fenwick countTree,
  ) {
    if (_stale || index < 0 || index >= _count || extent.isNaN) return false;
    final before = measured[index];
    if (before == extent) return false;
    measured[index] = extent;
    final had = !before.isNaN;
    sumTree.add(index, had ? extent - before : extent);
    if (!had) countTree.add(index, 1);
    return true;
  }

  /// Keeps the estimate in step with its owner's items: items added only at
  /// the end are appended, and any other change of the items, or of [shape]
  /// (whatever else sets their slots, such as spacing), marks it stale.
  ///
  /// [keepsPrefix] is the owner's own check that an append left the items
  /// before it alone, given their previous count.
  void sync({
    required int count,
    required Object Function(int index) itemId,
    required Object shape,
    required double? Function(Object id) extentOf,
    double? Function(Object id)? headerExtentOf,
    bool Function(int index)? isSectionStart,
    bool Function(int previousCount)? keepsPrefix,
  }) {
    final next = (
      count: count,
      first: count == 0 ? null : itemId(0),
      last: count == 0 ? null : itemId(count - 1),
      shape: shape,
    );
    final prev = _signature;
    if (prev == next) return;
    _signature = next;
    if (prev != null &&
        !_stale &&
        prev.count > 0 &&
        count > prev.count &&
        prev.shape == next.shape &&
        prev.first == next.first &&
        itemId(prev.count - 1) == prev.last &&
        (keepsPrefix?.call(prev.count) ?? true)) {
      append(
        newCount: count,
        itemId: itemId,
        extentOf: extentOf,
        headerExtentOf: headerExtentOf,
        isSectionStart: isSectionStart,
      );
      return;
    }
    markStale();
  }

  /// Records what item [id], built at index [hint], measured (its section
  /// header's extent with [isHeader]), or marks the estimate stale when [id]
  /// is no longer there: an insert or a removal moved it.
  void record(
    Object id,
    int? hint,
    double extent, {
    required Object Function(int index) itemId,
    bool isHeader = false,
  }) {
    if (_stale) return;
    if (hint == null || hint >= _count || itemId(hint) != id) {
      markStale();
      return;
    }
    if (isHeader) {
      setHeaderExtent(hint, extent);
    } else {
      setItemExtent(hint, extent);
    }
  }

  /// Records a measured item extent. Returns whether it changed anything.
  bool setItemExtent(int index, double extent) =>
      _setExtent(index, extent, _itemMeasured, _itemSum, _itemCount);

  /// Records a measured section header extent. Returns whether it changed
  /// anything.
  bool setHeaderExtent(int index, double extent) =>
      _setExtent(index, extent, _headerMeasured, _headerSum, _headerCount);

  /// Mean of the measured item extents.
  double get meanItemExtent {
    final n = _itemCount.total;
    return n == 0 ? fallbackItemExtent : _itemSum.total / n;
  }

  /// Mean of the measured section header extents.
  double get meanHeaderExtent {
    final n = _headerCount.total;
    return n == 0 ? fallbackHeaderExtent : _headerSum.total / n;
  }

  /// The extent of the item at [index]: measured, or the mean.
  double itemExtentAt(int index) {
    if (index >= 0 && index < _count) {
      final measured = _itemMeasured[index];
      if (!measured.isNaN) return measured;
    }
    return meanItemExtent;
  }

  /// What the section header above the item at [index] adds (header plus the
  /// gap below it), or `0` when the item starts no section.
  double headerExtraAt(int index) {
    if (index < 0 || index >= _count || _starts[index + 1] == _starts[index]) {
      return 0;
    }
    final measured = _headerMeasured[index];
    return (measured.isNaN ? meanHeaderExtent : measured) + _headerSpacing;
  }

  /// The scroll extent of the items `[from, to)`: each item's header (if it
  /// starts a section), its own extent and the spacing after it.
  double rangeExtent(int from, int to) {
    final start = from.clamp(0, _count);
    final end = to.clamp(start, _count);
    final n = end - start;
    if (n == 0) return 0;
    final measured = _itemCount.range(start, end);
    final extents =
        _itemSum.range(start, end) + (n - measured) * meanItemExtent;
    final starts = _starts[end] - _starts[start];
    var headers = 0.0;
    if (starts > 0) {
      final measuredHeaders = _headerCount.range(start, end);
      headers =
          _headerSum.range(start, end) +
          (starts - measuredHeaders) * meanHeaderExtent +
          starts * _headerSpacing;
    }
    return extents + headers + n * _spacing;
  }
}

/// A Fenwick (binary indexed) tree over unboxed doubles (exact for integer
/// counts up to 2^53 as well): point updates and prefix sums in O(log n).
class _Fenwick {
  var _tree = Float64List(1);
  double total = 0;

  void reset(int capacity, {required bool preserve}) {
    if (!preserve) {
      total = 0;
      if (_tree.length == capacity + 1) {
        _tree.fillRange(0, _tree.length, 0);
      } else {
        _tree = Float64List(capacity + 1);
      }
      return;
    }
    final oldCap = _tree.length - 1;
    if (capacity <= oldCap) return;
    final next = Float64List(capacity + 1);
    if (oldCap > 0) {
      next.setRange(0, oldCap + 1, _tree);
      for (var bit = oldCap * 2; bit <= capacity; bit *= 2) {
        next[bit] = total;
      }
    }
    _tree = next;
  }

  void setLeaf(int index, double value) {
    total += value;
    _tree[index + 1] = value;
  }

  void build(int capacity) {
    for (var i = 1; i <= capacity; i++) {
      final parent = i + (i & -i);
      if (parent <= capacity) _tree[parent] += _tree[i];
    }
  }

  void add(int index, double delta) {
    total += delta;
    for (var i = index + 1; i < _tree.length; i += i & -i) {
      _tree[i] += delta;
    }
  }

  double _prefix(int end) {
    var sum = 0.0;
    for (var i = math.min(end, _tree.length - 1); i > 0; i -= i & -i) {
      sum += _tree[i];
    }
    return sum;
  }

  /// Sum over `[from, to)`.
  double range(int from, int to) => _prefix(to) - _prefix(from);
}
