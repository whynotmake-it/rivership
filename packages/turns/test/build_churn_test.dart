import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns/scroll.dart';

void main() {
  testWidgets(
    'flinging back and forth where a long thread opened builds a message '
    'once each time it comes into reach, not every frame',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(400, 800);
      addTearDown(tester.view.reset);
      final builds = <int, int>{};
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TurnScrollView(
            itemCount: 3000,
            itemId: (i) => i,
            itemBuilder: (context, i) {
              builds[i] = (builds[i] ?? 0) + 1;
              return SizedBox(height: 40.0 + (i * 37) % 160);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      builds.clear();

      const flings = 10;
      for (var fling = 0; fling < flings; fling++) {
        await tester.fling(
          find.byType(TurnScrollView),
          Offset(0, fling.isEven ? 300 : -200),
          4000,
        );
        for (var frame = 0; frame < 60; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      }
      expect(
        builds.values.reduce((a, b) => a > b ? a : b),
        lessThan(2 * flings),
      );
    },
  );
}
