import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns/scroll.dart';

/// The size of the screen every fuzzed thread is shown on.
const viewport = Size(400, 600);

/// One frame.
const frame = Duration(milliseconds: 16);

/// How a fuzzed thread is configured. Everything is drawn from the seed.
class Config {
  Config(Random random)
    : bouncing = random.nextBool(),
      holdReadingAt = const [null, 0.0, 0.5, 0.5, 1.0][random.nextInt(5)],
      followBottom = random.nextInt(3) == 0,
      initialAtBottom = random.nextBool(),
      spacing = random.nextBool() ? 0 : 12,
      count = random.nextInt(4) == 0 ? 1500 : 60 + random.nextInt(60),
      prepended = random.nextInt(3) == 0 ? 0 : 10 + random.nextInt(30),
      appended = random.nextInt(3) == 0 ? 0 : 10 + random.nextInt(30);

  final bool bouncing;
  final double? holdReadingAt;
  final bool followBottom;
  final bool initialAtBottom;
  final double spacing;
  final int count;

  /// Rows paged in before and after the thread opened, so both sides of the
  /// viewport's center hold rows whichever end it opened on.
  final int prepended;
  final int appended;

  ScrollPhysics get physics =>
      bouncing ? const BouncingScrollPhysics() : const ClampingScrollPhysics();

  @override
  String toString() =>
      '${bouncing ? 'bouncing' : 'clamping'} hold=$holdReadingAt '
      'follow=$followBottom atBottom=$initialAtBottom spacing=$spacing '
      'count=$count+$prepended+$appended';
}

/// Where a mutation is, relative to the rows on screen.
enum Side { above, below, onScreen }

/// A thread of rows that can change in every way a chat's can: rows resize
/// (with or without the list rebuilding), come, go, get a new identity or a
/// new subtree.
class World {
  World(this.tester, int seed)
    : config = Config(Random(seed)),
      random = Random(seed ^ 0x5eed) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = viewport;
    addTearDown(tester.view.reset);
    addTearDown(controller.dispose);
    final heightRandom = Random(seed ^ 0xbeef);
    for (var i = 0; i < config.count; i++) {
      ids.add(i);
      heights[i] = _randomHeight(heightRandom);
    }
  }

  final WidgetTester tester;
  final Config config;

  /// Picks what mutates. Never read by anything a control run does too.
  final Random random;

  final controller = TurnScrollController();
  final ids = <int>[];
  final heights = <int, double>{};
  final _generations = <int, int>{};
  final _list = ValueNotifier(0);
  final _rows = <int, ValueNotifier<int>>{};
  var _nextId = 100000;
  var _nextOlder = -1;

  /// What the mutations so far were, for a failure's report.
  final log = <String>[];

  ScrollPosition get position => controller.position;
  double get fromTop => position.pixels - position.minScrollExtent;
  double get fromBottom => position.maxScrollExtent - position.pixels;

  static double _randomHeight(Random random) => switch (random.nextInt(10)) {
    0 => 16,
    1 => 420,
    2 => 700,
    _ => 40 + random.nextInt(160).toDouble(),
  };

  ValueNotifier<int> _row(int id) => _rows.putIfAbsent(id, () {
    final notifier = ValueNotifier(0);
    addTearDown(notifier.dispose);
    return notifier;
  });

  Widget _build() => Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: const MediaQueryData(size: viewport),
      child: ValueListenableBuilder(
        valueListenable: _list,
        builder: (context, _, _) {
          final shown = List.of(ids);
          return TurnScrollView(
            controller: controller,
            physics: config.physics,
            initialAtBottom: config.initialAtBottom,
            followBottom: config.followBottom,
            holdReadingAt: config.holdReadingAt,
            itemSpacing: config.spacing,
            itemCount: shown.length,
            itemId: (i) => shown[i],
            itemBuilder: (context, i) => Row(this, shown[i]),
          );
        },
      ),
    ),
  );

  /// Shows the thread, pages in its older and newer rows, and comes to rest.
  Future<void> open() async {
    addTearDown(_list.dispose);
    await tester.pumpWidget(_build());
    await tester.pumpAndSettle();
    final random = Random(config.count);
    if (config.prepended > 0) {
      for (var i = 0; i < config.prepended; i++) {
        ids.insert(0, _nextOlder);
        heights[_nextOlder--] = _randomHeight(random);
      }
      _list.value++;
      await tester.pumpAndSettle();
    }
    if (config.appended > 0) {
      for (var i = 0; i < config.appended; i++) {
        ids.add(config.count + i);
        heights[config.count + i] = _randomHeight(random);
      }
      _list.value++;
      await tester.pumpAndSettle();
    }
  }

  /// Where the rows on screen are, by id, top to bottom.
  Map<int, Rect> onScreen({double reach = 0, double margin = 0}) {
    final rects = <int, Rect>{};
    for (final element in find.byType(Row, skipOffstage: false).evaluate()) {
      final box = element.renderObject! as RenderBox;
      if (!box.attached || !box.hasSize) continue;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      if (rect.bottom + reach + margin > 0 &&
          rect.top - margin < viewport.height) {
        rects[(element.widget as Row).id] = rect;
      }
    }
    return Map.fromEntries(
      rects.entries.toList()..sort((a, b) {
        final byTop = a.value.top.compareTo(b.value.top);
        return byTop != 0 ? byTop : ids.indexOf(a.key) - ids.indexOf(b.key);
      }),
    );
  }

  /// Where the row of [id] is, on screen or not, if it is built.
  Rect? rectOf(int id) {
    final found = find.byKey(ValueKey('row:$id'), skipOffstage: false);
    final elements = found.evaluate();
    if (elements.isEmpty) return null;
    final box = elements.single.renderObject! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// The indices of the first and last rows on screen.
  (int first, int last)? visibleRange({double margin = 0}) {
    // The space after a row is the row's: a row is on screen with it.
    final shown = onScreen(
      reach: config.spacing,
      margin: margin,
    ).keys.map(ids.indexOf).where((i) => i >= 0);
    if (shown.isEmpty) return null;
    return (shown.reduce(min), shown.reduce(max));
  }

  void _resize(int id, double height, {required bool throughList}) {
    heights[id] = height;
    if (throughList) {
      _list.value++;
    } else {
      _row(id).value++;
    }
  }

  double _newHeight(double old) => switch (random.nextInt(8)) {
    0 => 0,
    1 => old + 2400,
    2 => 8,
    3 || 4 => (old * (0.2 + random.nextDouble() * 0.6)).roundToDouble(),
    _ => (old * (1.3 + random.nextDouble() * 2)).roundToDouble() + 10,
  };

  /// Changes rows on [side] of the screen in one of the ways a thread
  /// changes, and returns the indices (before the change) it touched, or
  /// `null` when there is nothing to change there.
  ///
  /// An empty range means rows were added before that index and no row
  /// was touched.
  ///
  /// Rows within [margin] of the screen count as on it: where a scroll may
  /// bring them this frame.
  ({int from, int to, String what})? mutate(Side side, {double margin = 0}) {
    final range = visibleRange(margin: margin);
    if (range == null) return null;
    final (first, last) = range;
    // The rows to pick from, and whether one next to the screen is wanted
    // (in the cache) or any.
    final int from;
    final int to;
    switch (side) {
      case Side.above:
        from = random.nextBool() ? max(0, first - 3) : 0;
        to = first;
      case Side.below:
        from = last + 1;
        to = random.nextBool() ? min(ids.length, last + 4) : ids.length;
      case Side.onScreen:
        from = first;
        to = last + 1;
    }
    final kind = random.nextInt(10);
    // Rows come in at any gap that is not between two rows on screen.
    if (kind < 2 || (to <= from && kind < 6)) {
      final at = switch (side) {
        Side.above => from + random.nextInt(first - from + 1),
        Side.below => from + random.nextInt(to - from + 1),
        Side.onScreen => first + 1 + random.nextInt(max(1, last - first)),
      };
      if (side == Side.onScreen && last == first) return null;
      final n = random.nextInt(6) == 0 ? 30 : 1 + random.nextInt(3);
      for (var i = 0; i < n; i++) {
        heights[_nextId] = _randomHeight(random);
        ids.insert(at, _nextId++);
      }
      _list.value++;
      log.add('insert $n at $at');
      return (from: at, to: at, what: 'insert');
    }
    if (to <= from) return null;
    final index = from + random.nextInt(to - from);
    final id = ids[index];
    switch (kind) {
      case 2 || 3 when ids.length > 40:
        final n = min(
          to - index,
          random.nextInt(6) == 0 ? 30 : 1 + random.nextInt(2),
        );
        log.add('remove ${ids.sublist(index, index + n)} at $index');
        ids.removeRange(index, index + n);
        _list.value++;
        return (from: index, to: index + n, what: 'remove');
      case 4:
        // The same message under a new id, as when a sent message is
        // confirmed by the server.
        heights[_nextId] = random.nextBool()
            ? heights[id]!
            : _newHeight(heights[id]!);
        ids[index] = _nextId++;
        _list.value++;
        log.add('replace $id at $index');
        return (from: index, to: index + 1, what: 'replace');
      case 5:
        // The same message with a new subtree.
        _generations[id] = (_generations[id] ?? 0) + 1;
        if (random.nextBool()) heights[id] = _newHeight(heights[id]!);
        _row(id).value++;
        log.add('remount $id at $index -> ${heights[id]}');
        return (from: index, to: index + 1, what: 'remount');
      default:
        final next = _newHeight(heights[id]!);
        log.add('resize $id at $index ${heights[id]} -> $next');
        _resize(id, next, throughList: random.nextBool());
        return (from: index, to: index + 1, what: 'resize');
    }
  }
}

/// A row of a [World], found by the tests by type.
class Row extends StatelessWidget {
  /// Creates the row of [id].
  Row(this.world, this.id) : super(key: ValueKey('row:$id'));

  /// The thread the row is in.
  final World world;

  /// The row's id.
  final int id;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: world._row(id),
    builder: (context, _, _) => SizedBox(
      key: ValueKey(world._generations[id] ?? 0),
      height: world.heights[id],
    ),
  );
}

/// Scrolls with a mouse wheel.
Future<void> wheel(WidgetTester tester, double dy) async {
  final pointer = TestPointer(1, PointerDeviceKind.mouse)
    ..hover(viewport.center(Offset.zero));
  await tester.sendEventToBinding(pointer.scroll(Offset(0, dy)));
}
