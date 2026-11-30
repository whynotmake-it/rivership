import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';

const _viewport = Size(390, 800);
const _composer = 100.0;

void main() {
  testWidgets(
    'visibleItems names the first and last messages on screen above the '
    'composer, as the user scrolls and as messages arrive behind it',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = _viewport;
      addTearDown(tester.view.reset);
      final controller = TurnScrollController();
      addTearDown(controller.dispose);
      final count = ValueNotifier(80);
      addTearDown(count.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: _viewport),
            child: ValueListenableBuilder(
              valueListenable: count,
              builder: (context, n, _) => TurnScrollView(
                controller: controller,
                itemCount: n,
                itemId: (i) => 'm$i',
                // The composer floats over the bottom of the view.
                padding: const EdgeInsets.only(bottom: _composer),
                autoScrollMotion: const Motion.instant(),
                itemBuilder: (context, i) =>
                    SizedBox(key: ValueKey('box:m$i'), height: 80),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final seen = <TurnVisibleItems?>[];
      controller.visibleItems.addListener(
        () => seen.add(controller.visibleItems.value),
      );
      await tester.pump();

      // What is on screen, from the messages' own rects: partly visible
      // between the top of the view and the top of the composer.
      TurnVisibleItems onScreen() {
        final visible = [
          for (var i = 0; i < count.value; i++)
            if (find.byKey(ValueKey('box:m$i')).evaluate().isNotEmpty)
              if (tester.getRect(find.byKey(ValueKey('box:m$i'))) case final r
                  when r.bottom > 0 && r.top < _viewport.height - _composer)
                'm$i',
        ];
        return TurnVisibleItems(first: visible.first, last: visible.last);
      }

      expect(controller.visibleItems.value, onScreen());

      await tester.drag(find.byType(TurnScrollView), const Offset(0, 900));
      await tester.pumpAndSettle();
      expect(controller.visibleItems.value, onScreen());

      // Back at the bottom, a new message arrives behind the composer: it is
      // not visible yet, so it is not read.
      await tester.drag(find.byType(TurnScrollView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      final before = controller.visibleItems.value;
      count.value = 81;
      await tester.pumpAndSettle();
      expect(controller.visibleItems.value, onScreen());
      expect(controller.visibleItems.value?.last, before?.last);
      expect(seen, isNotEmpty);
    },
  );
}
