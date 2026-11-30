import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';

const _viewport = Size(390, 800);
const _frame = Duration(milliseconds: 16);

/// The offset on every frame of a flight started by [fly], until it settles.
Future<List<double>> _framesOf(
  WidgetTester tester,
  TurnScrollController controller,
  Future<bool> Function() fly,
) async {
  final offsets = <double>[controller.position.pixels];
  var settled = false;
  unawaited(fly().whenComplete(() => settled = true));
  for (var i = 0; i < 120 && !settled; i++) {
    await tester.pump(_frame);
    offsets.add(controller.position.pixels);
  }
  expect(settled, isTrue, reason: 'the flight settles');
  return offsets;
}

/// The frames of [offsets] before the flight's last move that did not move
/// it: each is a frame the reader sees the content stand still mid-flight.
///
/// The first frame of any animation shows where it starts.
List<int> _stillFrames(List<double> offsets) {
  final last = offsets.lastIndexWhere(
    (offset) => (offset - offsets.last).abs() > 0.5,
  );
  return [
    for (var i = 2; i <= last; i++)
      if ((offsets[i] - offsets[i - 1]).abs() < 0.01) i,
  ];
}

void main() {
  testWidgets(
    'flights move on every frame inside a ticker rate scope that slows the '
    "content's animations, which keep that rate",
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = _viewport;
      addTearDown(tester.view.reset);
      final controller = TurnScrollController();
      addTearDown(controller.dispose);
      TickerRate? itemRate;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: _viewport),
            // A chat slows down the animated emojis and shimmers in its
            // messages, not its scrolling.
            child: TickerRateScope(
              rate: const TickerRate.interval(Duration(milliseconds: 50)),
              child: TurnScrollView(
                controller: controller,
                itemCount: 60,
                itemId: (i) => i,
                itemSpacing: 0,
                itemBuilder: (context, i) {
                  itemRate = TickerRateScope.maybeOf(context);
                  return SizedBox(height: 60, child: Text('$i'));
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // A little way up: the bottom is still on screen.
      controller.jumpTo(controller.position.maxScrollExtent - 300);
      await tester.pump();
      final toBottom = await _framesOf(
        tester,
        controller,
        controller.scrollToBottom,
      );
      final toItem = await _framesOf(
        tester,
        controller,
        () => controller.scrollTo(50),
      );

      expect(toBottom.last, closeTo(controller.position.maxScrollExtent, 1));
      expect(_stillFrames(toBottom), isEmpty, reason: '$toBottom');
      expect(_stillFrames(toItem), isEmpty, reason: '$toItem');
      expect(
        itemRate,
        const TickerRate.interval(Duration(milliseconds: 50)),
      );
    },
  );
}
