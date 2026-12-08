import 'package:markdown/markdown.dart' as md;

/// LaTeX math inline syntaxes (`$$...$$` and `$...$`) emitting `<math>` nodes.
///
/// Pass this to `parseMarkdown(source, inlineSyntaxes: latexMathSyntaxes)` or
/// any `package:markdown` parser. They run before emphasis so `$a_i b_i$`
/// parses as math instead of italics, while currency like `"$5 and $10"` stays
/// plain text.
final List<md.InlineSyntax> latexMathSyntaxes = List.unmodifiable([
  DisplayMathSyntax(),
  InlineMathSyntax(),
]);

/// Matches `$$...$$` display math (single or multi-line) and emits a
/// `<math display="1">` element.
class DisplayMathSyntax extends md.InlineSyntax {
  /// Creates a display math inline syntax.
  DisplayMathSyntax() : super(r'\$\$([\s\S]+?)\$\$', startCharacter: 0x24);

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(
      md.Element.text('math', match[1]!.trim())..attributes['display'] = '1',
    );
    return true;
  }
}

/// Matches single-line `$...$` inline math and emits a `<math>` element.
///
/// Currency expressions like `"$5 and $10"` or bare numbers like `"$5$"` are
/// left as plain text.
class InlineMathSyntax extends md.InlineSyntax {
  /// Creates an inline math syntax.
  InlineMathSyntax()
    : super(r'\$(?![\s$])([^$\n]*?[^\s\\])\$(?!\d)', startCharacter: 0x24);

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final expr = match[1]!;
    parser.addNode(
      RegExp(r'^\d[\d,.]*$').hasMatch(expr)
          ? md.Text(match[0]!)
          : md.Element.text('math', expr),
    );
    return true;
  }
}
