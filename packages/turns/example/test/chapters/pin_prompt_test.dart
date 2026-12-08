import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/chapters/pin_prompt_chapter.dart';

const _question = 'How do I bring my sourdough starter back to life?';

/// The answer, one text that grows as it streams.
final _answer = find.textContaining('Good news:');

Future<void> _pumpChapter(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, _) => const CoilTheme(
        data: CoilThemeData.light,
        child: PinPromptChapter(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

final _reversed = find.byWidgetPredicate((w) => w is ListView && w.reverse);
final _turns = find.byType(TurnScrollView<Object>);

/// Where [text] is laid out in [list], as a rect relative to the list, or
/// null when the list has not laid it out.
Rect? _rectIn(WidgetTester tester, Finder list, Finder text) {
  final found = find.descendant(
    of: list,
    matching: text,
    skipOffstage: false,
  );
  if (found.evaluate().isEmpty) return null;
  return tester.getRect(found.first).shift(-tester.getTopLeft(list));
}

bool _onScreen(WidgetTester tester, Finder list, Finder text) {
  final rect = _rectIn(tester, list, text);
  final height = tester.getSize(list).height;
  return rect != null && rect.bottom > 0 && rect.top < height;
}

/// Whether the first line of the answer is on screen in [list].
bool _startOnScreen(WidgetTester tester, Finder list) {
  final rect = _rectIn(tester, list, _answer);
  return rect != null &&
      rect.top >= 0 &&
      rect.top < tester.getSize(list).height;
}

/// Whether the last line of the answer is on screen in [list].
bool _endOnScreen(WidgetTester tester, Finder list) {
  final rect = _rectIn(tester, list, _answer);
  return rect != null &&
      rect.bottom > 0 &&
      rect.bottom <= tester.getSize(list).height;
}

/// Pumps [duration] of streaming in frames.
Future<void> _stream(WidgetTester tester, Duration duration) async {
  const frame = Duration(milliseconds: 50);
  for (var t = Duration.zero; t < duration; t += frame) {
    await tester.pump(frame);
  }
}

void main() {
  for (final size in const [Size(1280, 820), Size(390, 844)]) {
    testWidgets('the pinned question stays at the top while the reversed '
        'ListView pushes it and the start of the answer away '
        '(${size.width})', (tester) async {
      await _pumpChapter(tester, size);
      final send = find.byKey(const Key('chapter.pin.send'));
      await tester.ensureVisible(send);
      await tester.pumpAndSettle();
      await tester.tap(send);

      final question = find.text(_question);

      // A moment in, the pin has landed: the question sits at the top of
      // the turns pane, above the start of the answer.
      await _stream(tester, const Duration(seconds: 1));
      final pinned = _rectIn(tester, _turns, question)!;
      expect(pinned.top, lessThan(tester.getSize(_turns).height / 6));

      // Partway and at the end, nothing in the turns pane has moved, while
      // the reversed ListView has lost both.
      for (final wait in const [Duration(seconds: 6), Duration(seconds: 12)]) {
        await _stream(tester, wait);
        expect(_rectIn(tester, _turns, question), pinned);
        expect(_startOnScreen(tester, _turns), isTrue);
        expect(_onScreen(tester, _reversed, question), isFalse);
        expect(_startOnScreen(tester, _reversed), isFalse);
      }
      await tester.pumpAndSettle();

      // The whole answer has arrived: the reversed list shows its end, and
      // the turns pane still shows its start, with the end below the fold.
      expect(_endOnScreen(tester, _reversed), isTrue);
      expect(_endOnScreen(tester, _turns), isFalse);
      expect(_rectIn(tester, _turns, question), pinned);
    });
  }

  testWidgets('a drag in the turns pane lets go of the pin', (tester) async {
    await _pumpChapter(tester, const Size(1280, 820));
    final send = find.byKey(const Key('chapter.pin.send'));
    await tester.ensureVisible(send);
    await tester.pumpAndSettle();
    await tester.tap(send);
    await _stream(tester, const Duration(seconds: 4));

    final question = find.text(_question);
    final before = _rectIn(tester, _turns, question)!;
    await tester.drag(_turns, const Offset(0, -200));
    await _stream(tester, const Duration(seconds: 2));
    // The question went up with your drag and stays where you left it.
    final after = _rectIn(tester, _turns, question);
    expect(after == null || after.top < before.top - 100, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('the sliders move the pinned question while the answer '
      'streams: alignment lowers where it rests, and minTrailingFraction '
      'lifts a tall one until the bottom stays clear', (tester) async {
    await _pumpChapter(tester, const Size(1280, 820));
    final send = find.byKey(const Key('chapter.pin.send'));
    await tester.ensureVisible(send);
    await tester.pumpAndSettle();

    /// Taps [slider]'s track a share [at] of the way along.
    Future<void> setSlider(String key, double at) async {
      final rect = tester.getRect(find.byKey(Key(key)));
      await tester.tapAt(Offset(rect.left + rect.width * at, rect.center.dy));
      await _stream(tester, const Duration(milliseconds: 600));
    }

    await tester.tap(send);
    await _stream(tester, const Duration(seconds: 1));
    final question = find.text(_question);
    final atTop = _rectIn(tester, _turns, question)!.top;

    // Alignment, live: the question comes down, and goes back up.
    await setSlider('chapter.pin.alignment', 0.9);
    final lowered = _rectIn(tester, _turns, question)!.top;
    expect(lowered, greaterThan(atTop + 100));
    await setSlider('chapter.pin.alignment', 0.01);
    expect(_rectIn(tester, _turns, question)!.top, closeTo(atTop, 2));

    // A tall question: without a trailing share it rests at the top and
    // runs past the bottom; with a large one it lifts so its bottom clears.
    await tester.tap(find.text('Tall'));
    await tester.pumpAndSettle();
    await setSlider('chapter.pin.trailing', 0.01);
    await tester.ensureVisible(send);
    await tester.pumpAndSettle();
    await tester.tap(send);
    await _stream(tester, const Duration(seconds: 1));
    final tall = find.textContaining('Here is my feeding log');
    final resting = _rectIn(tester, _turns, tall)!;
    await setSlider('chapter.pin.trailing', 0.95);
    final lifted = _rectIn(tester, _turns, tall)!;
    expect(lifted.bottom, lessThan(resting.bottom - 100));
    expect(
      lifted.bottom,
      lessThan(tester.getSize(_turns).height / 2),
    );
    await tester.pumpAndSettle();
  });
}
