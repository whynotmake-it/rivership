import 'package:coil/coil.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xFF000000),
  debugShowCheckedModeBanner: false,
  builder: (context, _) => CoilTheme(
    data: CoilThemeData.light,
    child: DefaultTextStyle(
      style: const TextStyle(fontSize: 16, height: 1.4),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 360, child: child),
      ),
    ),
  ),
);

/// Pumps [initial] and returns a notifier that swaps the markdown.
Future<ValueNotifier<Widget>> _pumpLive(
  WidgetTester tester,
  Widget initial,
) async {
  final content = ValueNotifier(initial);
  addTearDown(content.dispose);
  await tester.pumpWidget(
    _app(
      ValueListenableBuilder(
        valueListenable: content,
        builder: (context, child, _) => child,
      ),
    ),
  );
  return content;
}

/// `$…$` as a `math` element, for the inline-builder test.
class _Dollar extends md.InlineSyntax {
  _Dollar() : super(r'\$([^$]+)\$');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.text('math', match[1]!));
    return true;
  }
}

void main() {
  group('CoilMarkdownSession', () {
    test('segments parse lazily on first read and reuse finished blocks as '
        'text grows', () {
      var parses = 0;
      final session = CoilMarkdownSession(
        parse: (s) {
          parses++;
          return coilParseMarkdown(s);
        },
      );
      void readAll(CoilMarkdownDocument doc) {
        for (final segment in doc.stable) {
          segment.nodes;
        }
        doc.pending?.nodes;
      }

      final first = session.update('# Title\n\nFirst para');
      // The heading is done once the next block has begun.
      expect(first.stable.map((s) => s.source), ['# Title\n\n']);
      expect(parses, 0);
      readAll(first);

      final second = session.update('# Title\n\nFirst paragraph.\n\nSecond');
      expect(second.stable.map((s) => s.source), [
        '# Title\n\n',
        'First paragraph.\n\n',
      ]);
      readAll(second);

      final before = parses;
      final third = session.update(
        '# Title\n\nFirst paragraph.\n\nSecond paragraph grows',
      );
      readAll(third);
      expect(third.stable, hasLength(2));
      expect(identical(third.stable[0], second.stable[0]), isTrue);
      expect(parses - before, 1, reason: 'only the tail');
      expect(third.pending!.source, 'Second paragraph grows');
    });

    test('the pending segment keeps its id when it becomes stable', () {
      final session = CoilMarkdownSession();
      final a = session.update('One\n\nTw');
      final pendingId = a.pending!.id;
      final b = session.update('One\n\nTwo\n\nThree');
      expect(b.stable.last.id, pendingId);
    });

    test('lists, fences and HTML blocks stay open across blank lines', () {
      int? cut(String s) => markdownBoundary(s, 0);
      // A blank line between items keeps the list (loose) open.
      expect(cut('- a\n\n- b\n'), isNull);
      // An indented paragraph continues the item.
      expect(cut('- a\n\n  more\n'), isNull);
      // A paragraph at column 0 closes it.
      expect(cut('- a\n\nNext\n'), '- a\n\n'.length);
      // Blank lines inside a fence don't count.
      expect(cut('```\na\n\nb\n'), isNull);
      expect(cut('```\na\n\nb\n```\n\nNext\n'), '```\na\n\nb\n```\n\n'.length);
      // Nor inside an HTML comment.
      expect(cut('<!--\na\n\nb\n'), isNull);
      // A growing last line already starts a block when it can't continue
      // the one before; after a list, a possible next item waits.
      expect(cut('Para\n\nNex'), 'Para\n\n'.length);
      expect(cut('- a\n\n-'), isNull);
      expect(cut('Para\n\n  ind'), isNull);
    });

    test('link definitions and edits start over', () {
      final session = CoilMarkdownSession()..update('One\n\nTwo\n\nThree');
      expect(session.update('[a]: http://x\n\nOne\n\nTwo').stable, isEmpty);
      final s2 = CoilMarkdownSession()..update('One\n\nTwo\n\nThree');
      final edited = s2.update('Uno\n\nTwo\n\nThree');
      expect(edited.reset, isTrue);
      expect(edited.stable.first.source, 'Uno\n\n');
    });
  });

  group('completeMarkdown', () {
    test('closes what can pair, innermost first, before trailing spaces', () {
      expect(completeMarkdown('the **key ide'), 'the **key ide**');
      expect(completeMarkdown('**bold *it'), '**bold *it***');
      expect(completeMarkdown('~~old'), '~~old~~');
      expect(completeMarkdown('run `npm i'), 'run `npm i`');
      expect(
        completeMarkdown('see [docs](https://fl'),
        'see [docs](https://fl)',
      );
      expect(completeMarkdown('the **key '), 'the **key** ');
    });

    test('drops a marker with nothing after it yet', () {
      expect(completeMarkdown('the **'), 'the ');
      expect(completeMarkdown('run `'), 'run ');
    });

    test('leaves stars that open nothing, closed syntax, earlier blocks and '
        'open fences', () {
      expect(completeMarkdown('- item'), '- item');
      expect(completeMarkdown('2 * 3'), '2 * 3');
      expect(completeMarkdown('**done** and `x`'), '**done** and `x`');
      expect(completeMarkdown('**open\n\nnext'), '**open\n\nnext');
      expect(completeMarkdown('```\nfoo **'), '```\nfoo **');
      expect(completeMarkdown(r'a \*b'), r'a \*b');
    });
  });

  group('CoilMarkdown', () {
    testWidgets('GitHub-flavored blocks with a heading ramp, headings and '
        'task boxes as screen readers expect', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          const CoilMarkdown('''
# Title

Body text.

## Section

| A | B |
|---|--:|
| 1 | 2 |

- [x] done
- [ ] todo

> quoted

---

```dart
x
```
'''),
        ),
      );
      await tester.pumpAndSettle();
      final h1 = tester.getSize(find.text('Title')).height;
      final h2 = tester.getSize(find.text('Section')).height;
      final body = tester.getSize(find.text('Body text.')).height;
      expect(h1, greaterThan(h2));
      expect(h2, greaterThan(body));
      expect(find.text('quoted'), findsOneWidget);
      expect(find.text('dart'), findsOneWidget);
      final boxes = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.checked != null,
      );
      expect(boxes, findsNWidgets(2));
      expect(
        tester.getSemantics(find.text('Section')),
        isSemantics(label: 'Section', isHeader: true),
      );
      handle.dispose();
    });

    testWidgets('while streaming, a finished block is built once', (
      tester,
    ) async {
      var builds = 0;
      // One map for every update: a new map is new builders, which builds
      // everything again.
      final builders = <String, CoilMarkdownBlockBuilder>{
        'pre': (context, element, state) {
          builds++;
          return null;
        },
      };
      Widget md(String text) =>
          CoilMarkdown(text, streaming: true, blockBuilders: builders);
      final content = await _pumpLive(tester, md('```\ncode\n```\n\nNext'));
      await tester.pump();
      final first = builds;
      for (final more in [' word', ' word word', ' word word word']) {
        content.value = md('```\ncode\n```\n\nNext$more');
        await tester.pump();
      }
      expect(builds, first);
    });

    testWidgets('a block that arrives later grows in, so nothing jumps; a '
        'reply loaded whole shows at once', (tester) async {
      const two = 'First.\n\nSecond.';
      final markdown = find.byType(CoilMarkdown);
      final content = await _pumpLive(
        tester,
        const CoilMarkdown('First.', streaming: true),
      );
      await tester.pumpAndSettle();
      final one = tester.getSize(markdown).height;
      content.value = const CoilMarkdown(two, streaming: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final growing = tester.getSize(markdown).height;
      await tester.pumpAndSettle();
      final full = tester.getSize(markdown).height;
      expect(growing, greaterThan(one));
      expect(growing, lessThan(full));

      // The same text loaded whole is at full height on its first frame.
      content.value = const KeyedSubtree(
        key: ValueKey('history'),
        child: CoilMarkdown(two),
      );
      await tester.pump();
      expect(tester.getSize(markdown).height, full);

      // Replacing a non-streaming reply in place (no new key) also shows at
      // full height on its first frame rather than animating like a stream.
      content.value = const CoilMarkdown('Short.');
      await tester.pump();
      content.value = const CoilMarkdown(two);
      await tester.pump();
      expect(tester.getSize(markdown).height, full);
    });

    testWidgets('a thematic break spans the column whether loaded whole or '
        'streamed in', (tester) async {
      final content = await _pumpLive(
        tester,
        const CoilMarkdown('Above.\n\n---\n\nBelow.'),
      );
      final markdownWidth = tester.getSize(find.byType(CoilMarkdown)).width;
      ColoredBox rule() => tester.widget(
        find.descendant(
          of: find.byType(CoilMarkdown),
          matching: find.byType(ColoredBox),
        ),
      );
      expect(tester.getSize(find.byWidget(rule())).width, markdownWidth);

      content.value = const CoilMarkdown('First.', streaming: true);
      await tester.pump();
      content.value = const CoilMarkdown(
        'First.\n\n---\n\nNext.',
        streaming: true,
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byWidget(rule())).width, markdownWidth);
    });

    testWidgets('half-written bold shows bold while streaming', (tester) async {
      await tester.pumpWidget(
        _app(const CoilMarkdown('the **key ide', streaming: true)),
      );
      expect(find.textContaining('**'), findsNothing);
    });

    testWidgets('links call onTapLink', (tester) async {
      String? tapped;
      await tester.pumpWidget(
        _app(
          CoilMarkdown(
            '[Docs](https://coil.dev)',
            onTapLink: (href) => tapped = href,
          ),
        ),
      );
      await tester.tapOnText(find.textRange.ofSubstring('Docs'));
      expect(tapped, 'https://coil.dev');
    });

    testWidgets('Copy waits until the code block can no longer change', (
      tester,
    ) async {
      final content = await _pumpLive(
        tester,
        const CoilMarkdown('```\nlet x\n', streaming: true),
      );
      await tester.pump();
      CoilButton copy() => tester.widget(
        find.byWidgetPredicate(
          (w) => w is CoilButton && w.semanticLabel == 'Copy code',
        ),
      );
      expect(copy().onPressed, isNull);
      content.value = const CoilMarkdown('```\nlet x\n```\n\nDone.');
      await tester.pump();
      expect(copy().onPressed, isNotNull);
    });

    testWidgets('extension: an inline syntax and its builder', (tester) async {
      await tester.pumpWidget(
        _app(
          CoilMarkdown(
            r'Area is $a_i b_i$ here',
            inlineSyntaxes: [_Dollar()],
            inlineBuilders: {
              'math': (context, element, style) => TextSpan(
                text: '[math:${element.textContent}]',
              ),
            },
          ),
        ),
      );
      expect(find.textContaining('[math:a_i b_i]'), findsOneWidget);
    });
  });

  group('SliverCoilMarkdown', () {
    testWidgets('parses and lays out only visible segments, ignores off-screen '
        'streaming tokens, retains measured extents, and matches CoilMarkdown '
        'height', (tester) async {
      final parsedTags = <String>{};
      final builtParagraphs = <String>{};
      final syntaxes = <md.InlineSyntax>[_ProbeSyntax(parsedTags.add)];
      final builders = <String, CoilMarkdownBlockBuilder>{
        'p': (context, element, state) {
          builtParagraphs.add(element.textContent);
          return null;
        },
      };

      String section(int i) =>
          '## Section $i\n\n'
          'Body for section $i with probe @$i@ and enough prose to wrap across '
          'multiple lines inside the narrow test viewport.\n\n'
          '```dart\nfinal value$i = $i;\n```';

      final initialDoc = [for (var i = 0; i < 40; i++) section(i)].join('\n\n');
      final controller = ScrollController();
      addTearDown(controller.dispose);

      Widget sliverDoc(String data, {bool streaming = false}) => SizedBox(
        height: 320,
        child: CustomScrollView(
          controller: controller,
          scrollCacheExtent: const ScrollCacheExtent.pixels(0),
          slivers: [
            SliverCoilMarkdown(
              data,
              streaming: streaming,
              inlineSyntaxes: syntaxes,
              blockBuilders: builders,
            ),
          ],
        ),
      );

      final content = await _pumpLive(
        tester,
        sliverDoc(initialDoc, streaming: true),
      );
      expect(parsedTags, contains('0'));
      expect(parsedTags, isNot(contains('39')));
      expect(parsedTags.length, lessThan(10));
      expect(builtParagraphs.length, parsedTags.length);

      // Tokens arriving far below the viewport neither parse nor build while
      // the reader stays at the top.
      final parsedAtTop = parsedTags.length;
      final grownDoc = '$initialDoc\n\n${section(40)}\n\n${section(41)}';
      content.value = sliverDoc(grownDoc, streaming: true);
      await tester.pump();
      expect(parsedTags.length, parsedAtTop);

      // Scrolling through the document parses the tail on demand and keeps
      // every measured segment's height when scrolling back up.
      while (controller.position.pixels < controller.position.maxScrollExtent) {
        final next = (controller.position.pixels + 260).clamp(
          0.0,
          controller.position.maxScrollExtent,
        );
        if (next == controller.position.pixels) break;
        controller.jumpTo(next);
        await tester.pump();
      }
      expect(parsedTags, contains('41'));
      final fullMaxExtent = controller.position.maxScrollExtent;
      final viewportHeight = controller.position.viewportDimension;

      controller.jumpTo(0);
      await tester.pump();
      expect(controller.position.maxScrollExtent, fullMaxExtent);

      // Total document height matches CoilMarkdown down to the pixel.
      const richDoc = '''
# Title

Intro paragraph.

## Subheading

- first item
- second item

> quoted note

---

```dart
void main() {}
```
''';
      await tester.pumpWidget(_app(const CoilMarkdown(richDoc)));
      final boxHeight = tester.getSize(find.byType(CoilMarkdown)).height;

      final richController = ScrollController();
      addTearDown(richController.dispose);
      await tester.pumpWidget(
        _app(
          SizedBox(
            height: 2000,
            child: CustomScrollView(
              controller: richController,
              slivers: const [SliverCoilMarkdown(richDoc)],
            ),
          ),
        ),
      );
      final renderSliver = tester.renderObject<RenderSliver>(
        find.byType(SliverList),
      );
      expect(
        renderSliver.geometry!.scrollExtent,
        closeTo(boxHeight, 0.01),
      );
      expect(fullMaxExtent + viewportHeight, greaterThan(viewportHeight));
    });

    testWidgets('repairs streaming syntax, renders trailing caret, gates Copy '
        'until settled, and handles links', (tester) async {
      String? tapped;
      Widget build(String data, {required bool streaming}) => SizedBox(
        height: 400,
        child: CustomScrollView(
          slivers: [
            SliverCoilMarkdown(
              data,
              streaming: streaming,
              trailing: const SizedBox(
                key: Key('caret'),
                width: 6,
                height: 12,
              ),
              onTapLink: (href) => tapped = href,
            ),
          ],
        ),
      );

      final content = await _pumpLive(tester, build('', streaming: true));
      expect(find.byKey(const Key('caret')), findsOneWidget);

      content.value = build('Read **important', streaming: true);
      await tester.pump();
      expect(find.textContaining('**'), findsNothing);
      expect(find.byKey(const Key('caret')), findsOneWidget);

      content.value = build(
        'Read **important** [Docs](https://coil.dev)\n\n```\nlet x = 1;\n',
        streaming: true,
      );
      await tester.pumpAndSettle();

      CoilButton copy() => tester.widget(
        find.byWidgetPredicate(
          (w) => w is CoilButton && w.semanticLabel == 'Copy code',
        ),
      );
      expect(copy().onPressed, isNull);

      content.value = build(
        'Read **important** [Docs](https://coil.dev)\n\n'
        '```\nlet x = 1;\n```\n\nDone.',
        streaming: false,
      );
      await tester.pumpAndSettle();
      expect(copy().onPressed, isNotNull);
      expect(find.byKey(const Key('caret')), findsNothing);

      await tester.tapOnText(find.textRange.ofSubstring('Docs'));
      expect(tapped, 'https://coil.dev');
    });
  });
}

class _ProbeSyntax extends md.InlineSyntax {
  _ProbeSyntax(this.onTag) : super(r'@(\d+)@');

  final ValueChanged<String> onTag;

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    onTag(match[1]!);
    parser.addNode(md.Text(match[1]!));
    return true;
  }
}
