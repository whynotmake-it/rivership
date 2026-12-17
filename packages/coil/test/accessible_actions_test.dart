import 'dart:ui' show SemanticsValidationResult, Tristate;

import 'package:coil/coil.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/select_harness.dart';
import 'src/test_icons.dart';

void main() {
  testWidgets('a screen reader can open and correct a phone combobox', (
    tester,
  ) async {
    useScreen(tester, TestScreen.phone);
    var fruit = 'banana';
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.touch,
        home: Center(
          child: StatefulBuilder(
            builder: (context, update) => CoilCombobox<String>(
              semanticLabel: 'Delivery',
              invalid: fruit == 'banana',
              options: fruits,
              value: fruit,
              onChanged: (value) => update(() => fruit = value),
            ),
          ),
        ),
      ),
    );
    final trigger = find.bySemanticsLabel('Delivery');
    expect(
      tester.getSemantics(trigger).getSemanticsData().validationResult,
      SemanticsValidationResult.invalid,
    );
    tester.semantics.tap(find.semantics.byLabel('Delivery'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'app');
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('Apple')).flagsCollection.isLiveRegion,
      isTrue,
    );
    tester.semantics.tap(find.semantics.byLabel('Apple'));
    await tester.pumpAndSettle();
    expect(fruit, 'apple');
    expect(tester.getSemantics(trigger).value, 'Apple');
    expect(
      tester.getSemantics(trigger).getSemanticsData().validationResult,
      SemanticsValidationResult.none,
    );
  });

  testWidgets('a combobox can search and display its text labels directly', (
    tester,
  ) async {
    String? city;
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.pointer,
        home: Center(
          child: StatefulBuilder(
            builder: (context, update) => CoilCombobox<String>(
              options: const [
                CoilOption(value: 'ber', label: Text('Berlin')),
                CoilOption(
                  value: 'nyc',
                  label: Text('New York', semanticsLabel: 'New York City'),
                ),
              ],
              value: city,
              onChanged: (value) => update(() => city = value),
            ),
          ),
        ),
      ),
    );
    final field = find.byType(EditableText);
    await tester.tap(field);
    await tester.enterText(field, 'york');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(city, 'nyc');
    expect(tester.widget<EditableText>(field).controller.text, 'New York');
  });

  testWidgets('collapsed tabs keep their names and actions across selection', (
    tester,
  ) async {
    var selected = 0;
    await tester.pumpWidget(
      testApp(
        home: Center(
          child: StatefulBuilder(
            builder: (context, update) => CoilTabs<int>(
              labels: CoilTabLabels.selected,
              value: selected,
              onChanged: (value) => update(() => selected = value),
              tabs: const [
                CoilTab(
                  value: 0,
                  icon: TestIcon(TestGlyph.home),
                  label: Text('Overview'),
                ),
                CoilTab(
                  value: 2,
                  icon: TestIcon(TestGlyph.home),
                  label: Text('Archive'),
                  enabled: false,
                ),
                CoilTab(
                  value: 1,
                  icon: TestIcon(TestGlyph.heart),
                  label: Text('Saved'),
                  semanticLabel: 'Saved projects',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final name in ['Saved projects', 'Overview']) {
      final tab = tester.getSemantics(find.bySemanticsLabel(name));
      expect(tab.getSemanticsData().role, SemanticsRole.tab);
      tester.semantics.tap(find.semantics.byLabel(name));
      await tester.pumpAndSettle();
      expect(selected, name == 'Overview' ? 0 : 1);
      expect(tester.getSemantics(find.bySemanticsLabel(name)).label, name);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(selected, 1, reason: 'Arrow navigation skips Archive');
    final archive = tester.getSemantics(find.bySemanticsLabel('Archive'));
    expect(archive.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
  });

  testWidgets('a removable attachment is named, focusable and actionable', (
    tester,
  ) async {
    var removed = false;
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.touch,
        home: Center(
          child: CoilFileThumbnail(
            name: 'brief.pdf',
            removeLabel: 'Remove brief.pdf',
            onRemove: () => removed = true,
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    final remove = tester.getSemantics(
      find.bySemanticsLabel('Remove brief.pdf'),
    );
    expect(remove.flagsCollection.isFocused, Tristate.isTrue);
    expect(remove.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(removed, isTrue);
  });
}
