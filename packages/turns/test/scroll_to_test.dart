import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';

const _viewport = Size(390, 800);

void main() {
  testWidgets(
    'a message taller than the view shows its top at any alignment, opened on '
    'or scrolled to',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = _viewport;
      addTearDown(tester.view.reset);
      final controller = TurnScrollController();
      addTearDown(controller.dispose);
      final heights = <double>[
        ...List.filled(20, 80),
        1500,
        ...List.filled(20, 80),
      ];

      Widget view({Object? initialItemId}) => Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: _viewport),
          child: TurnScrollView(
            key: ValueKey(initialItemId),
            controller: controller,
            itemCount: heights.length,
            itemId: (i) => 'm$i',
            initialItemId: initialItemId,
            initialAlignment: 0.5,
            itemSpacing: 0,
            autoScrollMotion: const CupertinoMotion.smooth(),
            itemBuilder: (context, i) =>
                SizedBox(key: ValueKey('box:m$i'), height: heights[i]),
          ),
        ),
      );
      double topOfTall() =>
          tester.getRect(find.byKey(const ValueKey('box:m20'))).top;

      await tester.pumpWidget(view(initialItemId: 'm20'));
      await tester.pumpAndSettle();
      expect(topOfTall(), closeTo(0, 1));

      await tester.pumpWidget(view());
      await tester.pumpAndSettle();
      for (final alignment in [0.5, 1.0]) {
        unawaited(controller.scrollTo('m20', alignment: alignment));
        await tester.pumpAndSettle();
        expect(topOfTall(), closeTo(0, 1), reason: 'alignment $alignment');
        unawaited(controller.scrollToBottom(animate: false));
        await tester.pumpAndSettle();
      }
    },
  );
}
