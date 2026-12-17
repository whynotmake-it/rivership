import 'dart:ui' show SemanticsAction;

import 'package:coil/coil.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/select_harness.dart';

void main() {
  testWidgets('a dismissed card stops taking keyboard and screen reader '
      'actions as soon as it starts leaving', (tester) async {
    final dismissed = ValueNotifier(false);
    addTearDown(dismissed.dispose);
    final actions = <String>[];
    await tester.pumpWidget(
      testApp(
        home: Center(
          child: ValueListenableBuilder(
            valueListenable: dismissed,
            builder: (context, leaving, _) => CoilCardStack(
              items: [
                CoilCardStackItem(
                  key: const ValueKey('draft'),
                  leaving: leaving,
                  child: CoilButton(
                    onPressed: () {
                      actions.add('discard');
                      dismissed.value = true;
                    },
                    child: const Text('Discard draft'),
                  ),
                ),
                CoilCardStackItem(
                  key: const ValueKey('message'),
                  child: CoilButton(
                    onPressed: () => actions.add('reply'),
                    child: const Text('Reply'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(actions, ['discard']);
    expect(find.semantics.byLabel('Discard draft'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(actions, ['discard']);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(actions, ['discard', 'reply']);
    tester.semantics.performAction(
      find.semantics.byLabel('Reply'),
      SemanticsAction.tap,
    );
    await tester.pumpAndSettle();
    expect(actions, ['discard', 'reply', 'reply']);
  });
}
