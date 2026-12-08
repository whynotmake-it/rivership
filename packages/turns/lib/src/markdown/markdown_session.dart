/// @docImport 'package:turns/markdown.dart';
library;

import 'package:markdown/markdown.dart' as md;
import 'package:meta/meta.dart';
import 'package:turns/src/markdown/markdown_complete.dart';

/// Parses markdown source into `package:markdown` nodes.
typedef MarkdownParser = List<md.Node> Function(String source);

/// Parses GitHub-flavored markdown into `package:markdown` AST nodes.
///
/// Sets `encodeHtml: false` so text stays unescaped for native rendering.
/// Pass [inlineSyntaxes] or [blockSyntaxes] to extend the parser.
List<md.Node> parseMarkdown(
  String source, {
  Iterable<md.InlineSyntax> inlineSyntaxes = const [],
  Iterable<md.BlockSyntax> blockSyntaxes = const [],
}) => md.Document(
  extensionSet: md.ExtensionSet.gitHubFlavored,
  inlineSyntaxes: inlineSyntaxes,
  blockSyntaxes: blockSyntaxes,
  encodeHtml: false,
).parse(source);

class _LazyNodes {
  _LazyNodes(List<md.Node> Function() parse) : _parse = parse;

  List<md.Node> Function()? _parse;
  List<md.Node>? _nodes;

  bool get isParsed => _nodes != null;

  List<md.Node> get nodes {
    if (_nodes case final cached?) return cached;
    final parsed = _parse!();
    _parse = null;
    return _nodes = parsed;
  }
}

/// One or more top-level markdown blocks parsed as a unit.
@immutable
final class MarkdownSegment {
  /// Creates a segment with pre-parsed [nodes].
  const MarkdownSegment({
    required this.id,
    required this.source,
    required List<md.Node> nodes,
  }) : _nodes = nodes,
       _lazy = null;

  /// Creates a segment that parses [nodes] once on first read.
  MarkdownSegment.lazy({
    required this.id,
    required this.source,
    required List<md.Node> Function() parse,
  }) : _nodes = null,
       _lazy = _LazyNodes(parse);

  /// Stable identifier for this segment, preserved when the pending segment
  /// becomes stable.
  final int id;

  /// Raw markdown text for this segment.
  ///
  /// For a streaming pending tail, this holds the original text while [nodes]
  /// parses `completeMarkdown(source)`.
  final String source;

  final List<md.Node>? _nodes;
  final _LazyNodes? _lazy;

  /// Whether [nodes] have already been parsed.
  bool get isParsed => _nodes != null || _lazy!.isParsed;

  /// Top-level AST nodes for this segment, parsed lazily and cached.
  ///
  /// For a streaming pending tail, [source] is first passed through
  /// [completeMarkdown] so unfinished syntax renders closed.
  List<md.Node> get nodes => _nodes ?? _lazy!.nodes;
}

/// The result of [MarkdownSession.update], split into [stable] segments and
/// an optional [pending] tail.
@immutable
final class MarkdownDocument {
  /// Creates a document.
  const MarkdownDocument({
    required this.stable,
    required this.pending,
    required this.reset,
  });

  /// Completed segments, oldest first, reused by identity across updates so
  /// rendered output can be cached.
  final List<MarkdownSegment> stable;

  /// The unfinished tail segment, or `null` when the source ends cleanly at a
  /// boundary.
  final MarkdownSegment? pending;

  /// Whether [stable] was rebuilt due to an edit, new message, or link or
  /// footnote definitions.
  final bool reset;
}

/// Incrementally splits growing markdown into reusable top-level segments.
///
/// Use this for streaming replies or large documents in a virtualized list.
/// Each [update] scans only the new tail for block boundaries and wraps each
/// completed chunk in a lazy [MarkdownSegment] whose [MarkdownSegment.nodes]
/// are parsed on first read.
///
/// A segment stabilizes once a top-level blank line (outside code fences and
/// HTML blocks) is followed by a new block, closing any preceding list, quote,
/// or table. If the source contains link reference or footnote definitions, or
/// no longer starts with the previous stable text, the session resets and
/// reparses from scratch.
///
/// Pass `streaming: true` to [update] to repair unfinished inline syntax in
/// the pending tail via [completeMarkdown].
class MarkdownSession {
  /// Creates a session using [parse], defaulting to [parseMarkdown].
  MarkdownSession({MarkdownParser? parse}) : _parse = parse ?? parseMarkdown;

  final MarkdownParser _parse;
  final _stable = <MarkdownSegment>[];
  var _stableLength = 0;

  /// The source text the stable segments were cut from, to tell an edit from
  /// an append without copying it again on every update.
  var _stableSource = '';
  var _nextId = 0;

  static final _definition = RegExp(r'^ {0,3}\[[^\]\n]+\]:');

  /// Whether [source] has a link reference or footnote definition at or after
  /// [from] (a line start outside any code fence).
  ///
  /// Starts at the end of the stable text: that was clean when it became
  /// stable, and it ends outside any fence, so only what is still pending is
  /// scanned, not the whole source again on every update.
  static bool _hasDefinition(String source, int from) {
    String? fence;
    var offset = from;
    while (offset < source.length) {
      final newline = source.indexOf('\n', offset);
      final end = newline < 0 ? source.length : newline;
      final line = source.substring(offset, end);
      offset = end + 1;
      if (fence != null) {
        if (_closesFence(line, fence)) fence = null;
        continue;
      }
      if (_fence.firstMatch(line) case final open?) {
        fence = open[1];
      } else if (_definition.hasMatch(line)) {
        return true;
      }
    }
    return false;
  }

  /// Parses [source], reusing stable segments from previous calls.
  ///
  /// Set [streaming] to `true` while text is still arriving to close
  /// unfinished inline syntax in the pending tail with [completeMarkdown].
  MarkdownDocument update(String source, {bool streaming = false}) {
    var reset = false;
    // The stable text must still be the start of the source, otherwise it was
    // an edit (or a new message). A comparison, with no copy and no regex.
    if (_stableLength > 0 && !source.startsWith(_stableSource)) {
      reset = true;
      _stable.clear();
      _stableLength = 0;
      _stableSource = '';
    }
    final definitions = _hasDefinition(source, _stableLength);
    if (definitions && _stable.isNotEmpty) {
      reset = true;
      _stable.clear();
      _stableLength = 0;
      _stableSource = '';
    }
    if (!definitions) {
      var from = _stableLength;
      while (true) {
        final cut = markdownBoundary(source, from);
        if (cut == null) break;
        final chunk = source.substring(from, cut);
        _stable.add(
          MarkdownSegment.lazy(
            id: _nextId++,
            source: chunk,
            parse: () => _parse(chunk),
          ),
        );
        from = cut;
      }
      if (from != _stableLength) {
        _stableLength = from;
        _stableSource = source.substring(0, from);
      }
    }
    final tail = source.substring(_stableLength);
    final pending = tail.trim().isEmpty
        ? null
        : MarkdownSegment.lazy(
            id: _nextId,
            source: tail,
            parse: () => _parse(streaming ? completeMarkdown(tail) : tail),
          );
    return MarkdownDocument(
      stable: List.unmodifiable(_stable),
      pending: pending,
      reset: reset,
    );
  }
}

final _listMarker = RegExp(r'^(?:[-*+]|\d{1,9}[.)])(?:[ \t]|$)');
final _fence = RegExp('^ {0,3}(`{3,}|~{3,})');

/// HTML blocks that may hold blank lines, and what ends each.
final _htmlOpeners = <RegExp, String>{
  RegExp('^ {0,3}<!--'): '-->',
  RegExp(r'^ {0,3}<pre\b', caseSensitive: false): '</pre>',
  RegExp(r'^ {0,3}<script\b', caseSensitive: false): '</script>',
  RegExp(r'^ {0,3}<style\b', caseSensitive: false): '</style>',
  RegExp(r'^ {0,3}<textarea\b', caseSensitive: false): '</textarea>',
};

/// Whether [line] closes a code fence opened with [fence].
bool _closesFence(String line, String fence) {
  final close = _fence.firstMatch(line);
  return close != null &&
      close[1]![0] == fence[0] &&
      close[1]!.length >= fence.length &&
      line.trim() == close[1];
}

/// Returns the index of the first safe block boundary in [source] at or after
/// [from], or `null` if none exists yet.
///
/// A boundary is a run of blank lines outside code fences and multi-line HTML
/// blocks, followed by a column-0 line that cannot continue the previous block
/// (for example, not another item after a list).
int? markdownBoundary(String source, int from) {
  String? fence;
  String? htmlCloser;
  var blockStarted = false;
  var inList = false;
  var blankSeen = false;
  var offset = from;
  while (offset < source.length) {
    final newline = source.indexOf('\n', offset);
    if (newline < 0) {
      // The last line may still be growing. It can already start a new
      // block if its first character rules out continuing the one before:
      // anything at column 0 after a blank, except what could still turn
      // into the next item of a list.
      final line = source.substring(offset);
      if (fence == null &&
          htmlCloser == null &&
          blankSeen &&
          line.isNotEmpty &&
          !line.startsWith(' ') &&
          !line.startsWith('\t') &&
          !(inList && RegExp(r'^[-*+\d]').hasMatch(line))) {
        return offset;
      }
      return null;
    }
    final start = offset;
    final line = source.substring(start, newline);
    offset = newline + 1;
    if (fence != null) {
      if (_closesFence(line, fence)) fence = null;
      continue;
    }
    if (htmlCloser != null) {
      if (line.contains(htmlCloser)) htmlCloser = null;
      continue;
    }
    if (line.trim().isEmpty) {
      if (blockStarted) blankSeen = true;
      continue;
    }
    final column0 = !line.startsWith(' ') && !line.startsWith('\t');
    final listItem = column0 && _listMarker.hasMatch(line);
    if (blankSeen && column0 && !(inList && listItem)) {
      return start;
    }
    if (!blockStarted) inList = listItem;
    blankSeen = false;
    blockStarted = true;
    if (_fence.firstMatch(line) case final open?) {
      fence = open[1];
    } else {
      for (final MapEntry(key: opener, value: closer) in _htmlOpeners.entries) {
        if (opener.hasMatch(line)) {
          // Closed on its own line: nothing stays open.
          if (!line.contains(closer)) htmlCloser = closer;
          break;
        }
      }
    }
  }
  return null;
}
