import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// A render object whose text belongs to it alone, so a [TextLayout]
/// captured further up stops there.
@internal
abstract interface class TextLayoutBoundary implements RenderObject {}

/// A run of text as it was laid out: a word, or the part of one that sits
/// on one line in one style.
@internal
@immutable
class TextPiece {
  /// Creates a piece.
  const TextPiece({
    required this.text,
    required this.style,
    required this.direction,
    required this.origin,
  });

  /// The characters.
  final String text;

  /// The style, with the text scale and any scale between the text and the
  /// layout's box baked into its font size.
  final TextStyle style;

  /// The direction it was laid out in.
  final TextDirection direction;

  /// Where a lone [TextPainter] of [text] in [style] puts its left edge and
  /// its alphabetic baseline, in the layout's coordinates.
  final Offset origin;
}

/// The words below a box, where they were laid out in it.
///
/// Reads an editor's text when there is one below the box, and else every
/// paragraph's, so an editor's placeholder, buttons and icons stay behind.
@internal
class TextLayout {
  TextLayout._(this.words, this.bounds);

  /// The words below [root], in its coordinates.
  ///
  /// Works on a subtree that was just detached too: its text keeps the
  /// layout of the last frame.
  factory TextLayout.capture(RenderBox root) {
    final editables = <RenderEditable>[];
    final paragraphs = <RenderParagraph>[];
    void visit(RenderObject node) {
      if (node != root && node is TextLayoutBoundary) return;
      if (node is RenderOffstage && node.offstage) return;
      if (node is RenderOpacity && node.opacity == 0) return;
      if (node is RenderEditable) {
        // Hidden text never flies.
        if (!node.obscureText) editables.add(node);
        return;
      }
      if (node is RenderParagraph) paragraphs.add(node);
      node.visitChildren(visit);
    }

    root.visitChildren(visit);
    final builder = _LayoutBuilder(root);
    if (editables.isNotEmpty) {
      for (final editable in editables) {
        final text = editable.text;
        if (text == null || !editable.hasSize) continue;
        builder.add(
          editable,
          text,
          editable.textScaler,
          editable.textDirection,
          editable.getBoxesForSelection,
          // A long draft scrolls inside its field: only what shows flies.
          visible: Offset.zero & editable.size,
        );
      }
    } else {
      for (final paragraph in paragraphs) {
        var stale = !paragraph.hasSize;
        assert(() {
          stale = stale || paragraph.debugNeedsLayout;
          return true;
        }(), 'only reads whether the paragraph needs layout');
        if (stale) continue;
        builder.add(
          paragraph,
          paragraph.text,
          paragraph.textScaler,
          paragraph.textDirection,
          paragraph.getBoxesForSelection,
        );
      }
    }
    return TextLayout._(builder.words, builder.bounds ?? Rect.zero);
  }

  /// Every word in reading order.
  final List<TextPiece> words;

  /// Where the words were laid out, together, in that box.
  final Rect bounds;

  /// Whether there is no text to fly.
  bool get isEmpty => words.isEmpty;
}

class _LayoutBuilder {
  _LayoutBuilder(this.root);

  final RenderBox root;
  final words = <TextPiece>[];
  Rect? bounds;

  void add(
    RenderBox render,
    InlineSpan text,
    TextScaler scaler,
    TextDirection direction,
    List<TextBox> Function(TextSelection selection) boxesFor, {
    Rect? visible,
  }) {
    final transform = _transformBetween(render, root);
    final scale = transform.getMaxScaleOnAxis();
    final plain = StringBuffer();
    final runs = <(int, int, TextStyle)>[];
    void visit(InlineSpan span, TextStyle? inherited) {
      final style = switch ((inherited, span.style)) {
        (null, final own) => own,
        (final parent?, null) => parent,
        (final parent?, final own?) => parent.merge(own),
      };
      if (span is TextSpan) {
        if (span.text case final text? when text.isNotEmpty) {
          runs.add((
            plain.length,
            plain.length + text.length,
            _resolve(style, scaler),
          ));
          plain.write(text);
        }
        for (final child in span.children ?? const <InlineSpan>[]) {
          visit(child, style);
        }
      } else if (span is PlaceholderSpan) {
        plain.writeCharCode(PlaceholderSpan.placeholderCodeUnit);
      }
    }

    visit(text, null);
    final string = plain.toString();

    void addRange(int start, int end, TextStyle style, TextBox box) {
      final word = string.substring(start, end);
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: box.direction,
      )..layout();
      final own = painter.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: word.length),
      );
      final baseline = painter.computeDistanceToActualBaseline(
        TextBaseline.alphabetic,
      );
      painter.dispose();
      if (own.isEmpty) return;
      final local = Offset(
        box.left - own.first.left,
        box.top - own.first.top + baseline,
      );
      final rect = MatrixUtils.transformRect(transform, box.toRect());
      bounds = bounds?.expandToInclude(rect) ?? rect;
      words.add(
        TextPiece(
          text: word,
          style: scale == 1
              ? style
              : style.copyWith(fontSize: style.fontSize! * scale),
          direction: box.direction,
          origin: MatrixUtils.transformPoint(transform, local),
        ),
      );
    }

    void addWord(int start, int end, TextStyle style) {
      final boxes = boxesFor(
        TextSelection(baseOffset: start, extentOffset: end),
      );
      if (boxes.isEmpty) return;
      if (visible != null && !visible.contains(boxes.first.toRect().center)) {
        return;
      }
      if (boxes.length == 1) {
        addRange(start, end, style, boxes.single);
        return;
      }
      // A word broken across lines, or mixing directions: one piece per
      // grapheme, so each lands where it was laid out.
      var offset = start;
      for (final grapheme in string.substring(start, end).characters) {
        final next = offset + grapheme.length;
        final box = boxesFor(
          TextSelection(baseOffset: offset, extentOffset: next),
        ).firstOrNull;
        if (box != null) addRange(offset, next, style, box);
        offset = next;
      }
    }

    for (final (start, end, style) in runs) {
      var wordStart = -1;
      for (var i = start; i <= end; i++) {
        final space = i == end || _isSpace(string.codeUnitAt(i));
        if (!space && wordStart < 0) wordStart = i;
        if (space && wordStart >= 0) {
          addWord(wordStart, i, style);
          wordStart = -1;
        }
      }
    }
  }

  /// [RenderObject.getTransformTo], but also in a subtree that just left
  /// the tree.
  static Matrix4 _transformBetween(RenderObject node, RenderObject ancestor) {
    final path = <RenderObject>[node];
    for (var current = node; current != ancestor; current = current.parent!) {
      path.add(current.parent!);
    }
    final transform = Matrix4.identity();
    for (var i = path.length - 1; i > 0; i--) {
      path[i].applyPaintTransform(path[i - 1], transform);
    }
    return transform;
  }

  static TextStyle _resolve(TextStyle? style, TextScaler scaler) {
    final resolved = (style ?? const TextStyle()).copyWith(inherit: false);
    return resolved.copyWith(
      fontSize: scaler.scale(resolved.fontSize ?? kDefaultFontSize),
    );
  }

  static bool _isSpace(int unit) => switch (unit) {
    0x09 || 0x0A || 0x0B || 0x0C || 0x0D || 0x20 || 0x85 || 0xA0 => true,
    0x1680 || 0x2028 || 0x2029 || 0x202F || 0x205F || 0x3000 => true,
    PlaceholderSpan.placeholderCodeUnit => true,
    _ => unit >= 0x2000 && unit <= 0x200B,
  };
}

/// Paints a [TextLayout] in the coordinates it was captured in.
@internal
class TextLayoutPainter {
  /// Lays out every word of [layout] once.
  TextLayoutPainter(TextLayout layout)
    : _words = [
        for (final word in layout.words)
          (
            TextPainter(
              text: TextSpan(text: word.text, style: word.style),
              textDirection: word.direction,
            )..layout(),
            word.origin,
          ),
      ];

  final List<(TextPainter, Offset)> _words;

  /// Paints every word where it was laid out.
  void paint(Canvas canvas) {
    for (final (painter, origin) in _words) {
      final baseline = painter.computeDistanceToActualBaseline(
        TextBaseline.alphabetic,
      );
      painter.paint(canvas, origin - Offset(0, baseline));
    }
  }

  /// Frees the painters.
  void dispose() {
    for (final (painter, _) in _words) {
      painter.dispose();
    }
  }
}
