import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/select_harness.dart';

void main() {
  testWidgets('a small removable preview fills its target and keeps the '
      'scaled extension clear of the remove icon', (tester) async {
    var removed = false;
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.touch,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Center(
            child: CoilFileThumbnail(
              dimension: 24,
              name: 'brief.pdf',
              onRemove: () => removed = true,
            ),
          ),
        ),
      ),
    );
    final tile = tester.getRect(find.bySemanticsLabel('brief.pdf'));
    final button = tester.getRect(find.bySemanticsLabel('Remove'));
    final icon = tester.getRect(find.byType(CoilIcon));
    final text = tester.getRect(find.text('PDF'));
    expect(tile.contains(button.center), isTrue);
    expect(tile.contains(text.center), isTrue);
    expect(text.top, greaterThanOrEqualTo(icon.bottom));
    await tester.tapAt(button.center);
    expect(removed, isTrue);
  });

  testWidgets('without a preview it shows the extension and announces the '
      'name', (tester) async {
    await tester.pumpWidget(
      testApp(
        home: const Center(child: CoilFileThumbnail(name: 'brief.pdf')),
      ),
    );
    expect(find.text('PDF'), findsOneWidget);
    expect(find.bySemanticsLabel('brief.pdf'), findsOneWidget);
  });

  testWidgets('the remove button calls onRemove', (tester) async {
    var removed = 0;
    await tester.pumpWidget(
      testApp(
        home: Center(
          child: CoilFileThumbnail(
            name: 'photo.png',
            onRemove: () => removed++,
          ),
        ),
      ),
    );
    await tester.tap(find.bySemanticsLabel('Remove'));
    expect(removed, 1);
  });
}
