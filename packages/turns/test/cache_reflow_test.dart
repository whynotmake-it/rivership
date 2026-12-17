import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns/scroll.dart';

const _viewport = Size(400, 600);
const _frame = Duration(milliseconds: 16);

/// The rows can relayout independently of the list, like loading embeds.
class _Thread {
  _Thread(this.tester) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _viewport;
    addTearDown(tester.view.reset);
    addTearDown(controller.dispose);
  }

  final WidgetTester tester;
  final controller = TurnScrollController();
  final _heights = <int, ValueNotifier<double>>{};

  ValueNotifier<double> height(int id) => _heights.putIfAbsent(id, () {
    final height = ValueNotifier<double>(120);
    addTearDown(height.dispose);
    return height;
  });

  Rect row(int id) =>
      tester.getRect(find.byKey(ValueKey('row:$id'), skipOffstage: false));

  double get distance =>
      controller.position.maxScrollExtent - controller.position.pixels;

  Future<void> show({
    int first = 0,
    int end = 60,
    bool initialAtBottom = false,
    bool followBottom = false,
    bool shiftWithBottomEdge = false,
    double topPadding = 0,
    ScrollPhysics physics = const BouncingScrollPhysics(),
  }) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(size: _viewport),
        child: TurnScrollView(
          key: ObjectKey(this),
          controller: controller,
          physics: physics,
          initialAtBottom: initialAtBottom,
          followBottom: followBottom,
          shiftWithBottomEdge: shiftWithBottomEdge,
          padding: EdgeInsets.only(top: topPadding),
          itemCount: end - first,
          itemId: (i) => first + i,
          itemSpacing: 0,
          scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
          itemBuilder: (context, i) {
            final id = first + i;
            return ValueListenableBuilder(
              valueListenable: height(id),
              builder: (context, h, _) =>
                  SizedBox(key: ValueKey('row:$id'), height: h),
            );
          },
        ),
      ),
    ),
  );
}

void main() {
  for (final physics in const [
    BouncingScrollPhysics(),
    ClampingScrollPhysics(),
  ]) {
    testWidgets(
      'at the bottom, earlier messages resize without moving the newest '
      'or following new messages ($physics)',
      (tester) async {
        final thread = _Thread(tester);
        await thread.show(physics: physics);
        thread.controller.jumpTo(thread.controller.position.maxScrollExtent);
        await tester.pumpAndSettle();
        final newest = thread.row(59);
        expect(newest.bottom, _viewport.height);

        for (final h in [24.0, 168.0, 56.0, 120.0]) {
          expect(thread.row(49).bottom, lessThan(0));
          thread.height(49).value = h;
          await tester.pump(_frame);
          expect(thread.row(59), newest);
          expect(thread.distance, 0);
        }

        // A visible message above the newest changes too.
        thread.height(58).value *= 2;
        await tester.pump();
        expect(thread.row(59), newest);
        // The newest itself grows down, and the next page goes below it.
        thread.height(59).value *= 2;
        await tester.pump();
        expect(thread.row(59).top, newest.top);
        await thread.show(physics: physics, end: 75);
        await tester.pumpAndSettle();
        expect(thread.row(59).top, newest.top);
        expect(thread.distance, greaterThan(0));
      },
    );

    testWidgets(
      'cached resizes leave every frame of a fling and its landing intact '
      '($physics)',
      (tester) async {
        Future<List<double>> fling({required bool resize}) async {
          final thread = _Thread(tester);
          await thread.show(physics: physics);
          thread.controller.jumpTo(
            thread.controller.position.maxScrollExtent - 520,
          );
          await tester.pumpAndSettle();
          await tester.fling(
            find.byType(Scrollable),
            const Offset(0, -180),
            2200,
          );
          await tester.pump();

          // Sample a message that stays on screen, including the return
          // spring on iOS. Comparing only the final offset misses the jumps.
          final tops = <double>[];
          var bounced = false;
          for (var frame = 0; frame < 64; frame++) {
            if (resize && frame % 4 == 2) {
              expect(thread.row(49).bottom, lessThan(0));
              thread.height(49).value = frame % 8 == 2 ? 24 : 168;
            }
            await tester.pump(_frame);
            bounced |= thread.distance < 0;
            tops.add(thread.row(56).top);
          }
          expect(bounced, physics is BouncingScrollPhysics);
          await tester.pumpAndSettle();
          expect(thread.distance, closeTo(0, 0.5));
          return tops;
        }

        final control = await fling(resize: false);
        final actual = await fling(resize: true);
        for (final (frame, top) in actual.indexed) {
          expect(top, closeTo(control[frame], 0.5), reason: 'frame $frame');
        }
      },
    );
  }

  testWidgets('the finger controls motion on either side of the split, '
      'even if neither scroll extent changes', (tester) async {
    for (final reverse in [false, true]) {
      final thread = _Thread(tester);
      await thread.show(initialAtBottom: reverse, followBottom: true);
      final position = thread.controller.position;
      thread.controller.jumpTo(position.minScrollExtent + 30 * 120);
      await tester.pumpAndSettle();

      final finger = await tester.startGesture(
        tester.getCenter(find.byType(Scrollable)),
      );
      await finger.moveBy(const Offset(0, -50));
      await tester.pump();
      final before = thread.row(32);
      expect(thread.row(27).bottom, lessThan(0));
      expect(thread.row(37).top, greaterThan(_viewport.height));

      // One embed grows as another shrinks. The total height says nothing
      // about where the items between the two are.
      thread.height(27).value += 80;
      thread.height(37).value -= 80;
      const drag = Offset(0, -40);
      await finger.moveBy(drag);
      await tester.pump();
      expect(thread.row(32), before.shift(drag));
      await finger.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a cached embed can grow beyond the cache and collapse '
      'without displacing the message under a resting finger', (tester) async {
    final thread = _Thread(tester);
    await thread.show();
    thread.controller.jumpTo(thread.controller.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(Scrollable)),
    );
    await tester.pump();
    final before = thread.row(56);
    for (final h in [2400.0, 60.0]) {
      expect(thread.row(49).bottom, lessThan(0));
      thread.height(49).value = h;
      await tester.pump();
      expect(thread.row(56), before);
    }
    await finger.up();
  });

  testWidgets('moving the bottom edge and turning following on and off '
      'still recognize the bottom after a cache correction', (tester) async {
    final thread = _Thread(tester);
    await thread.show(shiftWithBottomEdge: true);
    thread.controller.jumpTo(thread.controller.position.maxScrollExtent);
    await tester.pumpAndSettle();

    // The composer takes up more room just as an earlier embed collapses
    // and the latest reply grows. The reader was and still is at the bottom.
    final smaller = Size(_viewport.width, _viewport.height - 100);
    tester.view.physicalSize = smaller;
    thread.height(49).value /= 2;
    thread.height(59).value += 80;
    await tester.pump();
    expect(thread.row(59).bottom, smaller.height);

    await thread.show(followBottom: true);
    await thread.show(followBottom: true, end: 61);
    await tester.pumpAndSettle();
    final newest = thread.row(60);
    expect(newest.bottom, closeTo(smaller.height, 0.5));
    await thread.show(end: 61);
    thread.height(59).value *= 2;
    await tester.pump();
    expect(thread.row(60).top, closeTo(newest.top, 0.5));
    await thread.show(end: 62);
    await tester.pumpAndSettle();
    expect(thread.row(60).top, closeTo(newest.top, 0.5));
  });

  testWidgets('a page moving the center during a pull past the bottom '
      'preserves the stretch, then following resumes on release', (
    tester,
  ) async {
    final thread = _Thread(tester);
    Future<void> page({int first = 0, int end = 60}) => thread.show(
      first: first,
      end: end,
      topPadding: 64,
      followBottom: true,
    );

    await page();
    thread.controller.jumpTo(thread.controller.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(Scrollable)),
    );
    await finger.moveBy(const Offset(0, -100));
    await tester.pump();
    final stretched = thread.row(59);
    expect(thread.distance, lessThan(0));

    // The first prepend moves zero from the top spacer to the first
    // original message. A cached embed changes on the same frame.
    thread.height(49).value *= 2;
    await page(first: -15);
    expect(thread.row(59), stretched);
    await finger.up();
    await tester.pumpAndSettle();
    expect(thread.distance, closeTo(0, 0.5));

    await page(first: -15, end: 62);
    await tester.pumpAndSettle();
    expect(thread.row(61).bottom, closeTo(_viewport.height, 0.5));
  });

  testWidgets('a short page starts at the top, then a page of history '
      'and a page of new messages obey the chosen follow policy', (
    tester,
  ) async {
    for (final initialAtBottom in [false, true]) {
      for (final followBottom in [false, true]) {
        final thread = _Thread(tester);
        Future<void> page(int first, int end) => thread.show(
          first: first,
          end: end,
          initialAtBottom: initialAtBottom,
          followBottom: followBottom,
        );
        await page(0, 3);
        await tester.pumpAndSettle();
        final top = thread.row(0).top;
        thread.height(1).value += 100;
        await tester.pump();
        expect(thread.row(0).top, top);
        await page(-20, 3);
        await tester.pumpAndSettle();
        final newest = thread.row(2);
        expect(newest.bottom, closeTo(_viewport.height, 0.5));
        // It just became scrollable without a drag or an idle transition.
        thread.height(1).value += 40;
        await tester.pumpAndSettle();
        expect(thread.row(2), newest);
        await page(-20, 6);
        await tester.pumpAndSettle();
        if (followBottom) {
          expect(thread.row(5).bottom, closeTo(_viewport.height, 0.5));
        } else {
          expect(thread.row(2), newest);
        }
      }
    }
  });
}
