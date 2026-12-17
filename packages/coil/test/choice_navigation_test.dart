import 'dart:ui' show SemanticsAction, Tristate;

import 'package:coil/coil.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/select_harness.dart';

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

Future<void> _backTab(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await _press(tester, LogicalKeyboardKey.tab);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
}

void _expectFocus(WidgetTester tester, String label) {
  final node = tester.getSemantics(find.bySemanticsLabel(label));
  expect(
    node.getSemanticsData().flagsCollection.isFocused,
    Tristate.isTrue,
    reason: '$label should have input focus',
  );
}

void main() {
  testWidgets('Tab enters at an available delivery method, even when the '
      'selected method becomes unavailable', (tester) async {
    final pickupOnly = ValueNotifier(false);
    addTearDown(pickupOnly.dispose);
    String? delivery;
    await tester.pumpWidget(
      testApp(
        home: Column(
          children: [
            ValueListenableBuilder(
              valueListenable: pickupOnly,
              builder: (context, onlyPickup, _) => CoilRadioGroup<String>(
                options: [
                  const CoilOption(
                    value: 'express',
                    label: Text('Express'),
                    enabled: false,
                  ),
                  CoilOption(
                    value: 'standard',
                    label: const Text('Standard'),
                    enabled: !onlyPickup,
                  ),
                  const CoilOption(value: 'pickup', label: Text('Pickup')),
                ],
                value: delivery,
                onChanged: (value) => delivery = value,
              ),
            ),
            CoilButton(onPressed: () {}, child: const Text('Continue')),
          ],
        ),
      ),
    );

    await _press(tester, LogicalKeyboardKey.tab);
    _expectFocus(tester, 'Standard');
    expect(delivery, isNull);
    await _press(tester, LogicalKeyboardKey.space);
    expect(delivery, 'standard');
    await _press(tester, LogicalKeyboardKey.tab);
    _expectFocus(tester, 'Continue');

    pickupOnly.value = true;
    await tester.pumpAndSettle();
    await _backTab(tester);
    _expectFocus(tester, 'Pickup');
    expect(delivery, 'standard');
    tester.semantics.performAction(
      find.semantics.byLabel('Pickup'),
      SemanticsAction.tap,
    );
    await tester.pumpAndSettle();
    expect(delivery, 'pickup');
  });

  testWidgets('leaving a toolbar in either direction skips the selected '
      'item; returning to it does not', (tester) async {
    final expanded = ValueNotifier(false);
    addTearDown(expanded.dispose);
    await tester.pumpWidget(
      testApp(
        home: Column(
          children: [
            CoilButton(
              onPressed: () => expanded.value = true,
              child: const Text('Formatting'),
            ),
            ValueListenableBuilder(
              valueListenable: expanded,
              builder: (context, open, child) =>
                  CoilCollapsible(expanded: open, child: child!),
              child: CoilToggleGroup<String>(
                options: const [
                  CoilOption(value: 'bold', label: Text('Bold')),
                  CoilOption(value: 'italic', label: Text('Italic')),
                  CoilOption(value: 'strike', label: Text('Strike')),
                ],
                values: const {'italic'},
                onChanged: (_) =>
                    fail('Navigation should not change formatting'),
              ),
            ),
            CoilButton(onPressed: () {}, child: const Text('Done')),
          ],
        ),
      ),
    );
    await _press(tester, LogicalKeyboardKey.tab);
    _expectFocus(tester, 'Formatting');
    await _press(tester, LogicalKeyboardKey.enter);
    await _press(tester, LogicalKeyboardKey.tab);
    _expectFocus(tester, 'Italic');
    await _press(tester, LogicalKeyboardKey.arrowLeft);
    _expectFocus(tester, 'Bold');
    await _press(tester, LogicalKeyboardKey.tab);
    _expectFocus(tester, 'Done');
    await _backTab(tester);
    _expectFocus(tester, 'Italic');
    await _press(tester, LogicalKeyboardKey.arrowRight);
    _expectFocus(tester, 'Strike');
    await _backTab(tester);
    _expectFocus(tester, 'Formatting');
  });

  testWidgets('moving through a long checklist reveals the focused row '
      'including when wrapping', (tester) async {
    Set<String>? selected;
    await tester.pumpWidget(
      testApp(
        home: SingleChildScrollView(
          child: CoilCheckboxGroup<String>(
            options: [
              for (final name in [
                'Inbox',
                for (var i = 0; i < 30; i++) 'Project $i',
                'Archive',
              ])
                CoilOption(value: name, label: Text(name)),
            ],
            values: const {},
            onChanged: (value) => selected = value,
          ),
        ),
      ),
    );
    await _press(tester, LogicalKeyboardKey.tab);
    _expectFocus(tester, 'Inbox');
    await _press(tester, LogicalKeyboardKey.end);
    expect(find.text('Archive').hitTestable(), findsOneWidget);
    _expectFocus(tester, 'Archive');
    await _press(tester, LogicalKeyboardKey.space);
    expect(selected, {'Archive'});
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(find.text('Inbox').hitTestable(), findsOneWidget);
    _expectFocus(tester, 'Inbox');
  });
}
