import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns_example/src/showcases/assistant_showcase.dart';

/// Hosts the Assistant alone, as a phone (touch) or a desktop window.
Widget _host({required bool phone}) {
  final theme = CoilThemeData.light.copyWith(typography: CoilTypography.allo());
  Widget page = Builder(
    builder: (context) => ColoredBox(
      color: CoilTheme.of(context).colors.background,
      child: DefaultTextStyle(
        style: CoilTheme.textOf(context).body,
        child: const AssistantShowcase(),
      ),
    ),
  );
  if (phone) page = CoilAdaptiveScope(tier: CoilTier.touch, child: page);
  return WidgetsApp(
    color: theme.colors.brand,
    debugShowCheckedModeBanner: false,
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
    home: CoilTheme(data: theme, child: page),
  );
}

Future<void> _wait(WidgetTester tester, Duration total) async {
  const step = Duration(milliseconds: 16);
  for (var t = Duration.zero; t < total; t += step) {
    await tester.pump(step);
  }
}

/// Text inside the markdown replies, which renders as rich text.
Finder _reply(String text) => find.textContaining(text, findRichText: true);

void main() {
  for (final phone in [false, true]) {
    final size = phone ? const Size(390, 844) : const Size(1280, 820);
    testWidgets(
      '${phone ? 'phone' : 'desktop'}: a sent prompt rests at the top while '
      'its reply streams, the view follows a reply taller than the screen, '
      'scrolling away lets go, and Latest brings the newest line back',
      (tester) async {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_host(phone: phone));
        await _wait(tester, const Duration(milliseconds: 300));

        await tester.tap(find.byKey(const Key('assistant.suggestion.trip')));
        // Thinking, then the first words of the reply.
        await _wait(tester, const Duration(milliseconds: 2200));

        final prompt = find.textContaining('Plan three days in Lisbon');
        final composer = find.bySemanticsLabel('Ask anything');
        final writing = find.text('Writing…');
        final restingTop = tester.getRect(prompt).top;
        expect(
          restingTop,
          lessThan(size.height / 4),
          reason: 'the prompt rests near the top of the view',
        );
        final replyBottom = tester.getRect(writing).bottom;

        await _wait(tester, const Duration(milliseconds: 500));
        expect(
          tester.getRect(writing).bottom,
          greaterThan(replyBottom),
          reason: 'the reply grew',
        );
        expect(
          tester.getRect(prompt).top,
          moreOrLessEquals(restingTop, epsilon: 0.5),
          reason: 'the prompt stays where it rests while the reply grows',
        );

        // Long enough to outgrow any screen: the newest line stays in view.
        await _wait(tester, const Duration(seconds: 7));
        expect(writing, findsOneWidget);
        expect(
          tester.getRect(writing).bottom,
          lessThanOrEqualTo(tester.getRect(composer).top + 1),
          reason: 'the view follows the newest line above the composer',
        );
        expect(
          prompt.evaluate().isEmpty || tester.getRect(prompt).bottom < 0,
          isTrue,
          reason: 'following has carried the prompt off the top',
        );

        // Drag back up, as a reader would.
        await tester.dragFrom(
          Offset(size.width / 2, size.height * 0.4),
          const Offset(0, 320),
        );
        await _wait(tester, const Duration(milliseconds: 800));

        final day1 = _reply('Day 1:');
        final reading = tester.getRect(day1).top;
        await _wait(tester, const Duration(seconds: 1));
        expect(
          tester.getRect(day1).top,
          moreOrLessEquals(reading, epsilon: 0.5),
          reason: 'what you scrolled back to holds still while words arrive',
        );
        expect(
          tester.getRect(writing).top,
          greaterThan(tester.getRect(composer).top),
          reason: 'the newest line keeps going below, out of view',
        );

        final latest = find.byKey(const Key('assistant.latest'));
        await tester.tap(latest);
        await _wait(tester, const Duration(milliseconds: 1500));
        expect(writing, findsOneWidget, reason: 'still streaming');
        final bottom = tester.getRect(writing).bottom;
        expect(bottom, lessThanOrEqualTo(tester.getRect(composer).top + 1));
        expect(bottom, greaterThan(tester.getRect(composer).top - 200));

        // Let the reply finish and the page cancel its timers.
        await _wait(tester, const Duration(seconds: 20));
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('with Follow chosen in the settings, a sent prompt is not '
      'pinned: it stays down with the newest line', (tester) async {
    tester.view
      ..physicalSize = const Size(1280, 820)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(phone: false));
    await _wait(tester, const Duration(milliseconds: 300));

    await tester.tap(find.text('Follow'));
    await _wait(tester, const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('assistant.suggestion.trip')));
    await _wait(tester, const Duration(milliseconds: 2200));

    final prompt = find.textContaining('Plan three days in Lisbon');
    final composer = find.bySemanticsLabel('Ask anything');
    // Not at the top: low on the screen, just above its first words.
    expect(tester.getRect(prompt).top, greaterThan(820 / 3));
    expect(
      tester.getRect(prompt).bottom,
      lessThan(tester.getRect(composer).top),
    );
    // Close the stream.
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
