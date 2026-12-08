import 'package:auto_route/auto_route.dart';
import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns_example/main.dart';

Future<void> _settle(WidgetTester tester, [int frames = 30]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _openChapter(WidgetTester tester, Size size) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = RootStackRouter.build(
    routes: [
      NamedRouteDef.shell(name: 'Home', path: '/', children: turnsRoutes),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    WidgetsApp.router(
      color: CoilThemeData.light.colors.brand,
      routerConfig: router.config(
        deepLinkBuilder: (_) =>
            const DeepLink.path('/chapters/streaming-markdown'),
      ),
      builder: (context, child) =>
          CoilTheme(data: CoilThemeData.light, child: child!),
    ),
  );
  await _settle(tester);
}

/// What the meter says a parser did: characters on the last token, and
/// since the reply started.
({int now, int total}) _work(WidgetTester tester, String key) {
  final label = tester
      .getSemantics(find.byKey(ValueKey(key)))
      .getSemanticsData()
      .label;
  final numbers = RegExp(
    r'\d+',
  ).allMatches(label).map((m) => int.parse(m[0]!)).toList();
  return (now: numbers[0], total: numbers[1]);
}

/// All the text the pending block shows, as rendered.
String _pendingText(WidgetTester tester) => [
  for (final element
      in find
          .descendant(
            of: find.byKey(const Key('chapter.markdown.pending')),
            matching: find.byType(RichText),
          )
          .evaluate())
    (element.widget as RichText).text.toPlainText(),
].join(' ');

void main() {
  for (final size in const [Size(1280, 820), Size(390, 844)]) {
    testWidgets(
      'while a reply streams, the session parses only its last block, '
      'never shows half-written syntax, and reads the same as parsing it '
      'all (${size.width.toInt()} wide)',
      (tester) async {
        await _openChapter(tester, size);
        final semantics = tester.ensureSemantics();

        // The chapter opens on a half-written "**remote": it shows already
        // bold, without the asterisks.
        expect(_pendingText(tester), contains('remote'));
        expect(_pendingText(tester), isNot(contains('**')));

        final step = find.byKey(const Key('chapter.markdown.step'));
        for (var i = 0; i < 25; i++) {
          await tester.tap(step);
          await tester.pump();
          final naive = _work(tester, 'chapter.markdown.naive');
          final session = _work(tester, 'chapter.markdown.session');
          expect(session.now, lessThan(naive.now));
          expect(find.text('Same output'), findsOneWidget);
          expect(_pendingText(tester), isNot(contains('**')));
        }
        final midNaive = _work(tester, 'chapter.markdown.naive').total;
        final midSession = _work(tester, 'chapter.markdown.session').total;
        expect(midSession, lessThan(midNaive));

        // Stream the rest: the gap keeps growing, and the result is the
        // same text either way.
        await tester.tap(find.byKey(const Key('chapter.markdown.play')));
        await _settle(tester, 400);
        expect(find.text('Stream again'), findsOneWidget);
        final endNaive = _work(tester, 'chapter.markdown.naive').total;
        final endSession = _work(tester, 'chapter.markdown.session').total;
        expect(endNaive / endSession, greaterThan(midNaive / midSession));
        expect(find.text('Same output'), findsOneWidget);
        semantics.dispose();
      },
    );
  }
}
