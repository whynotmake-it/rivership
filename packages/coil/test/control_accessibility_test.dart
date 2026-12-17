import 'package:coil/coil.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/select_harness.dart';

void main() {
  testWidgets('a single slide is announced but Tab goes straight to the '
      'next control', (tester) async {
    var continued = false;
    await tester.pumpWidget(
      testApp(
        home: Column(
          children: [
            CoilCarouselDots(count: 1, value: 0, onChanged: (_) {}),
            CoilButton(
              onPressed: () => continued = true,
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(continued, isTrue);
    expect(
      find.semantics.byLabel('Slides').evaluate().single,
      isSemantics(value: 'Slide 1 of 1', isSlider: false, isFocusable: false),
    );
  });

  testWidgets('closing a banner from its first action skips the others', (
    tester,
  ) async {
    var visible = true;
    var continued = false;
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.pointer,
        home: Column(
          children: [
            CoilButton(onPressed: () {}, child: const Text('Before')),
            StatefulBuilder(
              builder: (context, setState) => CoilBanner(
                visible: visible,
                title: const Text('Update ready'),
                actions: [
                  CoilButton(
                    onPressed: () => setState(() => visible = false),
                    child: const Text('Install'),
                  ),
                ],
                onDismissRequested: () => fail('Dismiss should be skipped'),
              ),
            ),
            CoilButton(
              onPressed: () => continued = true,
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(visible, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(continued, isTrue);
  });

  testWidgets('a screen reader can type a range limit and adjust back '
      'from touching thumbs', (tester) async {
    var range = const CoilRangeValues(2, 8);
    await tester.pumpWidget(
      testApp(
        home: Center(
          child: StatefulBuilder(
            builder: (context, setState) => CoilRangeSlider(
              values: range,
              max: 10,
              divisions: 10,
              valueDisplay: CoilSliderValueDisplay.editable,
              onChanged: (next) => setState(() => range = next),
            ),
          ),
        ),
      ),
    );
    final min = find.semantics.byLabel('Minimum');
    final max = find.semantics.byLabel('Maximum');
    tester.semantics.tap(max);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '1');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(range.end, range.start);
    expect(min.evaluate().single, isSemantics(hasIncreaseAction: false));
    expect(max.evaluate().single, isSemantics(hasDecreaseAction: false));
    tester.semantics.increase(max);
    await tester.pumpAndSettle();
    expect(range.end, greaterThan(range.start));
    tester.semantics.increase(min);
    await tester.pumpAndSettle();
    expect(range.start, range.end);
  });

  testWidgets('a screen reader can focus the stepper, step with keys, '
      'and resume stepping after cancelling an edit', (tester) async {
    var servings = 2.0;
    await tester.pumpWidget(
      testApp(
        home: Center(
          child: StatefulBuilder(
            builder: (context, setState) => CoilStepper(
              value: servings,
              semanticLabel: 'Servings',
              onChanged: (next) => setState(() => servings = next),
            ),
          ),
        ),
      ),
    );
    final number = find.semantics.byLabel('Servings');
    tester.semantics.performAction(number, SemanticsAction.focus);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(servings, 3);
    tester.semantics.tap(number);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '8');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(servings, 2);
  });
}
