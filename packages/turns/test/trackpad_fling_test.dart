import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns/scroll.dart';

/// On a trackpad the platform says when fingers land during a fling. That
/// should stop the fling without throwing away its speed, as a finger on a
/// touch screen does.
void main() {
  const viewport = Size(400, 800);

  testWidgets(
    'quick trackpad swipes build on each other, resting fingers stop a '
    'fling, and a late touch does not cut off the swipe that follows',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = viewport;
      addTearDown(tester.view.reset);
      final controller = TurnScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: viewport),
            child: TurnScrollView<int>.sectioned(
              controller: controller,
              itemCount: 6000,
              itemId: (i) => 'm$i',
              sectionId: (i) => i ~/ 40,
              sectionHeaderBuilder: (context, day) =>
                  SizedBox(height: 28, child: Text('Day $day')),
              itemBuilder: (context, i) =>
                  SizedBox(height: 40.0 + (i % 5) * 12, child: Text('m$i')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final center = tester.getCenter(find.byType(Scrollable).first);
      final trackpad = TestPointer(1, PointerDeviceKind.trackpad);
      double pixels() => controller.position.pixels;
      var now = Duration.zero;
      Future<void> wait(Duration duration) async {
        now += duration;
        await tester.pump(duration);
      }

      Future<void> send(PointerEvent event) => tester.sendEventToBinding(event);
      Future<void> pan(int from, int to) async {
        for (var i = from; i <= to; i++) {
          await wait(const Duration(milliseconds: 8));
          await send(
            trackpad.panZoomUpdate(
              center,
              pan: Offset(0, 200.0 * i),
              timeStamp: now,
            ),
          );
        }
      }

      Future<void> swipe() async {
        await send(trackpad.panZoomStart(center, timeStamp: now));
        await pan(1, 6);
        await send(trackpad.panZoomEnd(timeStamp: now));
      }

      Future<void> fingersLand() =>
          send(trackpad.scrollInertiaCancel(timeStamp: now));

      // A quick flick, as fast as people swipe to get through history. One
      // from rest, for comparison.
      var start = pixels();
      await swipe();
      await tester.pumpAndSettle();
      final fromRest = (pixels() - start).abs();
      expect(fromRest, greaterThan(0));

      // Fingers land mid-fling and rest: the list stops and stays put.
      await swipe();
      await wait(const Duration(milliseconds: 100));
      await fingersLand();
      final caught = pixels();
      await wait(const Duration(milliseconds: 16));
      await wait(const Duration(seconds: 1));
      expect(pixels(), caught);
      await tester.pumpAndSettle();
      expect(pixels(), caught);

      // Fingers land mid-fling and swipe again: the second swipe carries
      // the first one's momentum and goes much further than from rest.
      await swipe();
      await wait(const Duration(milliseconds: 100));
      await fingersLand();
      start = pixels();
      await wait(const Duration(milliseconds: 16));
      await swipe();
      await tester.pumpAndSettle();
      expect((pixels() - start).abs(), greaterThan(fromRest * 2));

      // The landing is reported after the next swipe has begun: that swipe
      // keeps moving the list.
      await swipe();
      await wait(const Duration(milliseconds: 100));
      await send(trackpad.panZoomStart(center, timeStamp: now));
      await pan(1, 2);
      await fingersLand();
      final beforeRest = pixels();
      await pan(3, 6);
      expect(pixels(), isNot(beforeRest));
      await send(trackpad.panZoomEnd(timeStamp: now));
      await tester.pumpAndSettle();
    },
  );
}
