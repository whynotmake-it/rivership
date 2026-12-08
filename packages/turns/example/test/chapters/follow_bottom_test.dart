import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/chapters/follow_bottom_chapter.dart';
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
        child: FollowBottomChapter(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

final _list = find.byType(TurnScrollView<int>);

/// Lets [duration] pass, frame by frame, as messages arrive.
Future<void> _wait(WidgetTester tester, Duration duration) async {
  const frame = Duration(milliseconds: 50);
  for (var t = Duration.zero; t < duration; t += frame) {
    await tester.pump(frame);
  }
}

/// The newest message in the chat.
Finder _newest(WidgetTester tester) {
  final bubbles = find.descendant(
    of: _list,
    matching: find.byType(ChatBubble),
    skipOffstage: false,
  );
  final newest = bubbles
      .evaluate()
      .map((e) => (e.widget as ChatBubble).line.id)
      .reduce((a, b) => a > b ? a : b);
  return find.byWidgetPredicate(
    (w) => w is ChatBubble && w.line.id == newest,
    skipOffstage: false,
  );
}

int _newestId(WidgetTester tester) =>
    (tester.widget(_newest(tester)) as ChatBubble).line.id;

/// Waits for the next [count] messages to arrive and, once each has had
/// time to be followed, checks that it is in view.
Future<void> _expectFollowed(WidgetTester tester, {int count = 3}) async {
  for (var i = 0; i < count; i++) {
    final before = _newestId(tester);
    for (var t = 0; t < 60 && _newestId(tester) == before; t++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(_newestId(tester), greaterThan(before));
    await _wait(tester, const Duration(milliseconds: 900));
    expect(_fullyInView(tester, _newest(tester)), isTrue);
  }
}

/// Whether [message] is entirely inside the list's viewport.
bool _fullyInView(WidgetTester tester, Finder message) {
  final list = tester.getRect(_list);
  final rect = tester.getRect(message);
  return rect.top >= list.top - 0.5 && rect.bottom <= list.bottom + 0.5;
}

/// The message across the middle of the list, as you would read it.
Finder _middle(WidgetTester tester) {
  final middle = tester.getRect(_list).center.dy;
  final hit = find
      .descendant(of: _list, matching: find.byType(ChatBubble))
      .evaluate()
      .firstWhere((e) {
        final rect = tester.getRect(find.byWidget(e.widget));
        return rect.top <= middle && rect.bottom >= middle;
      }, orElse: () => throw StateError('No message across the middle'));
  final id = (hit.widget as ChatBubble).line.id;
  return find.byWidgetPredicate((w) => w is ChatBubble && w.line.id == id);
}

void main() {
  for (final size in const [Size(1280, 820), Size(390, 844)]) {
    testWidgets('follows new messages, lets go on a scroll, and follows '
        'again after Jump to latest (${size.width})', (tester) async {
      await _pumpChapter(tester, size);
      final start = find.byKey(const Key('chapter.follow.start'));
      await tester.ensureVisible(start);
      await tester.pumpAndSettle();
      await tester.tap(start);

      // At the bottom, every new message is followed into view.
      await tester.pump();
      await _expectFollowed(tester);
      expect(find.byKey(const Key('chapter.follow.jump')), findsNothing);

      // Scroll up to read: the list lets go. Messages keep arriving below,
      // and the one you are reading stays exactly where it was.
      final newestBefore = _newestId(tester);
      await tester.timedDrag(
        _list,
        const Offset(0, 300),
        const Duration(milliseconds: 300),
      );
      await _wait(tester, const Duration(milliseconds: 600));
      final reading = _middle(tester);
      final before = tester.getRect(reading);
      await _wait(tester, const Duration(seconds: 4));
      expect(tester.getRect(reading), before);

      // Jump to latest brings you down, and the list follows again.
      final jump = find.byKey(const Key('chapter.follow.jump'));
      expect(jump, findsOneWidget);
      await tester.tap(jump);
      await _wait(tester, const Duration(seconds: 1));
      // What arrived while you were reading is there, and in view.
      expect(_newestId(tester), greaterThan(newestBefore + 2));
      expect(_fullyInView(tester, _newest(tester)), isTrue);
      await _expectFollowed(tester);

      await tester.tap(start); // Pause, so no timer outlives the test.
      await tester.pumpAndSettle();
    });
  }
}
