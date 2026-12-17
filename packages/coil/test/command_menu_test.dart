import 'dart:async';

import 'package:coil/coil.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/select_harness.dart';

Widget _opener(List<String> log) => Builder(
  builder: (context) => Center(
    child: CoilButton(
      onPressed: () => showCoilCommandMenu(
        context: context,
        entries: [
          const CoilMenuLabel(Text('Go to')),
          CoilAction(
            label: const Text('Inbox'),
            searchText: 'Inbox',
            onPressed: () => log.add('inbox'),
          ),
          CoilAction(
            label: const Text('Settings'),
            searchText: 'Settings',
            onPressed: () => log.add('settings'),
          ),
        ],
      ),
      child: const Text('Open'),
    ),
  ),
);

void main() {
  testWidgets('inline results survive host rebuilds and stop announcing '
      'selection when focus leaves', (tester) async {
    final tick = ValueNotifier(0);
    addTearDown(tick.dispose);
    final request = Completer<List<CoilMenuEntry>>();
    final calls = <String>[];
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.pointer,
        home: Column(
          children: [
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: tick,
                builder: (_, version, _) => CoilCommandMenu.inline(
                  entries: const [],
                  onClose: (_) {},
                  search: (query) {
                    calls.add('$query at $version');
                    return request.future;
                  },
                ),
              ),
            ),
            CoilButton(onPressed: () {}, child: const Text('Done')),
          ],
        ),
      ),
    );
    final field = find.byType(EditableText);
    await tester.enterText(field, 'open');
    tick.value++;
    await tester.pump();
    request.complete([
      CoilAction(label: const Text('Open file'), onPressed: () {}),
      CoilAction(label: const Text('Open project'), onPressed: () {}),
    ]);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    tick.value++;
    await tester.pumpAndSettle();
    final result = find.text('Open project');
    expect(calls, ['open at 0']);
    expect(tester.getSemantics(result).flagsCollection.isLiveRegion, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isFalse);
    expect(tester.getSemantics(result).flagsCollection.isLiveRegion, isFalse);
  });

  testWidgets('inline search owns ranking, not the route, and the active '
      'command follows keyboard navigation rather than caret moves', (
    tester,
  ) async {
    final log = <String>[];
    final matches = [
      const CoilMenuLabel(Text('Suggested')),
      CoilAction(
        label: const Text('Save a copy'),
        onPressed: () => log.add('copy'),
      ),
      const CoilAction(label: Text('Archive')),
      CoilAction(
        label: const Text('Export'),
        onPressed: () => log.add('export'),
      ),
    ];
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.pointer,
        home: Column(
          children: [
            CoilButton(
              onPressed: () => log.add('back'),
              child: const Text('Back'),
            ),
            Expanded(
              child: CoilCommandMenu.inline(
                semanticLabel: 'Find a command',
                autofocus: true,
                entries: const [],
                search: (query) {
                  log.add(query);
                  return matches;
                },
                onClose: (reason) => log.add(reason.name),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final field = find.byType(EditableText);
    expect(tester.getSemantics(field).label, 'Find a command');
    await tester.enterText(field, 'download');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('Export')),
      isSemantics(
        label: 'Export',
        isLiveRegion: true,
        isSelected: true,
        hasSelectedState: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
      ),
    );
    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(log, ['download', 'selected', 'export']);
    log.clear();

    // A cached result list is still a new search and starts at its first row.
    await tester.enterText(field, 'dl');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(log, ['dl', 'selected', 'copy', 'escape', 'back']);
  });

  testWidgets('a filtered touch submenu opens its own children and exposes '
      'their accessible names', (tester) async {
    useScreen(tester, TestScreen.phone);
    final log = <String>[];
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.touch,
        home: CoilCommandMenu.inline(
          entries: [
            const CoilAction(label: Text('Copy'), searchText: 'Copy'),
            CoilSubmenu(
              label: const Text('Share'),
              semanticLabel: 'Share this page',
              searchText: 'Share',
              entries: [
                CoilAction(
                  label: const Text('Mail'),
                  semanticLabel: 'Send by email',
                  onPressed: () => log.add('mail'),
                ),
              ],
            ),
          ],
          onClose: (reason) => log.add(reason.name),
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'sha');
    await tester.pumpAndSettle();
    tester.semantics.tap(find.semantics.byLabel('Share this page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share')); // Back to the filtered results.
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    tester.semantics.tap(find.semantics.byLabel('Send by email'));
    await tester.pumpAndSettle();
    expect(log, ['selected', 'mail']);
  });

  testWidgets('only the latest search can publish or run, including after '
      'clearing, failure and dismissal', (tester) async {
    useScreen(tester, TestScreen.phone);
    final requests = <String, Completer<List<CoilMenuEntry>>>{};
    final log = <String>[];
    CoilAction action(String label) =>
        CoilAction(label: Text(label), onPressed: () => log.add(label));
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.touch,
        home: Builder(
          builder: (context) => CoilButton(
            onPressed: () => showCoilCommandMenu(
              context: context,
              entries: [action('Inbox')],
              search: (query) {
                final request = Completer<List<CoilMenuEntry>>();
                requests[query] = request;
                return request.future;
              },
              loading: const Text('Finding projects'),
              error: const Text('Offline'),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final field = find.byType(EditableText);
    Future<void> type(String text) async {
      await tester.enterText(field, text);
      await tester.pumpAndSettle();
    }

    await type('a');
    await type('ab');
    requests['ab']!.complete([action('First'), action('Second')]);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await type('abc');
    expect(
      tester
          .getSemantics(find.text('Finding projects'))
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    requests['abc']!.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('Offline')).flagsCollection.isLiveRegion,
      isTrue,
    );
    expect(log, isEmpty);

    await type('x');
    await type('');
    requests['x']!.complete([action('Stale')]);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(find.text('Inbox')).label, 'Inbox');
    await type('y');
    await type(' yes ');
    requests['yes']!.complete([
      const CoilAction(label: Text('Disabled')),
      action('Open website'),
    ]);
    requests['a']!.complete([action('Late')]);
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(log, ['Open website']);
    requests['y']!.completeError(StateError('after dismissal'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('typing filters and Enter closes, then runs the match', (
    tester,
  ) async {
    useScreen(tester, TestScreen.desktop);
    final log = <String>[];
    await tester.pumpWidget(
      testApp(tier: CoilTier.pointer, home: _opener(log)),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'set');
    await tester.pumpAndSettle();
    expect(find.text('Inbox'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(log, ['settings']);
    expect(find.byType(EditableText), findsNothing);
  });

  testWidgets('Escape closes it', (tester) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(tier: CoilTier.pointer, home: _opener([])),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Inbox'), findsNothing);
  });

  testWidgets('on a phone the panel and its search field stay put', (
    tester,
  ) async {
    useScreen(tester, TestScreen.phone);
    final trigger = FocusNode();
    addTearDown(trigger.dispose);
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.touch,
        home: Builder(
          builder: (context) => Center(
            child: CoilButton(
              focusNode: trigger,
              onPressed: () => showCoilCommandMenu(
                context: context,
                entries: [
                  for (var i = 0; i < 30; i++)
                    CoilAction(
                      label: Text('Item $i'),
                      searchText: 'Item $i',
                      onPressed: () {},
                    ),
                ],
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    // Opened from the keyboard, so the trigger holds focus.
    trigger.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    // The rows' text, not the search field's.
    Finder row(String text) =>
        find.byWidgetPredicate((w) => w is Text && w.data == text);
    final field = find.byType(EditableText);
    final panel = find.byType(CoilSheetPanel);
    final fieldRect = tester.getRect(field);
    final panelRect = tester.getRect(panel);

    // Filtering down to a few results, then to none, moves neither.
    await tester.enterText(field, 'Item 29');
    await tester.pumpAndSettle();
    expect(row('Item 29'), findsOneWidget);
    expect(row('Item 3'), findsNothing);
    expect(tester.getRect(field), fieldRect);
    expect(tester.getRect(panel), panelRect);
    await tester.enterText(field, 'nothing like it');
    await tester.pumpAndSettle();
    expect(find.text('No results'), findsOneWidget);
    expect(tester.getRect(field), fieldRect);
    expect(tester.getRect(panel), panelRect);
    // The empty state sits right under the search line, not centered in
    // the stable panel.
    final empty = tester.getTopLeft(find.text('No results')).dy;
    expect(empty, greaterThan(fieldRect.bottom));
    expect(empty, lessThan(panelRect.center.dy));

    // The keyboard takes room from the bottom: the field stays where it is.
    const keyboard = 300.0;
    tester.view.viewInsets = const FakeViewPadding(bottom: keyboard * 2);
    await tester.pumpAndSettle();
    expect(tester.getRect(field), fieldRect);
    expect(
      tester.getRect(panel).bottom,
      lessThanOrEqualTo(TestScreen.phone.size.height - keyboard),
    );
    expect(tester.getRect(panel).bottom, lessThan(panelRect.bottom));

    // The list scrolls under a finger; the menu stays open.
    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(row('Item 0')).dy;
    await tester.drag(row('Item 2'), const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsOneWidget);
    expect(tester.getTopLeft(row('Item 0')).dy, lessThan(before));
    expect(tester.getRect(panel).left, panelRect.left);

    // A sideways swipe throws the panel away and hands focus back to what
    // opened it.
    await tester.fling(row('Item 6'), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsNothing);
    expect(trigger.hasFocus, isTrue);
  });

  testWidgets('a short pick list on a phone can hug its rows and keep the '
      'keyboard down until the field is tapped', (tester) async {
    useScreen(tester, TestScreen.phone);
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.touch,
        home: Builder(
          builder: (context) => Center(
            child: CoilButton(
              onPressed: () => showCoilCommandMenu(
                context: context,
                autofocus: false,
                holdHeight: false,
                entries: [
                  for (var i = 0; i < 3; i++)
                    CoilAction(
                      label: Text('Chat $i'),
                      searchText: 'Chat $i',
                      onPressed: () {},
                    ),
                ],
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final field = find.byType(EditableText);
    EditableText editable() => tester.widget<EditableText>(field);
    expect(editable().focusNode.hasFocus, isFalse);
    // The panel ends near its last row instead of filling the screen.
    final panel = tester.getRect(find.byType(CoilSheetPanel));
    expect(panel.height, lessThan(TestScreen.phone.size.height / 2));
    expect(
      panel.bottom - tester.getRect(find.text('Chat 2')).bottom,
      lessThan(panel.height / 2),
    );

    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(editable().focusNode.hasFocus, isTrue);
  });

  testWidgets('on a phone a downward swipe closes the menu only from the top '
      'of its list, and otherwise scrolls the list', (tester) async {
    useScreen(tester, TestScreen.phone);
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.touch,
        home: Builder(
          builder: (context) => Center(
            child: CoilButton(
              onPressed: () => showCoilCommandMenu(
                context: context,
                entries: [
                  for (var i = 0; i < 30; i++)
                    CoilAction(
                      label: Text('Item $i'),
                      searchText: 'Item $i',
                      onPressed: () {},
                    ),
                ],
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    Finder row(String text) =>
        find.byWidgetPredicate((w) => w is Text && w.data == text);
    final field = find.byType(EditableText);
    expect(field, findsOneWidget);

    // Scrolled down a little, a downward drag scrolls the list back.
    await tester.drag(row('Item 2'), const Offset(0, -150));
    await tester.pumpAndSettle();
    final scrolled = tester.getTopLeft(row('Item 3')).dy;
    await tester.drag(row('Item 3'), const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(field, findsOneWidget);
    expect(tester.getTopLeft(row('Item 3')).dy, greaterThan(scrolled));

    // A fling that began scrolled scrolls the list to its top and stays.
    await tester.fling(row('Item 3'), const Offset(0, 600), 1500);
    await tester.pumpAndSettle();
    expect(field, findsOneWidget);

    // From the top, a downward fling throws the panel away.
    await tester.fling(row('Item 3'), const Offset(0, 600), 1500);
    await tester.pumpAndSettle();
    expect(field, findsNothing);
  });
}
