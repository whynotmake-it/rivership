import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:turns/markdown.dart';

void main() {
  group('MarkdownSession', () {
    test('segments parse lazily on first read and reuse finished blocks as '
        'text grows', () {
      var parses = 0;
      final session = MarkdownSession(
        parse: (s) {
          parses++;
          return parseMarkdown(s);
        },
      );
      void readAll(MarkdownDocument doc) {
        for (final segment in doc.stable) {
          segment.nodes;
        }
        doc.pending?.nodes;
      }

      final first = session.update('# Title\n\nFirst para');
      expect(first.stable.map((s) => s.source), ['# Title\n\n']);
      expect(parses, 0, reason: 'cutting boundaries alone parses nothing');
      expect(first.stable.single.isParsed, isFalse);
      readAll(first);
      expect(first.stable.single.isParsed, isTrue);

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
      expect(identical(third.stable[0].nodes, second.stable[0].nodes), isTrue);
      expect(parses - before, 1, reason: 'only the tail');
      expect(third.pending!.source, 'Second paragraph grows');
    });

    test('the pending segment keeps its id when it becomes stable', () {
      final session = MarkdownSession();
      final a = session.update('One\n\nTw');
      final pendingId = a.pending!.id;
      final b = session.update('One\n\nTwo\n\nThree');
      expect(b.stable.last.id, pendingId);
    });

    test('lists, fences and HTML blocks stay open across blank lines', () {
      int? cut(String s) => markdownBoundary(s, 0);
      expect(cut('- a\n\n- b\n'), isNull);
      expect(cut('- a\n\n  more\n'), isNull);
      expect(cut('- a\n\nNext\n'), '- a\n\n'.length);
      expect(cut('```\na\n\nb\n'), isNull);
      expect(cut('```\na\n\nb\n```\n\nNext\n'), '```\na\n\nb\n```\n\n'.length);
      expect(cut('<!--\na\n\nb\n'), isNull);
      expect(cut('Para\n\nNex'), 'Para\n\n'.length);
      expect(cut('- a\n\n-'), isNull);
      expect(cut('Para\n\n  ind'), isNull);
    });

    test('link definitions and edits start over', () {
      final session = MarkdownSession()..update('One\n\nTwo\n\nThree');
      expect(session.update('[a]: http://x\n\nOne\n\nTwo').stable, isEmpty);
      final s2 = MarkdownSession()..update('One\n\nTwo\n\nThree');
      final edited = s2.update('Uno\n\nTwo\n\nThree');
      expect(edited.reset, isTrue);
      expect(edited.stable.first.source, 'Uno\n\n');
    });
  });

  group('MarkdownSession and code fences', () {
    test('a definition-looking line inside a fence is code, not a '
        'definition', () {
      final session = MarkdownSession();
      const head = 'One\n\nTwo\n\n';
      final before = session.update('${head}Three\n\n```ts\ntype T = {');
      expect(before.stable, hasLength(3));
      final stableBefore = before.stable.toList();

      // Streaming on through a line that would be a definition outside a fence.
      for (final text in [
        '${head}Three\n\n```ts\ntype T = {\n  [key: string]: nu',
        '${head}Three\n\n```ts\ntype T = {\n  [key: string]: number;\n}',
      ]) {
        final doc = session.update(text, streaming: true);
        expect(doc.reset, isFalse);
        expect(doc.stable, hasLength(3));
        for (var i = 0; i < stableBefore.length; i++) {
          expect(identical(doc.stable[i], stableBefore[i]), isTrue);
        }
      }

      // A real definition after the fence still makes the source parse whole.
      final real = session.update(
        '${head}Three\n\n```ts\n[a]: x\n```\n\n[ref]: http://x\n',
      );
      expect(real.reset, isTrue);
      expect(real.stable, isEmpty);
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

    test(
      'leaves stars that open nothing, closed syntax, earlier blocks and '
      'open fences',
      () {
        expect(completeMarkdown('- item'), '- item');
        expect(completeMarkdown('2 * 3'), '2 * 3');
        expect(completeMarkdown('**done** and `x`'), '**done** and `x`');
        expect(completeMarkdown('**open\n\nnext'), '**open\n\nnext');
        expect(completeMarkdown('```\nfoo **'), '```\nfoo **');
        expect(completeMarkdown(r'a \*b'), r'a \*b');
      },
    );

    test('a reply streamed a character at a time never shows a block or a '
        'raw marker the finished reply does not have', () {
      const reply =
          '## Plan\n'
          'Ship it *now*, with **bold**, `code`, ~~old~~ and '
          '[docs](https://pub.dev).\n'
          '- pin the prompt\n'
          '- stream it\n'
          '- [ ] ship it\n'
          '\n'
          '| Step | Status |\n'
          '|---|:-:|\n'
          '| Pin | done |\n'
          '\n'
          '> Quoted\n'
          '\n'
          '1. first';
      List<String> blocks(List<md.Node> nodes) => [
        for (final node in nodes)
          if (node is md.Element) node.tag,
      ];
      final finished = blocks(parseMarkdown(reply));
      for (var i = 1; i < reply.length; i++) {
        final prefix = reply.substring(0, i);
        final nodes = parseMarkdown(completeMarkdown(prefix));
        final shown = blocks(nodes);
        expect(
          finished.take(shown.length),
          shown,
          reason: 'blocks of ${jsonEncode(prefix)}',
        );
        expect(
          nodes.map((node) => node.textContent).join(),
          isNot(contains(RegExp(r'[#*`~\[\]|>]'))),
          reason: 'text of ${jsonEncode(prefix)}',
        );
      }
    });

    test('a block that starts with a star streams: its italics close and its '
        'star bullets stay bullets', () {
      const reply = '*Note:* read this\n\n* first\n* second';
      for (var i = 1; i < reply.length; i++) {
        final prefix = reply.substring(0, i);
        expect(
          parseMarkdown(
            completeMarkdown(prefix),
          ).map((node) => node.textContent).join(),
          isNot(contains('*')),
          reason: 'text of ${jsonEncode(prefix)}',
        );
      }
      expect(completeMarkdown('*Note: rea'), '*Note: rea*');
      expect(completeMarkdown('*Note:* read this\n\n* fir'), endsWith('* fir'));
    });

    test('lines with pipes that turn out not to be a table show as they '
        'stream, once the line under them rules a table out', () {
      for (final text in [
        'Use a | b or c.\n| not a table\nmore text here',
        '| a | b |\n| c | d |\nand then a long sentence',
      ]) {
        final lines = text.split('\n');
        for (var i = 1; i <= text.length; i++) {
          final prefix = text.substring(0, i);
          final whole = prefix.split('\n')..removeLast();
          // Every line followed by one that can't be a delimiter row shows.
          final shown = completeMarkdown(prefix);
          for (var l = 0; l + 1 < whole.length; l++) {
            expect(
              shown,
              contains(lines[l]),
              reason: 'line $l of ${jsonEncode(prefix)}',
            );
          }
        }
        expect(completeMarkdown(text), text);
      }
    });
  });

  group('latexMathSyntaxes', () {
    test('parses inline and display math while leaving currency as text', () {
      final nodes = parseMarkdown(
        r'Costs $5 and $10, bare $5$, inline $a_i b_i$, and display:'
        '\n\n'
        r'$$'
        '\n'
        r'\sum_{i=1}^n x_i'
        '\n'
        r'$$',
        inlineSyntaxes: latexMathSyntaxes,
      );

      final mathElements = <md.Element>[];
      void visit(List<md.Node>? list) {
        if (list == null) return;
        for (final node in list) {
          if (node is md.Element) {
            if (node.tag == 'math') mathElements.add(node);
            visit(node.children);
          }
        }
      }

      visit(nodes);
      expect(mathElements, hasLength(2));
      expect(mathElements[0].textContent, 'a_i b_i');
      expect(mathElements[0].attributes['display'], isNull);
      expect(mathElements[1].textContent, r'\sum_{i=1}^n x_i');
      expect(mathElements[1].attributes['display'], '1');
    });
  });
}
