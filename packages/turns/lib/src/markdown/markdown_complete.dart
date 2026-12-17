/// @docImport 'package:turns/markdown.dart';
library;

import 'dart:math' as math;

/// Returns a copy of [source] with unfinished markdown closed or held back.
///
/// Use this while text is streaming so `"the **key ide"` renders bold instead
/// of flashing raw asterisks, and a half-written line never shows as a block
/// it won't be. Only the last block (after the last blank line) is repaired,
/// and open code fences are left unchanged:
///
/// - Unclosed `**`, `~~`, and `*` (excluding list markers and spaced stars)
///   close innermost first, before any trailing spaces.
/// - Unclosed inline code spans close with matching backticks.
/// - Incomplete links such as `[text](http` close with `)`, and a link's
///   text shows without its brackets until its `](` arrives.
/// - Trailing markers with no content after them yet are dropped, so
///   `"the **"` becomes `"the"`, and so is a lone trailing `~`.
/// - A last line that is only a marker yet waits for its text: a list or
///   quote marker, a task item's box, a heading's `#`s, or the `-` or `=`
///   that would otherwise underline the paragraph above into a heading for a
///   moment.
/// - A table waits while its delimiter row may still be coming, so its
///   header never shows as a line of pipes. Rows of pipes that the next line
///   shows aren't a table show as they are.
String completeMarkdown(String source) {
  if (_fenceCount(source).isOdd) return source;
  final blockStart = _lastBlockStart(source);
  final head = source.substring(0, blockStart);
  var block = _holdUnfinishedLines(source.substring(blockStart));

  final open = <({String marker, int at})>[];
  final drop = <int>[];
  var codeOpen = -1;
  var i = 0;
  while (i < block.length) {
    final c = block[i];
    if (c == r'\') {
      i += 2;
      continue;
    }
    if (c == '`') {
      var run = 1;
      while (i + run < block.length && block[i + run] == '`') {
        run++;
      }
      if (codeOpen < 0) {
        final close = block.indexOf('`' * run, i + run);
        if (close < 0) {
          codeOpen = i;
          break;
        }
        i = close + run;
        continue;
      }
      i += run;
      continue;
    }
    final String? marker;
    if (block.startsWith('**', i)) {
      marker = '**';
    } else if (block.startsWith('~~', i)) {
      marker = '~~';
    } else if (c == '*' && !_isListStar(block, i)) {
      marker = '*';
    } else {
      marker = null;
    }
    if (marker == null) {
      i++;
      continue;
    }
    final at = open.lastIndexWhere((o) => o.marker == marker);
    if (at >= 0) {
      open.removeAt(at);
    } else {
      final next = i + marker.length < block.length
          ? block[i + marker.length]
          : '';
      // Only a marker followed by text opens; "a * b" is a star.
      if (next.isEmpty || next.trim().isNotEmpty) {
        open.add((marker: marker, at: i));
      }
    }
    i += marker.length;
  }

  if (codeOpen >= 0) {
    final rest = block.substring(codeOpen).replaceFirst(RegExp('^`+'), '');
    if (rest.trim().isEmpty) {
      drop.add(codeOpen);
    } else {
      final ticks = RegExp('^`+').firstMatch(block.substring(codeOpen))![0]!;
      block = '$block$ticks';
    }
  }

  // Markers with nothing after them yet go; the rest close, innermost
  // first, before trailing spaces so they can pair.
  final closers = StringBuffer();
  for (final o in open.reversed) {
    if (o.at + o.marker.length >= block.trimRight().length) {
      drop.add(o.at);
    } else {
      closers.write(o.marker);
    }
  }
  for (final at in drop.toList()..sort((a, b) => b.compareTo(a))) {
    final run = RegExp(r'^(\*\*|~~|\*|`+)').firstMatch(block.substring(at));
    block = block.replaceRange(at, at + (run?[0]?.length ?? 1), '');
  }

  final trimmed = block.trimRight();
  final trailing = block.substring(trimmed.length);
  var body = trimmed;
  if (RegExp(r'\[[^\]\n]*\]\([^)\s]*$').hasMatch(body)) {
    body = '$body)';
  } else {
    body = _holdLinkText(body);
  }
  if (body.endsWith('~') && !body.endsWith('~~')) {
    body = body.substring(0, body.length - 1);
  }
  return '$head$body$closers$trailing';
}

/// A line that is only a marker so far, or a task item's box so far.
final _bareMarker = RegExp(
  r'^[ \t]*(?:[-=*_+]+|#{1,6}|\d{1,9}[.)]?|>|(?:[-*+]|\d{1,9}[.)])[ \t]+\[[ xX]?\]?)[ \t]*$',
);

/// A line that starts a table row, and a line that may still become a
/// table's delimiter row.
final _pipeRow = RegExp(r'^ {0,3}\|');
final _delimiterSoFar = RegExp(r'^ {0,3}[|:\- \t]*$');

/// A link's text with no `](` yet, from its `[` to the end.
final _openLink = RegExp(r'!?\[([^\[\]\n]*)\]?');

/// Drops the lines of [block] that can't show as what they will be yet: a
/// last line that is only a marker, and a table whose delimiter row may
/// still be coming.
String _holdUnfinishedLines(String block) {
  final lastLine = block.lastIndexOf('\n') + 1;
  final kept = _bareMarker.hasMatch(block.substring(lastLine))
      ? block.substring(0, math.max(0, lastLine - 1))
      : block;
  if (!kept.contains('|')) return kept;
  final lines = kept.split('\n');
  final last = lines.length - 1;
  for (var i = 0; i < lines.length; i++) {
    if (!_pipeRow.hasMatch(lines[i])) continue;
    if (i > 0 && _pipeRow.hasMatch(lines[i - 1])) continue;
    // A line is whole once a newline follows it. A header is held while it
    // is the last line, or while the line after it is the last and may
    // still become a delimiter row; once that line can't, it isn't a table.
    final held =
        i == last || (i + 1 == last && _delimiterSoFar.hasMatch(lines[last]));
    if (held) {
      lines.removeRange(i, lines.length);
      break;
    }
  }
  return lines.join('\n');
}

/// Shows a link's text without its brackets until its `](` arrives, so
/// `"see [the do"` reads `"see the do"`, not a stray `[`.
///
/// A bracket that isn't a link shows once text follows its `]`: `"see [sic"`
/// reads `"see sic"` until then. A link's brackets that flash and vanish
/// would move the line more.
String _holdLinkText(String body) {
  final bracket = body.lastIndexOf('[');
  if (bracket < 0) return body;
  final start = bracket > 0 && body[bracket - 1] == '!' ? bracket - 1 : bracket;
  final open = _openLink.matchAsPrefix(body, start);
  if (open == null || open.end != body.length) return body;
  if (start > 0 && body[start - 1] == r'\') return body;
  // Inside a code span, a bracket is code.
  if ('`'.allMatches(body.substring(0, start)).length.isOdd) return body;
  return body.replaceRange(start, open.end, open[1]!);
}

int _fenceCount(String source) => RegExp(
  '^ {0,3}(`{3,}|~{3,})',
  multiLine: true,
).allMatches(source).length;

/// Where the last block starts: after the last blank line.
int _lastBlockStart(String source) {
  final blank = RegExp(r'\n[ \t]*\n').allMatches(source).lastOrNull;
  return blank?.end ?? 0;
}

/// A `*` that marks a list item: first on its line, then a space.
bool _isListStar(String block, int i) {
  final lineStart = i == 0 ? 0 : block.lastIndexOf('\n', i - 1) + 1;
  return block.substring(lineStart, i).trim().isEmpty &&
      i + 1 < block.length &&
      block[i + 1] == ' ';
}
