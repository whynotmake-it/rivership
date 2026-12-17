import 'package:coil/coil.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/select_harness.dart';

Widget _queue({required ValueChanged<CoilQueuedMessage> onEdit}) {
  var messages = const [
    CoilQueuedMessage(id: 'a', child: Text('First')),
    CoilQueuedMessage(id: 'b', child: Text('Second')),
  ];
  return testApp(
    tier: CoilTier.pointer,
    home: Center(
      child: StatefulBuilder(
        builder: (context, setState) => CoilQueuedStack(
          messages: messages,
          onChanged: (next) => setState(() => messages = next),
          onEdit: onEdit,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('a message action works without hover or accessible navigation', (
    tester,
  ) async {
    var copied = false;
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.pointer,
        home: Center(
          child: CoilChatMessage(
            sender: CoilChatSender.assistant,
            entrance: .none,
            actions: [
              CoilChatMessageAction(
                label: const Text('Copy message'),
                icon: const CoilIcon(CoilIconRole.copy, semanticLabel: 'Copy'),
                onPressed: () => copied = true,
              ),
            ],
            child: const Text('Hello'),
          ),
        ),
      ),
    );
    tester.semantics.tap(find.semantics.byLabel('Copy'));
    expect(copied, isTrue);
  });

  testWidgets('the front message can be removed without hovering', (
    tester,
  ) async {
    await tester.pumpWidget(_queue(onEdit: (_) => fail('Expected Remove')));
    tester.semantics.customAction(
      find.semantics.byLabel(RegExp('First')),
      const CustomSemanticsAction(label: 'Remove'),
    );
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel(RegExp('First')), findsNothing);
    expect(find.semantics.byLabel('Queued message 1 of 1\nSecond'), findsOne);
  });

  testWidgets('Delete leaves the next queued message ready to edit', (
    tester,
  ) async {
    Object? edited;
    await tester.pumpWidget(_queue(onEdit: (message) => edited = message.id));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(edited, 'b');
  });
}
