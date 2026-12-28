import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/chapters/hold_place_chapter.dart';
import 'package:turns_example/src/course/chat.dart';

Future<void> _pumpChapter(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, _) => const CoilTheme(
        data: CoilThemeData.light,
        child: HoldPlaceChapter(),
      ),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Finder _pane(Type list) => find
    .ancestor(
      of: find.byType(list),
      matching: find.byType(Stack),
    )
    .first;

/// The outlined message in the pane holding a [list].
Finder _reading(Type list) => find.descendant(
  of: find.byType(list),
  matching: find.byWidgetPredicate(
    (w) => w is ChatBubble && w.reading,
    skipOffstage: false,
  ),
  skipOffstage: false,
);

/// The top message fully on screen in the pane holding a [list].
ChatBubble _topBubble(WidgetTester tester, Type list) {
  final pane = tester.getRect(_pane(list));
  final bubbles =
      find
          .descendant(of: find.byType(list), matching: find.byType(ChatBubble))
          .evaluate()
          .map((e) => e.widget as ChatBubble)
          .where((b) {
            final rect = tester.getRect(find.byWidget(b));
            return rect.top >= pane.top && rect.bottom <= pane.bottom;
          })
          .toList()
        ..sort(
          (a, b) => tester
              .getRect(find.byWidget(a))
              .top
              .compareTo(tester.getRect(find.byWidget(b)).top),
        );
  return bubbles.first;
}

/// Where [finder] is inside the pane holding a [list], so scrolling the
/// page around the stage does not count.
double _topIn(WidgetTester tester, Type list, Finder finder) =>
    tester.getRect(finder).top - tester.getRect(_pane(list)).top;

Future<void> _loadPhotos(WidgetTester tester) async {
  final button = find.byKey(const Key('chapter.hold.photos'));
  await tester.ensureVisible(button);
  await _settle(tester);
  await tester.tap(button);
  await _settle(tester);
}

void main() {
  for (final size in const [Size(1280, 820), Size(390, 844)]) {
    testWidgets(
      'at ${size.width.round()} px, photos loading around the message you '
      'read move it in the reversed ListView and not in TurnScrollView',
      (tester) async {
        await _pumpChapter(tester, size);
        // Bring the whole stage on screen, as a reader would.
        await tester.ensureVisible(find.byType(TurnScrollView<Object>));
        await _settle(tester);

        const turns = TurnScrollView<Object>;
        final listBefore = _topIn(tester, ListView, _reading(ListView));
        final turnsBefore = _topIn(tester, turns, _reading(turns));

        await _loadPhotos(tester);

        final turnsAfter = _topIn(tester, turns, _reading(turns));
        expect((turnsAfter - turnsBefore).abs(), lessThan(0.5));
        // The reversed list pushes it up by what the photos below it
        // added, far enough that it may leave the screen.
        final listAfter = _topIn(tester, ListView, _reading(ListView));
        expect(listBefore - listAfter, greaterThan(40));
      },
    );
  }

  testWidgets(
    'scrolled so a photo is cut off at the top of TurnScrollView, the '
    'message under it stays put while the photo loads',
    (tester) async {
      await _pumpChapter(tester, const Size(1280, 820));
      await tester.ensureVisible(find.byType(TurnScrollView<Object>));
      await _settle(tester);
      const turns = TurnScrollView<Object>;

      // Scroll up until the goat photo's message is cut off by the top edge.
      Finder bubble(int id) => find.descendant(
        of: find.byType(turns),
        matching: find.byWidgetPredicate(
          (w) => w is ChatBubble && w.line.id == id,
          skipOffstage: false,
        ),
        skipOffstage: false,
      );
      const photo = 6;
      final paneTop = tester.getRect(_pane(turns)).top;
      await tester.drag(
        find.byType(turns),
        Offset(0, paneTop - 30 - tester.getRect(bubble(photo)).top),
      );
      await _settle(tester);
      final cut = tester.getRect(bubble(photo));
      expect(cut.top, lessThan(paneTop));
      expect(cut.bottom, greaterThan(paneTop));

      // The message under it, the first one whose top is on screen.
      final under = bubble(photo + 1);
      final before = _topIn(tester, turns, under);
      expect(before, greaterThan(0));

      await _loadPhotos(tester);

      expect((_topIn(tester, turns, under) - before).abs(), lessThan(0.5));
      // The outlined message is the one turns holds: the one in the middle
      // of the pane.
      final pane = tester.getRect(_pane(turns));
      double offMiddle(ChatBubble b) =>
          (tester.getRect(find.byWidget(b)).center.dy - pane.center.dy).abs();
      final onScreen = find
          .descendant(of: find.byType(turns), matching: find.byType(ChatBubble))
          .evaluate()
          .map((e) => e.widget as ChatBubble)
          .where((b) => pane.contains(tester.getRect(find.byWidget(b)).center));
      final middle = onScreen.reduce(
        (a, b) => offMiddle(a) <= offMiddle(b) ? a : b,
      );
      expect(
        tester.widget<ChatBubble>(_reading(turns)).line.id,
        middle.line.id,
      );
    },
  );

  testWidgets(
    'at the bottom of TurnScrollView, the message you read stays put while '
    'the photos around it load',
    (tester) async {
      await _pumpChapter(tester, const Size(390, 844));
      await tester.ensureVisible(find.byType(TurnScrollView<Object>));
      await _settle(tester);
      const turns = TurnScrollView<Object>;

      await tester.drag(find.byType(turns), const Offset(0, -2000));
      await _settle(tester);
      final position = tester
          .widget<TurnScrollView<Object>>(find.byType(turns))
          .controller!
          .position;
      expect(position.pixels, closeTo(position.maxScrollExtent, 1));
      final before = {
        for (final bubble
            in find
                .descendant(
                  of: find.byType(turns),
                  matching: find.byType(ChatBubble),
                )
                .evaluate()
                .map((e) => e.widget as ChatBubble))
          bubble.line.id: _topIn(tester, turns, find.byWidget(bubble)),
      };

      await _loadPhotos(tester);

      final reading = _reading(turns);
      final id = tester.widget<ChatBubble>(reading).line.id;
      expect(
        (_topIn(tester, turns, reading) - before[id]!).abs(),
        lessThan(0.5),
      );
    },
  );

  testWidgets(
    'after you scroll TurnScrollView yourself, the top message on screen '
    'stays put while photos load',
    (tester) async {
      await _pumpChapter(tester, const Size(1280, 820));
      await tester.ensureVisible(find.byType(TurnScrollView<Object>));
      await _settle(tester);

      await tester.drag(
        find.byType(TurnScrollView<Object>),
        const Offset(0, -90),
      );
      await _settle(tester);

      const turns = TurnScrollView<Object>;
      final top = _topBubble(tester, turns);
      final held = find.descendant(
        of: find.byType(turns),
        matching: find.byWidgetPredicate(
          (w) => w is ChatBubble && w.line.id == top.line.id,
        ),
      );
      final before = _topIn(tester, turns, held);

      await _loadPhotos(tester);

      expect((_topIn(tester, turns, held) - before).abs(), lessThan(0.5));
    },
  );
}
