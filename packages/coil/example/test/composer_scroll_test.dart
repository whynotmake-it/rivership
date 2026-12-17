import 'package:coil/coil.dart';
import 'package:coil_example/src/pages/components/composer_recipe.dart'
    as recipe;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a long draft pages and selects without moving the toolbar', (
    tester,
  ) async {
    recipe.main();
    await tester.pumpAndSettle();
    final field = find.byType(EditableText);
    final editor = tester.state<EditableTextState>(field);
    final scroll = editor.renderEditable.offset as ScrollPosition;
    final controller = editor.widget.controller;
    final send = find.text('Send').hitTestable();
    final row = find.byType(CoilFoldingRow);
    final compact = tester.getSize(row);

    await tester.enterText(field, 'Review the draft\n');
    await tester.pump();
    final opening = tester.getSize(row);
    await tester.pumpAndSettle();
    final twoLines = tester.getSize(row);
    expect(opening.height, lessThan(twoLines.height));
    tester.testTextInput.enterText('Review the draft\nCheck the links\n');
    await tester.pump();
    final threeLines = tester.getSize(row);
    expect(threeLines.height, greaterThan(twoLines.height));
    expect(scroll.extentBefore, isZero);
    expect(scroll.extentAfter, isZero);
    await tester.pumpAndSettle();
    expect(tester.getSize(row), threeLines);

    final draft = List.generate(24, (i) => 'Chapter $i').join('\n');
    tester.testTextInput.enterText(draft);
    await tester.pumpAndSettle();
    expect(scroll.extentBefore, isPositive);
    expect(scroll.extentAfter, isZero);
    final toolbar = tester.getCenter(send);
    final lastLine = controller.selection;

    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pumpAndSettle();
    expect(scroll.extentBefore, isPositive);
    expect(scroll.extentAfter, isPositive);
    expect(controller.selection, lastLine);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    final selected = controller.selection.textInside(draft);
    expect(selected, contains('\n'));
    expect(selected, isNot(draft));
    expect(tester.getCenter(send), toolbar);
    expect(editor.widget.focusNode.hasFocus, isTrue);

    await tester.tap(send);
    await tester.pump();
    expect(tester.getSize(row).height, greaterThan(compact.height));
    await tester.pumpAndSettle();
    expect(tester.getSize(row), compact);
    expect(controller.text, isEmpty);
    expect(scroll.extentBefore, isZero);
    expect(scroll.extentAfter, isZero);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
