import 'dart:ui' show Tristate;

import 'package:coil/coil.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/select_harness.dart';

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

void _expectFocus(String label) {
  final focused = find.semantics.byPredicate(
    (node) => node.flagsCollection.isFocused == Tristate.isTrue,
  );
  expect(focused.evaluate().single.label, label);
}

void main() {
  testWidgets('Tab skips a disabled calendar and enters a bounded grid', (
    tester,
  ) async {
    final picked = <DateTime>[];
    final first = DateTime(2026, 11, 14);
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.pointer,
        home: SingleChildScrollView(
          child: Column(
            children: [
              CoilCalendar(selected: DateTime(2025), onSelected: null),
              CoilCalendar(
                selected: null,
                initialMonth: first,
                firstDate: first,
                lastDate: DateTime(2026, 11, 16),
                onSelected: picked.add,
              ),
            ],
          ),
        ),
      ),
    );
    await _key(tester, LogicalKeyboardKey.tab);
    _expectFocus('November 2026');
    await _key(tester, LogicalKeyboardKey.tab);
    _expectFocus('Saturday, November 14, 2026');
    await _key(tester, LogicalKeyboardKey.arrowLeft);
    await _key(tester, LogicalKeyboardKey.space);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    _expectFocus('Sunday, November 15, 2026');
    await _key(tester, LogicalKeyboardKey.enter);
    expect(picked, [first, DateTime(2026, 11, 15)]);
  });

  for (final sheet in [true, false]) {
    testWidgets('picker focus follows the month, date and localized time '
        'in a ${sheet ? 'sheet' : 'popover'}', (tester) async {
      useScreen(tester, TestScreen.phone);
      tester.platformDispatcher.alwaysUse24HourFormatTestValue = false;
      addTearDown(tester.platformDispatcher.clearAlwaysUse24HourTestValue);
      final picked = <DateTime>[];
      await tester.pumpWidget(
        testApp(
          tier: sheet ? CoilTier.touch : CoilTier.pointer,
          presentation: sheet
              ? CoilPresentation.sheet
              : CoilPresentation.popover,
          home: Align(
            alignment: Alignment.topCenter,
            child: CoilDatePicker(
              value: DateTime(2026, 11, 14, 9, 30),
              onChanged: picked.add,
              withTime: true,
              labels: const CoilCalendarLabels(
                timeLabel: 'Uhrzeit',
                hourLabel: 'Stunde',
                minuteLabel: 'Minuten',
                periodLabel: 'Tageshälfte',
              ),
            ),
          ),
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      _expectFocus('Saturday, November 14, 2026');
      tester.semantics.tap(find.semantics.byLabel('November 2026'));
      await tester.pumpAndSettle();
      _expectFocus('November 2026');
      await _key(tester, LogicalKeyboardKey.arrowRight);
      _expectFocus('December 2026');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await _key(tester, LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      _expectFocus('Next year');
      await _key(tester, LogicalKeyboardKey.escape);
      _expectFocus('Tuesday, December 1, 2026');
      await _key(tester, LogicalKeyboardKey.space);
      await _key(tester, LogicalKeyboardKey.tab);
      _expectFocus('Stunde');
      tester.semantics.increase(find.semantics.byLabel('Stunde'));
      await tester.pumpAndSettle();
      final move = sheet
          ? LogicalKeyboardKey.tab
          : LogicalKeyboardKey.arrowRight;
      await _key(tester, move);
      _expectFocus('Minuten');
      await _key(tester, move);
      _expectFocus('Tageshälfte');
      expect(tester.testTextInput.isVisible, isFalse);
      if (sheet) {
        await _key(tester, LogicalKeyboardKey.tab);
        _expectFocus('Done');
      } else {
        expect(find.semantics.byLabel('Uhrzeit'), findsOne);
      }
      await _key(tester, LogicalKeyboardKey.enter);
      expect(picked.last, DateTime(2026, 12, 1, 10, 30));
    });
  }
}
