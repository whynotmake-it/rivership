import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/chapters/jump_anywhere_chapter.dart';
import 'package:turns_example/src/course/chat.dart';

Future<void> _settle(WidgetTester tester, {int frames = 30}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The message at the top of the pane holding a [list].
int _topMessage(WidgetTester tester, Type list) {
  final pane = tester.getRect(
    find.ancestor(of: find.byType(list), matching: find.byType(Stack)).first,
  );
  ChatBubble? top;
  var topY = double.infinity;
  for (final element
      in find
          .descendant(of: find.byType(list), matching: find.byType(ChatBubble))
          .evaluate()) {
    final rect = tester.getRect(find.byWidget(element.widget));
    // The first message whose text is below the pane's top edge.
    if (rect.bottom <= pane.top + 12 || rect.top >= pane.bottom) continue;
    if (rect.top < topY) {
      topY = rect.top;
      top = element.widget as ChatBubble;
    }
  }
  return top!.line.id;
}

/// The value in the result card of the pane holding a [list], on the row
/// named [label].
String _card(WidgetTester tester, Type list, String label) {
  final pane = find
      .ancestor(of: find.byType(list), matching: find.byType(Stack))
      .last;
  final row = find.ancestor(
    of: find.descendant(of: pane, matching: find.text(label)),
    matching: find.byType(Row),
  );
  final texts = find
      .descendant(of: row.first, matching: find.byType(Text))
      .evaluate()
      .map((e) => (e.widget as Text).data!)
      .toList();
  return texts.last;
}

int _rowsBuilt(WidgetTester tester, Type list) =>
    int.parse(_card(tester, list, 'Rows built').replaceAll(',', ''));

double _longestFrameMs(WidgetTester tester, Type list) {
  final label = find.text('Longest frame').evaluate().isEmpty
      ? 'Frame'
      : 'Longest frame';
  return double.parse(_card(tester, list, label).split(' ').first);
}

Future<void> _tap(WidgetTester tester, Key key) async {
  final button = find.byKey(key);
  await tester.ensureVisible(button);
  await _settle(tester, frames: 4);
  await tester.tap(button);
  // Long enough for a flight to land and settle.
  await _settle(tester, frames: 80);
}

void main() {
  for (final size in const [Size(1280, 820), Size(390, 844)]) {
    testWidgets(
      'at ${size.width.round()} px, TurnScrollView lands on each message '
      'you ask for in short frames, and ListView only jumps when you ask, '
      'off target, building every row on the way in one long frame',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            builder: (context, _) => const CoilTheme(
              data: CoilThemeData.light,
              child: JumpAnywhereChapter(),
            ),
          ),
        );
        await _settle(tester);
        const turns = TurnScrollView<Object>;
        final listStart = _topMessage(tester, ListView);

        // Only TurnScrollView goes.
        await _tap(tester, const Key('chapter.jump.go'));
        expect(_topMessage(tester, turns), 4812);
        expect(_topMessage(tester, ListView), listStart);

        // Then ListView, when asked: it misses, building every row on the
        // way, in a frame far longer than any of TurnScrollView's.
        await _tap(tester, const Key('chapter.jump.list'));
        final listLanded = _topMessage(tester, ListView);
        expect(listLanded, isNot(4812));
        final listBuilt = _rowsBuilt(tester, ListView);
        final turnsBuilt = _rowsBuilt(tester, turns);
        expect(listBuilt, greaterThan(listLanded - 100));
        expect(turnsBuilt * 20, lessThan(listBuilt));
        expect(
          _longestFrameMs(tester, turns) * 3,
          lessThan(_longestFrameMs(tester, ListView)),
        );

        // Further forward, then back past where it started: still exact,
        // still one screenful, and ListView stays where it was.
        await _tap(tester, const Key('chapter.jump.go'));
        expect(_topMessage(tester, turns), 9137);
        expect(_topMessage(tester, ListView), listLanded);
        await _tap(tester, const Key('chapter.jump.go'));
        expect(_topMessage(tester, turns), 1206);
        expect(_rowsBuilt(tester, turns) * 20, lessThan(9137 - 1206));
      },
    );
  }
}
