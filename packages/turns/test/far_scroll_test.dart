import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns/scroll.dart';

/// However far one frame scrolls, the view lays out about a screen of
/// messages, and what it shows stays one unbroken conversation.
void main() {
  const viewport = Size(400, 800);
  const count = 10000;
  const spacing = 8.0;

  /// Heights that vary, and grow along the conversation, so an estimate
  /// from the messages measured so far is off in both directions.
  double heightOf(int i) => 40.0 + (i * 37) % 90 + i ~/ 500;

  Future<({TurnScrollController controller, List<int> builtPerFrame})> pump(
    WidgetTester tester, {
    bool atNewest = true,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = viewport;
    addTearDown(tester.view.reset);
    final controller = TurnScrollController();
    addTearDown(controller.dispose);
    final builtPerFrame = <int>[0];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: viewport),
          child: RawScrollbar(
            controller: controller,
            thumbVisibility: true,
            interactive: true,
            thickness: 12,
            minThumbLength: 40,
            child: TurnScrollView(
              controller: controller,
              itemCount: count,
              itemId: (i) => i,
              itemSpacing: spacing,
              initialItemId: atNewest ? null : 0,
              initialAtBottom: atNewest,
              itemBuilder: (context, i) {
                builtPerFrame.last++;
                return SizedBox(
                  key: ValueKey(i),
                  height: heightOf(i),
                  child: Text('$i'),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (controller: controller, builtPerFrame: builtPerFrame);
  }

  /// The messages on screen, top to bottom, with where they are.
  List<({int id, Rect rect})> onScreen(WidgetTester tester) {
    final shown =
        [
              for (final element in find.byType(SizedBox).evaluate())
                if (element.widget.key case ValueKey<int>(:final value))
                  (
                    id: value,
                    rect: tester.getRect(find.byKey(ValueKey(value))),
                  ),
            ]
            .where((m) => m.rect.bottom > 0 && m.rect.top < viewport.height)
            .toList()
          ..sort((a, b) => a.id.compareTo(b.id));
    return shown;
  }

  /// However far a frame scrolled, it builds a few screens of messages at
  /// most: the ones it shows, the cache around them, and the ones it lays
  /// out to reach the start of the list.
  void expectAboutAScreen(WidgetTester tester, int built, String when) {
    expect(built, lessThanOrEqualTo(4 * onScreen(tester).length), reason: when);
  }

  /// The messages on screen are consecutive and each sits right under the
  /// one before it: no gap, no overlap, nothing out of order.
  void expectUnbroken(WidgetTester tester, String when) {
    final shown = onScreen(tester);
    expect(shown, isNotEmpty, reason: when);
    for (var i = 1; i < shown.length; i++) {
      expect(shown[i].id, shown[i - 1].id + 1, reason: when);
      expect(
        shown[i].rect.top,
        moreOrLessEquals(shown[i - 1].rect.bottom + spacing),
        reason: '$when: ${shown[i].id} under ${shown[i - 1].id}',
      );
    }
  }

  testWidgets('dragging the scrollbar thumb from the newest message to the '
      'first and back lays out about a screen a frame, shows an unbroken '
      'conversation throughout, and lands on each end', (tester) async {
    final (:controller, :builtPerFrame) = await pump(tester);
    final position = controller.position;
    expect(onScreen(tester).last.id, count - 1);

    // The thumb rests at the bottom of the track.
    final drag = await tester.startGesture(
      Offset(viewport.width - 6, viewport.height - 20),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    Future<void> frame(String when) async {
      builtPerFrame.add(0);
      await tester.pump(const Duration(milliseconds: 16));
      expectUnbroken(tester, when);
      expectAboutAScreen(tester, builtPerFrame.last, when);
    }

    for (var i = 0; i < 80; i++) {
      await drag.moveBy(const Offset(0, -10));
      await frame('dragging up, frame $i');
    }
    expect(position.pixels, moreOrLessEquals(position.minScrollExtent));
    expect(onScreen(tester).first.id, 0);
    expect(tester.getRect(find.byKey(const ValueKey(0))).top, 0);

    // Past the end of the track, as a hand does.
    for (var i = 0; i < 90; i++) {
      await drag.moveBy(const Offset(0, 10));
      await frame('dragging down, frame $i');
    }
    await drag.up();
    await tester.pumpAndSettle();
    expectUnbroken(tester, 'back at the bottom');
    expect(onScreen(tester).last.id, count - 1);
    expect(
      tester.getRect(find.byKey(const ValueKey(count - 1))).bottom,
      moreOrLessEquals(viewport.height),
    );
  });

  for (final fromNewest in [true, false]) {
    testWidgets(
      'wheeling ${fromNewest ? 'down' : 'up'} from far '
      '${fromNewest ? 'up in the history' : 'down the conversation'} moves '
      'every message by exactly each tick, all the way to the '
      '${fromNewest ? 'newest' : 'first'} message',
      (tester) async {
        final (:controller, :builtPerFrame) = await pump(
          tester,
          atNewest: fromNewest,
        );
        final position = controller.position;
        final tick = fromNewest ? 300.0 : -300.0;
        final end = fromNewest ? count - 1 : 0;
        // Far away, by an estimate: nothing in between is laid out.
        position.jumpTo(position.pixels - 60 * tick * 3);
        await tester.pump();
        expectUnbroken(tester, 'after the jump');
        expect(onScreen(tester).map((m) => m.id), isNot(contains(end)));

        final pointer = TestPointer(1, PointerDeviceKind.mouse)
          ..hover(const Offset(200, 400));
        for (var ticks = 0; ; ticks++) {
          final before = {for (final m in onScreen(tester)) m.id: m.rect.top};
          builtPerFrame.add(0);
          await tester.sendEventToBinding(pointer.scroll(Offset(0, tick)));
          await tester.pump(const Duration(milliseconds: 16));
          expectUnbroken(tester, 'tick $ticks');
          expectAboutAScreen(tester, builtPerFrame.last, 'tick $ticks');
          final shown = onScreen(tester);
          // The last tick stops at the end.
          if (shown.any((m) => m.id == end)) break;
          for (final m in shown) {
            if (before[m.id] case final top?) {
              expect(
                m.rect.top,
                moreOrLessEquals(top - tick),
                reason: 'message ${m.id} on tick $ticks',
              );
            }
          }
          if (ticks > 400) fail('never reached message $end');
        }
        await tester.pumpAndSettle();
        expectUnbroken(tester, 'at rest');
        final edge = tester.getRect(find.byKey(ValueKey(end)));
        expect(
          fromNewest ? edge.bottom : edge.top,
          moreOrLessEquals(fromNewest ? viewport.height : 0),
        );
      },
    );
  }
}
