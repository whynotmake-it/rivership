import 'dart:ui';

import 'package:coil/coil.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/select_harness.dart';

class _Demo extends StatefulWidget {
  const _Demo({this.firstDate});

  final DateTime? firstDate;

  @override
  State<_Demo> createState() => _DemoState();
}

class _DemoState extends State<_Demo> {
  DateTime? picked = DateTime(2026, 11, 14);

  @override
  Widget build(BuildContext context) => Center(
    child: CoilCalendar(
      selected: picked,
      firstDate: widget.firstDate,
      onSelected: (day) => setState(() => picked = day),
    ),
  );
}

DateTime? _picked(WidgetTester tester) =>
    tester.state<_DemoState>(find.byType(_Demo)).picked;

void main() {
  testWidgets('shows the selected month and picks a tapped day', (
    tester,
  ) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(tier: CoilTier.pointer, home: const _Demo()),
    );
    expect(find.text('November 2026'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('14').first).flagsCollection.isSelected,
      Tristate.isTrue,
    );
    await tester.tap(find.text('20').first);
    await tester.pumpAndSettle();
    expect(_picked(tester), DateTime(2026, 11, 20));
  });

  testWidgets('the arrows move a day and turn the page past the month', (
    tester,
  ) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(tier: CoilTier.pointer, home: const _Demo()),
    );
    // Tab past the title and the two month buttons onto the grid.
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_picked(tester), DateTime(2026, 12, 5));
    expect(find.text('December 2026'), findsOneWidget);
  });

  testWidgets('PageUp turns back a month, Shift+PageUp a year', (
    tester,
  ) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(tier: CoilTier.pointer, home: const _Demo()),
    );
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsOneWidget);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    await tester.pumpAndSettle();
    expect(find.text('October 2025'), findsOneWidget);
  });

  testWidgets('days before firstDate cannot be picked', (tester) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.pointer,
        home: _Demo(firstDate: DateTime(2026, 11, 10)),
      ),
    );
    await tester.tap(find.text('9').last);
    await tester.pumpAndSettle();
    expect(_picked(tester), DateTime(2026, 11, 14));
    await tester.tap(find.bySemanticsLabel('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('hover follows the clickable day and month, including corners', (
    tester,
  ) async {
    useScreen(tester, TestScreen.desktop);
    DateTime? picked;
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.pointer,
        home: Center(
          child: SizedBox(
            width: 380,
            child: CoilCalendar(
              selected: DateTime(2026, 11, 14),
              firstDate: DateTime(2026, 10),
              isDisabled: (day) => day.day == 11,
              onSelected: (day) => picked = day,
            ),
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    addTearDown(mouse.removePointer);
    Future<void> check(Offset position, String? label) async {
      await mouse.moveTo(position);
      await tester.pumpAndSettle();
      if (label != null) {
        expect(
          CoilHoverItem.isActiveOf(tester.element(find.text(label).first)),
          isTrue,
        );
      } else {
        for (final item in find.byType(CoilHoverItem).evaluate()) {
          expect(CoilHoverRegion.maybeOf(item)?.activeIndex, isNull);
        }
      }
      await mouse.down(position);
      await mouse.up();
      await tester.pumpAndSettle();
    }

    final tue = tester.getRect(
      find.bySemanticsLabel('Tuesday, November 10, 2026'),
    );
    await check(tue.topRight + const Offset(-1, 1), '10');
    expect(picked, DateTime(2026, 11, 10));
    picked = null;
    await check(tue.topRight + const Offset(1, 1), null);
    expect(picked, isNull);
    await check(Offset(tester.getRect(_grid()).left + 0.5, tue.center.dy), '9');
    expect(picked, DateTime(2026, 11, 9));

    await tester.tap(find.bySemanticsLabel('November 2026'));
    await tester.pumpAndSettle();
    final oct = tester.getRect(find.bySemanticsLabel('October 2026'));
    await check(oct.topLeft + const Offset(1, -1), null);
    await check(oct.topLeft + const Offset(1, 1), 'Oct');
    expect(find.text('October 2026'), findsOneWidget);
  });

  pagingTests();
  snapTests();
  sizingTests();
  titleTests();
  monthViewTests();
}

/// The days' scroll view: the six rows in view.
Finder _grid() => find.byType(CustomScrollView).first;

/// The calendar's days, laid out in the grid (the weeks scrolled out of view
/// are built too, a month's rows at a time).
Finder _days() =>
    find.descendant(of: _grid(), matching: find.byType(CoilHoverItem));

void pagingTests() {
  testWidgets('a swipe on touch turns the month, and back', (tester) async {
    useScreen(tester, TestScreen.phone);
    await tester.pumpWidget(testApp(tier: CoilTier.touch, home: const _Demo()));
    final grid = _grid();
    await tester.fling(grid, const Offset(0, -200), 600);
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    await tester.fling(grid, const Offset(0, 200), 600);
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    // A day in the month the swipe landed on picks.
    await tester.tap(find.text('20').first);
    await tester.pumpAndSettle();
    expect(_picked(tester), DateTime(2026, 11, 20));
  });

  testWidgets('the page follows the finger and a short drag springs back', (
    tester,
  ) async {
    useScreen(tester, TestScreen.phone);
    await tester.pumpWidget(testApp(tier: CoilTier.touch, home: const _Demo()));
    final grid = _grid();
    final before = tester.getTopLeft(find.text('14').first);
    final gesture = await tester.startGesture(tester.getCenter(grid));
    await gesture.moveBy(const Offset(0, -20));
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump();
    expect(
      tester.getTopLeft(find.text('14').first).dy,
      lessThan(before.dy - 30),
    );
    // Slowly back a little, then let go: not past half a month, no fling.
    await tester.pump(const Duration(seconds: 1));
    await gesture.moveBy(const Offset(0, 10));
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(tester.getTopLeft(find.text('14').first), before);
  });

  testWidgets('a mouse drag on the pointer tier does not page', (
    tester,
  ) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(tier: CoilTier.pointer, home: const _Demo()),
    );
    await tester.fling(
      _grid(),
      const Offset(0, -200),
      1000,
      deviceKind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('a trackpad swipe pages', (tester) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(tier: CoilTier.pointer, home: const _Demo()),
    );
    final gesture = await tester.createGesture(
      kind: PointerDeviceKind.trackpad,
    );
    await gesture.panZoomStart(tester.getCenter(_grid()));
    for (var i = 0; i < 10; i++) {
      await gesture.panZoomUpdate(
        tester.getCenter(_grid()),
        pan: Offset(0, -20.0 * (i + 1)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.panZoomEnd();
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
  });

  testWidgets('the buttons and keys turn the page after a swipe', (
    tester,
  ) async {
    useScreen(tester, TestScreen.phone);
    await tester.pumpWidget(testApp(tier: CoilTier.touch, home: const _Demo()));
    await tester.fling(_grid(), const Offset(0, -200), 600);
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('January 2027'), findsOneWidget);
    // Title, the arrows, then the grid.
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    // Down from the 1st of December's focus start, then pick.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_picked(tester), DateTime(2026, 12, 8));
  });

  testWidgets('a swipe stops at firstDate', (tester) async {
    useScreen(tester, TestScreen.phone);
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.touch,
        home: _Demo(firstDate: DateTime(2026, 11, 10)),
      ),
    );
    await tester.fling(_grid(), const Offset(0, 250), 1000);
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets(
    'paging months plays no haptic, a tapped day plays one on iOS',
    (tester) async {
      final played = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            played.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      useScreen(tester, TestScreen.phone);
      await tester.pumpWidget(
        testApp(tier: CoilTier.touch, home: const _Demo()),
      );
      await tester.fling(_grid(), const Offset(0, -200), 200);
      await tester.pumpAndSettle();
      expect(find.text('December 2026'), findsOneWidget);
      expect(played, isEmpty);
      await tester.tap(find.text('15').first);
      await tester.pumpAndSettle();
      expect(played, ['HapticFeedbackType.selectionClick']);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'a tap on a day ticks; Enter picks silently',
    (tester) async {
      final played = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            played.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final picked = <DateTime>[];
      useScreen(tester, TestScreen.phone);
      await tester.pumpWidget(
        testApp(
          tier: CoilTier.touch,
          home: Center(
            child: CoilCalendar(
              selected: DateTime(2026, 11, 14),
              autofocus: true,
              onSelected: picked.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('20').first);
      await tester.pumpAndSettle();
      expect(picked, [DateTime(2026, 11, 20)]);
      expect(played, isNotEmpty);

      played.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(picked, hasLength(2));
      expect(played, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}

/// The month the title names, as (year, month).
({int year, int month}) _titleMonth(WidgetTester tester) {
  const names = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July', //
    'August', 'September', 'October', 'November', 'December',
  ];
  final title = tester.widget<Text>(
    find
        .descendant(
          of: find.byType(CoilCalendar),
          matching: find.textContaining(RegExp(r'^[A-Z][a-z]+ \d{4}$')),
        )
        .first,
  );
  final parts = title.data!.split(' ');
  return (year: int.parse(parts[1]), month: names.indexOf(parts[0]) + 1);
}

/// Whether the first of the title's month is in the top row of the days,
/// whose top is the grid's top: the days rest on a month boundary.
bool _restsOnMonth(WidgetTester tester) {
  final grid = tester.getRect(_grid());
  final row = grid.height / 6;
  final title = _titleMonth(tester);
  final first = find.descendant(
    of: _grid(),
    matching: find.bySemanticsLabel(
      RegExp(
        '${const [
          'January', 'February', 'March', 'April', 'May', 'June', 'July', //
          'August', 'September', 'October', 'November', 'December',
        ][title.month - 1]} 1, ${title.year}\$',
      ),
    ),
  );
  if (first.evaluate().length != 1) return false;
  final cell = tester.getRect(first);
  return (cell.top - grid.top).abs() < 0.5 && (cell.height - row).abs() < 0.5;
}

void snapTests() {
  testWidgets('a strong fling coasts several months and rests on a month, '
      'and a day there picks', (tester) async {
    useScreen(tester, TestScreen.phone);
    await tester.pumpWidget(testApp(tier: CoilTier.touch, home: const _Demo()));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(_restsOnMonth(tester), isTrue);

    await tester.fling(_grid(), const Offset(0, -200), 3000);
    // It carries on in the direction it was flung until it stops: no
    // recoil, and nothing is left in motion afterwards.
    var last = scroll.position.pixels;
    for (var i = 0; i < 300 && tester.binding.hasScheduledFrame; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(scroll.position.pixels, greaterThanOrEqualTo(last));
      last = scroll.position.pixels;
    }
    await tester.pumpAndSettle();
    final title = _titleMonth(tester);
    expect(
      (title.year - 2026) * 12 + title.month - 11,
      greaterThanOrEqualTo(3),
    );
    expect(_restsOnMonth(tester), isTrue);

    await tester.tap(find.text('15').first);
    await tester.pumpAndSettle();
    expect(_picked(tester), DateTime(title.year, title.month, 15));
  });

  testWidgets('a drag let go in the middle of a month settles on the nearest', (
    tester,
  ) async {
    useScreen(tester, TestScreen.phone);
    await tester.pumpWidget(testApp(tier: CoilTier.touch, home: const _Demo()));
    final row = tester.getSize(_grid()).height / 6;

    Future<void> dragSlowly(double rows) async {
      final gesture = await tester.startGesture(tester.getCenter(_grid()));
      // Past the touch slop, then the rest of the way.
      await gesture.moveBy(const Offset(0, -20));
      await gesture.moveBy(Offset(0, 20 - rows * row));
      // Held still: no velocity to carry it.
      await tester.pump(const Duration(seconds: 1));
      await gesture.up();
      await tester.pumpAndSettle();
    }

    // A little: back to November. Most of the way: on to December.
    await dragSlowly(1);
    expect(_titleMonth(tester), (year: 2026, month: 11));
    expect(_restsOnMonth(tester), isTrue);
    await dragSlowly(4);
    expect(_titleMonth(tester), (year: 2026, month: 12));
    expect(_restsOnMonth(tester), isTrue);
  });

  testWidgets('a mouse wheel moves a month a notch, and notches add up', (
    tester,
  ) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(tier: CoilTier.pointer, home: const _Demo()),
    );
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      pointer.hover(tester.getCenter(_grid())),
    );
    Future<void> notch(double dy) async {
      await tester.sendEventToBinding(pointer.scroll(Offset(0, dy)));
    }

    // One notch is far less than a month, and doesn't spring back.
    await notch(53);
    await tester.pumpAndSettle();
    expect(_titleMonth(tester), (year: 2026, month: 12));
    expect(_restsOnMonth(tester), isTrue);
    // Three more before the spring has settled: three more months.
    for (var i = 0; i < 3; i++) {
      await notch(53);
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pumpAndSettle();
    expect(_titleMonth(tester), (year: 2027, month: 3));
    expect(_restsOnMonth(tester), isTrue);
    // And back.
    await notch(-53);
    await tester.pumpAndSettle();
    expect(_titleMonth(tester), (year: 2027, month: 2));
    expect(_restsOnMonth(tester), isTrue);
  });
}

void sizingTests() {
  for (final (width, scale) in const [
    (220.0, 1.0),
    (260.0, 2.0),
    (320.0, 2.0),
    (380.0, 1.0),
  ]) {
    testWidgets('fits $width px at text scale $scale', (tester) async {
      useScreen(tester, TestScreen.phone);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(
        testApp(
          tier: CoilTier.touch,
          home: Center(
            child: SizedBox(
              width: width,
              child: CoilCalendar(
                selected: DateTime(2026, 9, 23),
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      final calendar = tester.getRect(find.byType(CoilCalendar));
      expect(calendar.width, width);
      // Square days, no taller than the cell's extent at this scale: the
      // rows follow the columns inside the focus-ring inset.
      final day = tester.getSize(_days().first);
      expect(day.width, moreOrLessEquals(day.height, epsilon: 0.05));
      expect(day.height, lessThanOrEqualTo(44 - 22 + 22 * scale + 0.01));
      // The six weeks fit inside the calendar.
      expect(
        tester.getRect(_days().at(41)).bottom,
        lessThanOrEqualTo(calendar.bottom + 0.01),
      );
    });
  }

  testWidgets('cells grow with the text scale on the pointer tier', (
    tester,
  ) async {
    useScreen(tester, TestScreen.desktop);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      testApp(tier: CoilTier.pointer, home: const _Demo()),
    );
    final day = tester.getSize(_days().first);
    // 36 at 1×; the 20 px line box doubles.
    expect(day.height, greaterThan(50));
    expect(
      tester.getSize(find.byType(CoilCalendar)).width,
      greaterThanOrEqualTo(day.width * 7),
    );
  });

  for (final tier in CoilTier.values) {
    testWidgets('a wide space centers the calendar with square days '
        '(${tier.name})', (tester) async {
      tester.view
        ..devicePixelRatio = 2
        ..physicalSize = const Size(1000, 1000) * 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        testApp(
          tier: tier,
          home: Center(
            child: SizedBox(
              width: 800,
              child: CoilCalendar(
                selected: DateTime(2026, 11, 14),
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      final natural = switch (tier) {
        CoilTier.pointer => 36.0,
        CoilTier.touch => 44.0,
      };
      final grid = tester.getRect(_grid());
      // At most 30 % past the natural cell, and centered in the 800.
      expect(grid.width, lessThanOrEqualTo(natural * 1.3 * 7 + 8));
      expect(grid.center.dx, moreOrLessEquals(500, epsilon: 0.5));
      // Every day's cell (its tap area) is square, and its fill is too.
      for (final cell in _cells().evaluate().take(7)) {
        final size = tester.getSize(find.byWidget(cell.widget));
        expect(size.width, moreOrLessEquals(size.height, epsilon: 0.05));
      }
      final fill = tester.getSize(_days().first);
      expect(fill.width, moreOrLessEquals(fill.height, epsilon: 0.05));
    });
  }

  testWidgets('every point of the grid picks a day', (tester) async {
    useScreen(tester, TestScreen.phone);
    DateTime? picked;
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.touch,
        home: Center(
          child: SizedBox(
            width: 380,
            child: CoilCalendar(
              selected: DateTime(2026, 11, 14),
              onSelected: (day) => picked = day,
            ),
          ),
        ),
      ),
    );
    final grid = tester.getRect(_grid());
    final cells = <RenderObject>{
      for (final cell in _cells().evaluate())
        tester.renderObject(
          find
              .descendant(
                of: find.byWidget(cell.widget),
                matching: find.byType(Listener),
              )
              .first,
        ),
    };
    // Every point, edges and the focus ring's inset included, hits a cell.
    var misses = 0;
    for (var y = grid.top + 0.5; y < grid.bottom; y += 1) {
      for (var x = grid.left + 0.5; x < grid.right; x += 1) {
        final result = HitTestResult();
        RendererBinding.instance.hitTestInView(
          result,
          Offset(x, y),
          tester.view.viewId,
        );
        if (!result.path.any((entry) => cells.contains(entry.target))) {
          misses++;
        }
      }
    }
    expect(misses, 0);

    // A real tap in a cell's corner, outside its fill, picks its day; so
    // does one in the inset at the grid's edge.
    final cell = tester.getRect(
      find.byWidget(_cells().evaluate().elementAt(19).widget),
    );
    for (final corner in [
      cell.topLeft + const Offset(1, 1),
      cell.bottomRight - const Offset(1, 1),
    ]) {
      picked = null;
      await tester.tapAt(corner);
      await tester.pumpAndSettle();
      expect(picked, DateTime(2026, 11, 14));
    }
    picked = null;
    await tester.tapAt(Offset(grid.left + 0.5, cell.center.dy));
    await tester.pumpAndSettle();
    // November 2026 starts on a Sunday: Monday the 9th leads row three.
    expect(picked, DateTime(2026, 11, 9));
  });
}

/// Each day's whole cell, the area that takes its tap.
Finder _cells() => find.descendant(
  of: _grid(),
  matching: find.byWidgetPredicate(
    (widget) => widget.runtimeType.toString() == '_Day',
  ),
);

/// A calendar for the month view's tests, picking into `picked`.
class _MonthsDemo extends StatefulWidget {
  const _MonthsDemo({
    this.firstDate,
    this.lastDate,
    this.direction = TextDirection.ltr,
  });

  final DateTime? firstDate;
  final DateTime? lastDate;
  final TextDirection direction;

  @override
  State<_MonthsDemo> createState() => _MonthsDemoState();
}

class _MonthsDemoState extends State<_MonthsDemo> {
  DateTime? picked = DateTime(2026, 11, 14);

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: widget.direction,
    child: Center(
      child: CoilCalendar(
        selected: picked,
        firstDate: widget.firstDate,
        lastDate: widget.lastDate,
        onSelected: (day) => setState(() => picked = day),
      ),
    ),
  );
}

/// The month view's scroll of years.
Finder _years() => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget.runtimeType.toString() == 'CalendarMonthView',
  ),
  matching: find.byType(CustomScrollView),
);

/// The years whose months are in view, as numbers.
List<int> _visibleYears(WidgetTester tester) {
  final list = tester.getRect(_years());
  final januaries = find.descendant(
    of: _years(),
    matching: find.bySemanticsLabel(RegExp(r'^January \d+$')),
  );
  return [
    for (final element in januaries.evaluate())
      if (list.overlaps(
        tester.getRect(find.byElementPredicate((e) => e == element)),
      ))
        int.parse(
          tester
              .getSemantics(find.byElementPredicate((e) => e == element))
              .label
              .split(' ')
              .last,
        ),
  ];
}

bool _enabledMonth(WidgetTester tester, String label) =>
    tester
        .getSemantics(find.bySemanticsLabel(label).last)
        .flagsCollection
        .isEnabled ==
    Tristate.isTrue;

void titleTests() {
  testWidgets('the title follows the month in the middle mid-swipe', (
    tester,
  ) async {
    useScreen(tester, TestScreen.phone);
    await tester.pumpWidget(testApp(tier: CoilTier.touch, home: const _Demo()));
    final grid = _grid();
    final row = tester.getSize(grid).height / 6;
    final gesture = await tester.startGesture(tester.getCenter(grid));
    var moved = 0.0;
    Future<void> moveTo(double rows) async {
      const steps = 10;
      final step = (rows - moved) * row / steps;
      for (var i = 0; i < steps; i++) {
        await gesture.moveBy(Offset(0, -step));
        await tester.pump(const Duration(milliseconds: 16));
      }
      moved = rows;
      await tester.pump(const Duration(milliseconds: 300));
    }

    // Past the slop and December's first row is still below the middle of
    // the grid: November.
    await gesture.moveBy(const Offset(0, -kTouchSlop - 1));
    moved = (kTouchSlop + 1) / row;
    await moveTo(1.5);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('December 2026'), findsNothing);
    // Once it passes the middle, with the finger still down: December.
    await moveTo(3.6);
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('November 2026'), findsNothing);
    // Back under: November again.
    await moveTo(1.8);
    expect(find.text('November 2026'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
  });

  testWidgets('the title blur-fades between months', (tester) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(tier: CoilTier.pointer, home: const _Demo()),
    );
    await tester.tap(find.bySemanticsLabel('Next month'));
    // Halfway through the page turn both titles are in the switcher, the
    // old one leaving.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('December 2026'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('December 2026'),
        matching: find.byType(CoilBlurFade),
      ),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsNothing);
  });
}

void monthViewTests() {
  testWidgets('the title zooms out to the months, and a month zooms back', (
    tester,
  ) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(tier: CoilTier.pointer, home: const _MonthsDemo()),
    );
    final title = find.bySemanticsLabel('November 2026');
    expect(
      tester.getSemantics(title).flagsCollection.isExpanded,
      Tristate.isFalse,
    );
    expect(find.semantics.byLabel('Saturday, November 14, 2026'), findsOne);
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(_years(), findsOneWidget);
    // The shown month's year opens, the month fully in view.
    final list = tester.getRect(_years());
    final month = tester.getRect(find.bySemanticsLabel('November 2026').last);
    expect(list.intersect(month), month);
    // The picked month reads as selected.
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('November 2026').last)
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    // The days take no taps, focus or semantics while hidden.
    expect(find.semantics.byLabel('Saturday, November 14, 2026'), findsNothing);

    await tester.tap(find.bySemanticsLabel('October 2026'));
    await tester.pumpAndSettle();
    expect(_years(), findsNothing);
    expect(find.text('October 2026'), findsOneWidget);
    await tester.tap(find.text('31').first);
    expect(
      tester.state<_MonthsDemoState>(find.byType(_MonthsDemo)).picked,
      DateTime(2026, 10, 31),
    );
  });

  testWidgets('the month view pages through the years', (tester) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(tier: CoilTier.pointer, home: const _MonthsDemo()),
    );
    await tester.tap(find.bySemanticsLabel('November 2026'));
    await tester.pumpAndSettle();
    expect(_visibleYears(tester), [2026]);
    // A swipe scrolls back a year, and the title's year follows.
    await tester.fling(_years(), const Offset(0, 200), 600);
    await tester.pumpAndSettle();
    expect(_visibleYears(tester), [2025]);
    expect(find.text('2025'), findsOneWidget);
    // The arrows turn a year at a time too.
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.bySemanticsLabel('Next year'));
      await tester.pumpAndSettle();
    }
    expect(_visibleYears(tester), [2030]);
    await tester.tap(find.bySemanticsLabel('June 2030'));
    await tester.pumpAndSettle();
    expect(find.text('June 2030'), findsOneWidget);
  });

  testWidgets('a fling in the month view coasts to a year boundary', (
    tester,
  ) async {
    useScreen(tester, TestScreen.phone);
    await tester.pumpWidget(
      testApp(tier: CoilTier.touch, home: const _MonthsDemo()),
    );
    await tester.tap(find.bySemanticsLabel('November 2026'));
    await tester.pumpAndSettle();
    await tester.fling(_years(), const Offset(0, -250), 3000);
    await tester.pumpAndSettle();
    final years = _visibleYears(tester);
    expect(years, hasLength(1));
    expect(years.single, greaterThan(2026));
    // The year's January is in the top row, on the view's top, and the
    // title names the year.
    final view = tester.getRect(_years());
    final january = tester.getRect(
      find.bySemanticsLabel('January ${years.single}'),
    );
    expect(january.top, moreOrLessEquals(view.top, epsilon: 0.5));
    expect(find.text('${years.single}'), findsOneWidget);
    // A month picked there zooms back into its days.
    await tester.tap(find.bySemanticsLabel('June ${years.single}'));
    await tester.pumpAndSettle();
    expect(find.text('June ${years.single}'), findsOneWidget);
  });

  testWidgets('the months title names only the year, and goes back to the '
      'month the days left', (tester) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(tier: CoilTier.pointer, home: const _MonthsDemo()),
    );
    await tester.tap(find.bySemanticsLabel('November 2026'));
    await tester.pumpAndSettle();
    // The year shows once, as the title, which says where it goes back to.
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('November 2026'), findsNothing);
    var title = tester.getSemantics(find.bySemanticsLabel('2026'));
    expect(title.hint, contains('November 2026'));
    expect(title.flagsCollection.isExpanded, Tristate.isTrue);
    // Two years back, the title follows, and takes the days to November.
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.bySemanticsLabel('Previous year'));
      await tester.pumpAndSettle();
    }
    expect(find.text('2024'), findsOneWidget);
    expect(find.text('2026'), findsNothing);
    title = tester.getSemantics(find.bySemanticsLabel('2024'));
    expect(title.hint, contains('November 2024'));
    await tester.tap(find.bySemanticsLabel('2024'));
    await tester.pumpAndSettle();
    expect(_years(), findsNothing);
    expect(find.text('November 2024'), findsOneWidget);
    expect(find.text('2024'), findsNothing);
  });

  testWidgets('firstDate and lastDate bound the years and months', (
    tester,
  ) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.pointer,
        home: _MonthsDemo(
          firstDate: DateTime(2026, 11, 10),
          lastDate: DateTime(2027, 2, 15),
        ),
      ),
    );
    // Open it from the keyboard: Tab onto the title, then Enter.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    // Only the bounded years exist: 2026 and 2027.
    expect(find.bySemanticsLabel('December 2025'), findsNothing);
    expect(find.bySemanticsLabel('January 2028'), findsNothing);
    expect(_visibleYears(tester), isNotEmpty);
    expect(_visibleYears(tester).every((y) => y == 2026 || y == 2027), isTrue);
    expect(_enabledMonth(tester, 'October 2026'), isFalse);
    expect(_enabledMonth(tester, 'December 2026'), isTrue);
    // A dimmed month takes no tap.
    await tester.tap(find.bySemanticsLabel('October 2026'));
    await tester.pumpAndSettle();
    expect(_years(), findsOneWidget);
    // On to the last year's page.
    await tester.tap(find.bySemanticsLabel('Next year'));
    await tester.pumpAndSettle();
    expect(_enabledMonth(tester, 'February 2027'), isTrue);
    expect(_enabledMonth(tester, 'March 2027'), isFalse);
    // The keyboard stops at the ends.
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('February 2027'), findsOneWidget);
  });

  testWidgets('keys: arrows, PageUp/PageDown, Enter and Escape', (
    tester,
  ) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(tier: CoilTier.pointer, home: const _MonthsDemo()),
    );
    // Tab onto the title and open it with Enter.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_years(), findsOneWidget);
    // Escape goes back to the days and keeps the month.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_years(), findsNothing);
    expect(find.text('November 2026'), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(_years(), findsOneWidget);
    // November → December → March → March a year back → April.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_years(), findsNothing);
    expect(find.text('April 2026'), findsOneWidget);
    // The grid has the keyboard again: Enter picks a day there.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(
      tester.state<_MonthsDemoState>(find.byType(_MonthsDemo)).picked?.month,
      4,
    );
  });

  testWidgets('right to left, the months and the arrows mirror', (
    tester,
  ) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.pointer,
        home: const _MonthsDemo(direction: TextDirection.rtl),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    final jan = tester.getCenter(find.bySemanticsLabel('January 2026'));
    final feb = tester.getCenter(find.bySemanticsLabel('February 2026'));
    expect(jan.dx, greaterThan(feb.dx));
    // Left is forward in right-to-left.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    // The title stays at the start: the right edge.
    final calendar = tester.getRect(find.byType(CoilCalendar));
    expect(
      tester.getRect(find.text('December 2026')).right,
      greaterThan(calendar.center.dx),
    );
  });

  for (final width in const [260.0, 320.0]) {
    testWidgets('the month view fits $width px at text scale 2', (
      tester,
    ) async {
      useScreen(tester, TestScreen.phone);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(
        testApp(
          tier: CoilTier.touch,
          home: Center(
            child: SizedBox(
              width: width,
              child: CoilCalendar(
                selected: DateTime(2026, 9, 14),
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      // The title fits next to the arrows (an overflow fails the test).
      await tester.tap(find.bySemanticsLabel('September 2026'));
      await tester.pumpAndSettle();
      expect(_years(), findsOneWidget);
      final list = tester.getRect(_years());
      expect(list.width, lessThanOrEqualTo(width));
      final sep = tester.getRect(find.bySemanticsLabel('September 2026').last);
      expect(sep.width, greaterThan(0));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('reduced motion zooms with a fade only', (tester) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: testApp(tier: CoilTier.pointer, home: const _MonthsDemo()),
      ),
    );
    await tester.tap(find.bySemanticsLabel('November 2026'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    // No scale: every transform in the zoom is the identity.
    final scales = tester
        .widgetList<Transform>(
          find.ancestor(of: _years(), matching: find.byType(Transform)),
        )
        .map((t) => t.transform.getMaxScaleOnAxis());
    expect(scales, everyElement(1));
    await tester.pumpAndSettle();
  });
}
