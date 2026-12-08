import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/chapters/both_ends_chapter.dart';

/// The message every list opens on, in the middle of its pane.
const _reading = 'Sold 84 shirts!';

Future<void> _pumpChapter(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, _) => const CoilTheme(
        data: CoilThemeData.light,
        child: BothEndsChapter(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _list({required bool turns, bool reverse = false}) => turns
    ? find.byType(TurnScrollView<Object>)
    : find.byWidgetPredicate((w) => w is ListView && w.reverse == reverse);

/// Where [text] is laid out inside [list], relative to the list, on screen
/// or just past it.
Offset _where(WidgetTester tester, Finder list, String text) =>
    tester.getTopLeft(
      find.descendant(
        of: list,
        matching: find.text(text, skipOffstage: false),
        skipOffstage: false,
      ),
    ) -
    tester.getTopLeft(list);

Future<void> _press(WidgetTester tester, String key) async {
  final button = find.byKey(Key(key));
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  for (final size in const [Size(1280, 820), Size(390, 844)]) {
    testWidgets('older messages move only ListView, new ones only the '
        'reversed ListView, and TurnScrollView neither (${size.width})', (
      tester,
    ) async {
      await _pumpChapter(tester, size);
      final list = _list(turns: false);
      final reversed = _list(turns: false, reverse: true);
      final turns = _list(turns: true);

      // Every list opens with the same message on screen.
      for (final pane in [list, reversed, turns]) {
        final y = _where(tester, pane, _reading).dy;
        expect(y, greaterThan(0));
        expect(y, lessThan(tester.getSize(pane).height));
      }

      var before = {
        for (final pane in [list, reversed, turns])
          pane: _where(tester, pane, _reading),
      };
      await _press(tester, 'chapter.both_ends.older');
      expect(_where(tester, list, _reading).dy, greaterThan(before[list]!.dy));
      expect(_where(tester, reversed, _reading), before[reversed]);
      expect(_where(tester, turns, _reading), before[turns]);
      // Thursday loaded; Wednesday is next.
      expect(find.text('Load Wednesday above'), findsOneWidget);

      before = {
        for (final pane in [list, reversed, turns])
          pane: _where(tester, pane, _reading),
      };
      await _press(tester, 'chapter.both_ends.newer');
      expect(_where(tester, list, _reading), before[list]);
      expect(
        _where(tester, reversed, _reading).dy,
        lessThan(before[reversed]!.dy),
      );
      expect(_where(tester, turns, _reading), before[turns]);
    });
  }
}
