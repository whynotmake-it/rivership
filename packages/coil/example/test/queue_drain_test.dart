import 'package:coil/coil.dart';
import 'package:coil_example/src/app.dart';
import 'package:coil_example/src/widgets/chat_composer.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Stop after a manual resume cancels the queued auto-send', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1200, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const CoilCatalogApp(devTools: false));
    await tester.pumpAndSettle();
    final link = find.descendant(
      of: find.byType(CoilSidebar),
      matching: find.text('QueuedStack'),
    );
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link.hitTestable());
    await tester.pumpAndSettle();
    final composer = find.byType(ChatComposer);
    final field = find.descendant(
      of: composer,
      matching: find.byType(EditableText),
    );
    Finder action(String label) => find
        .descendant(of: composer, matching: find.bySemanticsLabel(label))
        .hitTestable();

    await tester.enterText(field, 'Please keep this in the queue');
    await tester.pumpAndSettle();
    await tester.tap(action('Queue'));
    final deadline = tester.binding.clock.fromNowBy(
      const Duration(seconds: 10),
    );
    while (action('Resume').evaluate().isEmpty) {
      if (tester.binding.clock.now().isAfter(deadline)) {
        fail('The first reply did not finish');
      }
      await tester.pump(const Duration(milliseconds: 32));
    }
    await tester.tap(action('Resume'));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(action('Stop'));
    await tester.pumpAndSettle();
    final queued = tester.widget<ChatQueue>(find.byType(ChatQueue)).messages;
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(tester.widget<ChatQueue>(find.byType(ChatQueue)).messages, queued);
    expect(action('Resume'), findsOneWidget);
    expect(action('Stop'), findsNothing);
  });
}
