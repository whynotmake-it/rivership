import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/shell/overview_chat.dart';
import 'package:turns_example/src/shell/overview_chat_copy.dart';

Future<void> _wait(WidgetTester tester, Duration duration) async {
  for (
    var t = Duration.zero;
    t < duration;
    t += const Duration(milliseconds: 50)
  ) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  for (final size in const [Size(440, 500), Size(358, 480)]) {
    testWidgets('a tapped prompt rests a fifth of the way down while its reply '
        'streams, then the view follows the reply to its end '
        '(${size.width})', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) =>
              const CoilTheme(data: CoilThemeData.light, child: OverviewChat()),
        ),
      );
      await tester.pumpAndSettle();

      final view = find.byType(TurnScrollView<Object>);
      final prompt = overviewPrompts.first;
      await tester.tap(find.text(prompt.label));
      await _wait(tester, const Duration(milliseconds: 600));

      // Early in the reply, the prompt rests near a fifth of the way down.
      final viewRect = tester.getRect(view);
      final question = find.text(prompt.prompt);
      final top = tester.getTopLeft(question).dy - viewRect.top;
      expect(top / viewRect.height, closeTo(0.2, 0.1));

      // At the end, the view has followed the reply: its last words are on
      // screen and the prompt has scrolled away.
      await _wait(tester, const Duration(seconds: 12));
      await tester.pumpAndSettle();
      final lastLine = find.textContaining(
        'flutter pub add turns',
        findRichText: true,
      );
      expect(
        tester.getRect(lastLine.last).bottom,
        lessThanOrEqualTo(viewRect.bottom),
      );
      expect(question.hitTestable(), findsNothing);
    });
  }

  testWidgets('scrolling back over earlier replies while one streams moves '
      'every message on screen exactly with the finger', (tester) async {
    tester.view.physicalSize = const Size(440, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) =>
            const CoilTheme(data: CoilThemeData.light, child: OverviewChat()),
      ),
    );
    await tester.pumpAndSettle();
    // Two finished replies, then the third streaming.
    for (final prompt in overviewPrompts.take(2)) {
      await tester.tap(find.text(prompt.label));
      await _wait(tester, const Duration(seconds: 12));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(overviewPrompts.last.label));
    await _wait(tester, const Duration(milliseconds: 1500));

    final view = find.byType(TurnScrollView<Object>);
    final viewRect = tester.getRect(view);
    final position =
        (tester.widget(view) as TurnScrollView<Object>).controller!.position;
    Map<Element, double> onScreen() => {
      for (final element
          in find.byType(CoilChatMessage, skipOffstage: false).evaluate())
        if (element.renderObject case final RenderBox box
            when box.attached && box.hasSize)
          if (box.localToGlobal(Offset.zero).dy case final top
              when top + box.size.height > viewRect.top &&
                  top < viewRect.bottom)
            element: top,
    };

    // Up through the earlier replies and back, while the third streams.
    final finger = await tester.startGesture(tester.getCenter(view));
    var before = onScreen();
    for (var step = 0; step < 60; step++) {
      final dy = step % 20 < 12 ? 30.0 : -30.0;
      final pixels = position.pixels;
      await finger.moveBy(Offset(0, dy));
      await tester.pump(const Duration(milliseconds: 16));
      final after = onScreen();
      // Away from the edges, every message still on screen moved as far as
      // the list did: nothing grew in, and nothing was laid out anew.
      final scrolled = pixels - position.pixels;
      if (position.pixels > position.minScrollExtent &&
          position.pixels < position.maxScrollExtent) {
        for (final MapEntry(key: element, value: top) in before.entries) {
          if (after[element] case final now?) {
            expect(now - top, closeTo(scrolled, 1));
          }
        }
      }
      before = after;
    }
    await finger.up();
  });
}
