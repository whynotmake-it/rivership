import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';

const _viewport = Size(390, 800);

class _Thread {
  _Thread(this.tester);

  final WidgetTester tester;
  final ids = ValueNotifier<List<String>>([]);
  final heights = <String, double>{};
  final version = ValueNotifier(0);
  final controller = TurnScrollController();

  double topOf(String id) =>
      tester.getTopLeft(find.byKey(ValueKey('box:$id'))).dy;

  void resize(String id, double height) {
    heights[id] = height;
    version.value++;
  }

  Future<void> pump(
    List<String> initial, {
    Object? initialItemId,
    bool initialAtBottom = true,
    bool holdReadingAtBottom = false,
    double? holdReadingAt = 0,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _viewport;
    addTearDown(tester.view.reset);
    addTearDown(controller.dispose);
    ids.value = initial;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: _viewport),
          child: ListenableBuilder(
            listenable: Listenable.merge([ids, version]),
            builder: (context, _) => TurnScrollView(
              controller: controller,
              itemCount: ids.value.length,
              itemId: (i) => ids.value[i],
              initialItemId: initialItemId,
              initialAtBottom: initialAtBottom,
              holdReadingAtBottom: holdReadingAtBottom,
              initialAlignment: 0.25,
              holdReadingAt: holdReadingAt,
              autoScrollMotion: const Motion.instant(),
              itemBuilder: (context, i) {
                final id = ids.value[i];
                return SizedBox(
                  key: ValueKey('box:$id'),
                  height: heights[id] ?? 80,
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets(
    'the reading line can hold an expandable row even when the list fits',
    (tester) async {
      final thread = _Thread(tester);
      const before = ['a', 'b', 'c', 'branch'];
      const after = ['d', 'e', 'f'];
      const folded = [...before, ...after];
      await thread.pump(
        folded,
        initialAtBottom: false,
        holdReadingAtBottom: true,
        holdReadingAt: 0.44,
      );
      final top = thread.topOf('branch');
      thread.ids.value = [
        ...before,
        for (var i = 0; i < 5; i++) 'child$i',
        ...after,
      ];
      await tester.pump();
      expect(thread.topOf('branch'), closeTo(top, 1));
      await tester.pumpAndSettle();
      expect(thread.topOf('branch'), closeTo(top, 1));

      // Now the list scrolls. Expand another row below the reading line.
      thread.controller.jumpTo(thread.controller.position.maxScrollExtent);
      await tester.pumpAndSettle();
      final childTop = thread.topOf('child3');
      thread.resize('e', 200);
      await tester.pumpAndSettle();
      expect(thread.topOf('child3'), closeTo(childTop, 1));

      thread.resize('e', 80);
      thread.ids.value = folded;
      await tester.pumpAndSettle();
      expect(thread.topOf('branch'), closeTo(top, 1));
    },
  );

  testWidgets(
    'scrolled up, what the reader is looking at stays put while messages '
    'around it resize, on either side of the split',
    (tester) async {
      final thread = _Thread(tester);
      await thread.pump([for (var i = 0; i < 80; i++) 'm$i']);

      // Scrolled up into the history, above the split (the newest message).
      await tester.drag(find.byType(TurnScrollView), const Offset(0, 1600));
      await tester.pumpAndSettle();
      // What the reader is looking at: the top message on screen.
      final id =
          [
            for (var i = 0; i < 80; i++) 'm$i',
          ].firstWhere((id) {
            final box = find.byKey(ValueKey('box:$id'));
            return box.evaluate().isNotEmpty && tester.getRect(box).bottom > 0;
          });
      final index = int.parse(id.substring(1));
      final top = thread.topOf(id);

      // An image loads in a message just below it, toward the newest.
      thread.resize('m${index + 2}', 400);
      await tester.pump();
      expect(thread.topOf(id), closeTo(top, 1));

      // A link preview grows the newest message, far below.
      thread.resize('m79', 600);
      await tester.pump();
      expect(thread.topOf(id), closeTo(top, 1));

      // An edit shrinks the message above it, off screen.
      thread.resize('m${index - 1}', 20);
      await tester.pump();
      expect(thread.topOf(id), closeTo(top, 1));
    },
  );

  testWidgets(
    'scrolled up so a photo is cut off at the top, the photo loading does '
    'not push what is under it down',
    (tester) async {
      final thread = _Thread(tester);
      await thread.pump([for (var i = 0; i < 30; i++) 'm$i']);

      // Scroll up and stop with a message cut off by the top edge.
      await tester.drag(find.byType(TurnScrollView), const Offset(0, 470));
      await tester.pumpAndSettle();
      final cutOff =
          [
            for (var i = 0; i < 30; i++) 'm$i',
          ].where((id) {
            final box = find.byKey(ValueKey('box:$id'));
            if (box.evaluate().isEmpty) return false;
            final rect = tester.getRect(box);
            return rect.top < 0 && rect.bottom > 0;
          }).single;
      final below = 'm${int.parse(cutOff.substring(1)) + 4}';
      final reading = thread.topOf(below);

      // Its photo loads and it grows.
      thread.resize(cutOff, 300);
      await tester.pumpAndSettle();
      expect(thread.topOf(below), closeTo(reading, 1));
    },
  );

  testWidgets(
    'initialItemId waits for the page that has it, opens on it, and holds it '
    'while what is around it settles',
    (tester) async {
      final thread = _Thread(tester);
      // The cached replies arrive first; the first unread one is not among
      // them yet.
      await thread.pump([
        for (var i = 0; i < 20; i++) 'm$i',
      ], initialItemId: 'm50');

      // The next page arrives with it.
      thread.ids.value = [for (var i = 0; i < 80; i++) 'm$i'];
      await tester.pumpAndSettle();
      // At its alignment: a quarter of the way down the view.
      final opened = thread.topOf('m50');
      expect(opened, closeTo((_viewport.height - 80) * 0.25, 1));

      // A link preview loads in a reply above it, then one below it.
      thread.resize('m48', 300);
      await tester.pump();
      expect(thread.topOf('m50'), closeTo(opened, 1));
      thread.resize('m51', 300);
      await tester.pump();
      expect(thread.topOf('m50'), closeTo(opened, 1));
    },
  );

  testWidgets(
    'after scrollTo, the item scrolled to stays put while messages above it '
    'on screen resize',
    (tester) async {
      final thread = _Thread(tester);
      await thread.pump([for (var i = 0; i < 80; i++) 'm$i']);

      for (final animate in [true, false]) {
        final target = animate ? 'm30' : 'm55';
        final index = int.parse(target.substring(1));
        unawaited(
          thread.controller.scrollTo(
            target,
            alignment: 0.75,
            animate: animate,
          ),
        );
        await tester.pumpAndSettle();
        final top = thread.topOf(target);

        // A link preview loads in a message above it, on screen.
        thread.resize('m${index - 2}', 300);
        await tester.pump();
        expect(thread.topOf(target), closeTo(top, 1));
      }
    },
  );

  testWidgets(
    'by default the message in the middle of the screen stays put: what '
    'resizes above it grows up, what resizes below it grows down, and a '
    'view that holds nothing lets everything move',
    (tester) async {
      for (final holdReadingAt in [0.5, null]) {
        final thread = _Thread(tester);
        await thread.pump([
          for (var i = 0; i < 80; i++) 'm$i',
        ], holdReadingAt: holdReadingAt);
        await tester.drag(find.byType(TurnScrollView), const Offset(0, 1600));
        await tester.pumpAndSettle();

        // The message in the middle of the screen, and the ones on screen
        // on either side of it.
        final onScreen = [
          for (var i = 0; i < 80; i++)
            if (find.byKey(ValueKey('box:m$i')).evaluate().isNotEmpty)
              (
                id: 'm$i',
                rect: tester.getRect(find.byKey(ValueKey('box:m$i'))),
              ),
        ].where((m) => m.rect.bottom > 0 && m.rect.top < _viewport.height);
        double offCenter(Rect rect) =>
            (rect.center.dy - _viewport.height / 2).abs();
        final middle = onScreen.reduce(
          (a, b) => offCenter(a.rect) <= offCenter(b.rect) ? a : b,
        );
        final index = int.parse(middle.id.substring(1));
        final above = 'm${index - 2}';
        final below = 'm${index + 2}';
        final middleTop = thread.topOf(middle.id);
        final aboveTop = thread.topOf(above);
        final belowTop = thread.topOf(below);

        // A link preview loads above the middle, then below it.
        thread.resize(above, 300);
        await tester.pump();
        thread.resize(below, 300);
        await tester.pump();

        if (holdReadingAt == null) {
          expect(thread.topOf(middle.id), isNot(closeTo(middleTop, 1)));
        } else {
          expect(thread.topOf(middle.id), closeTo(middleTop, 1));
          expect(thread.topOf(above), lessThan(aboveTop - 100));
          expect(thread.topOf(below), closeTo(belowTop, 1));
        }
      }
    },
  );
}
