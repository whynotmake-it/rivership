import 'dart:ui' show SemanticsValidationResult;

import 'package:coil/coil.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/select_harness.dart';

class _SaveDraft extends Intent {
  const _SaveDraft();
}

void main() {
  testWidgets('button names replace content without losing keyboard actions', (
    tester,
  ) async {
    String? focused;
    String? pressed;
    await tester.pumpWidget(
      testApp(
        home: Center(
          child: Row(
            children: [
              CoilButton(
                semanticLabel: 'Save draft',
                onFocusChange: (hasFocus) {
                  if (hasFocus) focused = 'save';
                },
                onPressed: () => pressed = 'save',
                child: const Text('Save'),
              ),
              CoilButton.icon(
                semanticLabel: 'Discard draft',
                onFocusChange: (hasFocus) {
                  if (hasFocus) focused = 'discard';
                },
                onPressed: () => pressed = 'discard',
                icon: const Icon(IconData(0xe001), semanticLabel: 'Trash'),
              ),
            ],
          ),
        ),
      ),
    );
    for (final (label, action) in [
      ('Save draft', 'save'),
      ('Discard draft', 'discard'),
    ]) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(label: label, isButton: true, hasTapAction: true),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focused, action);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(pressed, action);
    }
  });

  testWidgets('a responsive field keeps the draft and editing selection '
      'when resized and when the owner relinquishes the controller', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    late StateSetter update;
    var wide = false;
    var external = true;
    String? submitted;
    await tester.pumpWidget(
      testApp(
        home: Center(
          child: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return SizedBox(
                width: wide ? 600 : 300,
                child: CoilField(
                  label: const Text('Title'),
                  orientation: CoilFieldOrientation.responsive,
                  child: CoilInput(
                    controller: external ? controller : null,
                    focusNode: focus,
                    onSubmitted: (text) => submitted = text,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'Draft title');
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    await tester.pump();
    update(() => external = false);
    await tester.pump();
    controller.clear();
    update(() => wide = true);
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(submitted, ' title');
  });

  testWidgets('multiline shortcuts respect composition and tap groups '
      'include the slots and a separate companion', (tester) async {
    final group = Object();
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    String? saved;
    var outside = false;
    await tester.pumpWidget(
      testApp(
        home: Column(
          children: [
            CoilInput.multiline(
              groupId: group,
              controller: controller,
              trailing: const Text('Unit'),
              onTapOutside: (_) => outside = true,
              shortcuts: const {
                SingleActivator(LogicalKeyboardKey.enter): _SaveDraft(),
              },
              actions: {
                _SaveDraft: CallbackAction<_SaveDraft>(
                  onInvoke: (_) => saved = controller.text,
                ),
              },
            ),
            TextFieldTapRegion(groupId: group, child: const Text('Preview')),
            const TextFieldTapRegion(child: Text('Other field')),
          ],
        ),
      ),
    );
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    await tester.tap(find.text('Unit'));
    await tester.tap(find.text('Preview'));
    expect(outside, isFalse);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'に',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 1),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(saved, isNull);
    tester.testTextInput.enterText('日本');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(saved, '日本');
    await tester.tap(find.text('Other field'));
    expect(outside, isTrue);
  });

  testWidgets('a select label focuses without picking; both variants '
      'announce the name, selection and error', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    String? choice;
    await tester.pumpWidget(
      testApp(
        home: Column(
          children: [
            CoilField(
              label: const Text('Fruit'),
              error: const Text('Choose another'),
              child: CoilSelect(
                focusNode: focus,
                options: fruits,
                value: 'grapes',
                onChanged: (value) => choice = value,
              ),
            ),
            const CoilMultiSelect(
              semanticLabel: 'Alternatives',
              invalid: true,
              options: fruits,
              values: {'orange', 'mango'},
              onChanged: null,
            ),
          ],
        ),
      ),
    );
    final fruit = tester.getSemantics(find.text('Fruit')).getSemanticsData();
    expect(fruit.label, contains('Fruit'));
    expect(fruit.value, 'Grapes');
    expect(fruit.validationResult, SemanticsValidationResult.invalid);
    final alternatives = tester
        .getSemantics(find.bySemanticsLabel('Alternatives'))
        .getSemanticsData();
    expect(alternatives.value, contains('Orange'));
    expect(alternatives.value, contains('Mango'));
    expect(alternatives.validationResult, SemanticsValidationResult.invalid);
    await tester.tap(find.text('Fruit'));
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(choice, isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    // The disabled selection remains checked, but Enter must have a usable
    // target. Moving that target isn't a selection change.
    expect(
      tester.getSemantics(find.text('Apple')),
      isSemantics(isFocused: true, isSelected: false),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(
      tester.getSemantics(find.text('Banana')),
      isSemantics(isFocused: true, isSelected: false),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(choice, isNull);
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(choice, 'apple');
  });
}
