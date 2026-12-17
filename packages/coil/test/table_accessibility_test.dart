import 'dart:ui' show Tristate;

import 'package:coil/coil.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/select_harness.dart';

FinderBase<SemanticsNode> _row(String name) => find.semantics.ancestor(
  of: find.semantics.byLabel(name),
  matching: find.semantics.byPredicate(
    (node) => node.getSemanticsData().role == SemanticsRole.row,
  ),
);

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('keyboard focus and the visible row follow Home and End', (
    tester,
  ) async {
    useScreen(tester, TestScreen.desktop);
    final opened = <String>[];
    final rows = List.generate(30, (i) => 'Person $i');
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.pointer,
        home: SingleChildScrollView(
          child: CoilTable<String>(
            rows: rows,
            columns: [
              CoilTableColumn(
                label: const Text('Person'),
                cellBuilder: (_, name) => Text(name),
              ),
            ],
            onRowActivated: opened.add,
          ),
        ),
      ),
    );
    await _key(tester, LogicalKeyboardKey.tab);
    for (final (key, name) in [
      (LogicalKeyboardKey.end, rows.last),
      (LogicalKeyboardKey.home, rows.first),
    ]) {
      await _key(tester, key);
      expect(find.text(name).hitTestable(), findsOneWidget);
      final flags = _row(name).evaluate().single.flagsCollection;
      expect(flags.isFocused, Tristate.isTrue);
      expect(flags.isSelected, Tristate.none);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(opened.last, name);
    }
  });

  testWidgets('open and select independently, sort and navigate pages', (
    tester,
  ) async {
    useScreen(tester, TestScreen.desktop);
    final opened = <String>[];
    final controller = CoilDataTableController<String>(
      rows: const ['Grace', 'Ada', 'Linus'],
      pageSize: 2,
      matches: (name, query) => name.toLowerCase().contains(query),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.pointer,
        home: CoilDataTable<String>(
          controller: controller,
          searchable: false,
          onRowActivated: opened.add,
          columns: [
            CoilDataColumn(
              label: const Text('Name'),
              semanticLabel: 'Full name',
              compare: (a, b) => a.compareTo(b),
              cellBuilder: (_, name) => Text(name),
            ),
          ],
        ),
      ),
    );
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.space);
    expect(controller.selected, {'Grace'});
    tester.semantics.customAction(
      _row('Grace'),
      const CustomSemanticsAction(label: 'Deselect row'),
    );
    await tester.pumpAndSettle();
    expect(controller.selected, isEmpty);
    tester.semantics.customAction(
      _row('Ada'),
      const CustomSemanticsAction(label: 'Select row'),
    );
    await tester.pumpAndSettle();
    expect(controller.selected, {'Ada'});
    expect(opened, isEmpty);
    tester.semantics.tap(_row('Grace'));
    expect(opened, ['Grace']);

    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.enter);
    expect(
      find.semantics.byLabel('Full name').evaluate().single,
      isSemantics(isFocused: true, value: 'Sorted ascending'),
    );
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.enter);
    expect(
      find.semantics.byLabel('Page 2 of 2').evaluate().single,
      isSemantics(isLiveRegion: true),
    );
    expect(_row('Linus').evaluate().single, isSemantics(isFocused: true));
    await _key(tester, LogicalKeyboardKey.space);
    controller.query = 'ad';
    await tester.pumpAndSettle();
    expect(controller.selected, {'Ada', 'Linus'});
    expect(
      find.semantics.byLabel('1 of 1 selected').evaluate().single,
      isSemantics(isLiveRegion: true),
    );
    await _key(tester, LogicalKeyboardKey.enter);
    expect(opened.last, 'Ada');
  });
}
