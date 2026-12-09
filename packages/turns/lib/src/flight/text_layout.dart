import 'dart:math' as math;
import 'dart:typed_data';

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

  /// The part of this piece from [start] to [end], where it was laid out.
  TextPiece slice(int start, int end) {
    if (start == 0 && end == text.length) return this;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
    )..layout();
    double caret(int offset) =>
        painter.getOffsetForCaret(TextPosition(offset: offset), Rect.zero).dx;
    final shift =
        math.min(caret(start), caret(end)) -
        math.min(caret(0), caret(text.length));
    painter.dispose();
    return TextPiece(
      text: text.substring(start, end),
      style: style,
      direction: direction,
      origin: origin + Offset(shift, 0),
    );
  }
}

/// The words below a box, where they were laid out in it.
///
/// Reads an editor's text when there is one below the box, and else every
/// paragraph's, so an editor's placeholder, buttons and icons stay behind.
@internal
class TextLayout {
  TextLayout._(this.words, this.starts, this.size, this.bounds)
    : flat = words.map((word) => word.text).join();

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
    return TextLayout._(
      builder.words,
      builder.starts,
      root.size,
      builder.bounds ?? Rect.zero,
    );
  }

  /// Every word in reading order.
  final List<TextPiece> words;

  /// Where each of [words] starts in [flat].
  final List<int> starts;

  /// The text of [words] without the white space between them.
  final String flat;

  /// The size of the box the words were captured from.
  final Size size;

  /// Where the words were laid out, together, in that box.
  final Rect bounds;

  /// Whether there is no text to fly.
  bool get isEmpty => words.isEmpty;
}

class _LayoutBuilder {
  _LayoutBuilder(this.root);

  final RenderBox root;
  final words = <TextPiece>[];
  final starts = <int>[];
  Rect? bounds;
  var _length = 0;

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
      starts.add(_length);
      _length += word.length;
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

/// One piece of a flight: text that flies from [from] to [to], fades out at
/// [from] when it has no [to], or fades in at [to] when it has no [from].
@internal
class TextFragment {
  TextFragment._({this.from, this.to})
    : assert(from != null || to != null, 'a fragment has an end');

  /// Where the text leaves from, in the source's coordinates.
  final TextPiece? from;

  /// Where the text lands, in the destination's coordinates.
  final TextPiece? to;

  final _painter = TextPainter();

  /// Whether the fragment has entered the destination's viewport, so it
  /// stays clipped to it.
  var _entered = false;

  /// Paints the fragment at [t] of the way, on a canvas in the
  /// destination's coordinates (the source's while there is none).
  ///
  /// [fromToCanvas] maps the source's coordinates there, scaling the
  /// source's text by [fromScale]. Once the fragment's baseline has entered
  /// [viewport], it is clipped to it, as the destination is.
  void paint(
    Canvas canvas, {
    required double t,
    required Matrix4? fromToCanvas,
    required double fromScale,
    required double opacity,
    Rect? viewport,
  }) {
    final styleT = t.clamp(0.0, 1.0);
    final from = this.from;
    final to = this.to;
    Offset? fromOrigin;
    TextStyle? fromStyle;
    if (from != null) {
      fromOrigin = fromToCanvas == null
          ? from.origin
          : MatrixUtils.transformPoint(fromToCanvas, from.origin);
      fromStyle = fromScale == 1
          ? from.style
          : from.style.copyWith(fontSize: from.style.fontSize! * fromScale);
    }
    final (piece, style, origin, alpha) = switch ((from, to)) {
      (_?, final to?) => (
        to,
        TextStyle.lerp(fromStyle, to.style, styleT)!,
        Offset.lerp(fromOrigin, to.origin, t)!,
        1.0,
      ),
      (final from?, null) => (
        from,
        fromStyle!,
        fromOrigin!,
        (1 - styleT * 2).clamp(0.0, 1.0),
      ),
      (null, final to?) => (
        to,
        to.style,
        to.origin,
        (styleT * 2 - 1).clamp(0.0, 1.0),
      ),
      (null, null) => throw StateError('A fragment has an end.'),
    };
    final shown = alpha * opacity;
    if (shown <= 0) return;
    final layered = shown < 1 && style.foreground != null;
    _painter
      ..text = TextSpan(
        text: piece.text,
        style: layered || shown >= 1 ? style : _faded(style, shown),
      )
      ..textDirection = piece.direction
      ..layout();
    final baseline = _painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final at = origin - Offset(0, baseline);
    if (viewport != null && !_entered) _entered = viewport.contains(origin);
    final clipped = viewport != null && _entered;
    if (clipped) {
      canvas
        ..save()
        ..clipRect(viewport);
    }
    if (layered) {
      canvas.saveLayer(
        null,
        Paint()..color = Color.fromRGBO(0, 0, 0, shown),
      );
      _painter.paint(canvas, at);
      canvas.restore();
    } else {
      _painter.paint(canvas, at);
    }
    if (clipped) canvas.restore();
  }

  static TextStyle _faded(TextStyle style, double alpha) {
    final color = style.color ?? const Color(0xFF000000);
    return style.copyWith(
      color: color.withValues(alpha: color.a * alpha),
      decorationColor: style.decorationColor?.withValues(
        alpha: style.decorationColor!.a * alpha,
      ),
    );
  }

  /// Frees the painter.
  void dispose() => _painter.dispose();
}

/// The fragments of a flight from one [TextLayout] to another.
@internal
class TextFlightScene {
  TextFlightScene._(this.fragments);

  /// Pairs the characters of [from] with those of [to], in order.
  ///
  /// Matched characters fly, split wherever either side breaks them into
  /// words, lines or styles; the rest fade. Without [to], everything stays
  /// at [from].
  factory TextFlightScene.pair(TextLayout from, TextLayout? to) {
    if (to == null) {
      return TextFlightScene._([
        for (final word in from.words) TextFragment._(from: word),
      ]);
    }
    final match = matchCharacters(from.flat, to.flat);
    final owner = _owners(from);
    final used = List.filled(from.flat.length, false);
    final fragments = <TextFragment>[];
    for (final (index, word) in to.words.indexed) {
      final start = to.starts[index];
      final end = start + word.text.length;
      var j = start;
      while (j < end) {
        final i = match[j];
        var k = j + 1;
        if (i < 0) {
          while (k < end && match[k] < 0) {
            k++;
          }
          fragments.add(TextFragment._(to: word.slice(j - start, k - start)));
        } else {
          final source = owner[i];
          final sourceStart = from.starts[source];
          final sourceEnd = sourceStart + from.words[source].text.length;
          while (k < end &&
              match[k] == match[k - 1] + 1 &&
              match[k] < sourceEnd) {
            k++;
          }
          for (var u = i; u < i + (k - j); u++) {
            used[u] = true;
          }
          fragments.add(
            TextFragment._(
              from: from.words[source].slice(
                i - sourceStart,
                i + (k - j) - sourceStart,
              ),
              to: word.slice(j - start, k - start),
            ),
          );
        }
        j = k;
      }
    }
    for (final (index, word) in from.words.indexed) {
      final start = from.starts[index];
      final end = start + word.text.length;
      var i = start;
      while (i < end) {
        if (used[i]) {
          i++;
          continue;
        }
        var k = i + 1;
        while (k < end && !used[k]) {
          k++;
        }
        fragments.add(TextFragment._(from: word.slice(i - start, k - start)));
        i = k;
      }
    }
    return TextFlightScene._(fragments);
  }

  /// What flies.
  final List<TextFragment> fragments;

  /// Paints every fragment; see [TextFragment.paint].
  void paint(
    Canvas canvas, {
    required double t,
    Matrix4? fromToCanvas,
    double fromScale = 1,
    double opacity = 1,
    Rect? viewport,
  }) {
    for (final fragment in fragments) {
      fragment.paint(
        canvas,
        t: t,
        fromToCanvas: fromToCanvas,
        fromScale: fromScale,
        viewport: viewport,
        opacity: opacity,
      );
    }
  }

  /// Frees the painters.
  void dispose() {
    for (final fragment in fragments) {
      fragment.dispose();
    }
  }

  static List<int> _owners(TextLayout layout) {
    final owners = List.filled(layout.flat.length, 0);
    for (final (index, word) in layout.words.indexed) {
      final start = layout.starts[index];
      owners.fillRange(start, start + word.text.length, index);
    }
    return owners;
  }
}

/// The largest middle section [matchCharacters] compares character by
/// character.
const _maxCells = 1 << 20;

/// For each code unit of [b], the code unit of [a] it is matched with, or -1.
///
/// A longest common subsequence, after taking the common start and end, so
/// equal texts and texts that only gained or lost a few characters, such as
/// markdown syntax, match in linear time. Middles larger than [_maxCells]
/// stay unmatched.
@internal
List<int> matchCharacters(String a, String b) {
  final result = List.filled(b.length, -1);
  var start = 0;
  while (start < a.length &&
      start < b.length &&
      a.codeUnitAt(start) == b.codeUnitAt(start)) {
    result[start] = start;
    start++;
  }
  var endA = a.length;
  var endB = b.length;
  while (endA > start &&
      endB > start &&
      a.codeUnitAt(endA - 1) == b.codeUnitAt(endB - 1)) {
    endA--;
    endB--;
    result[endB] = endA;
  }
  final rows = endA - start;
  final columns = endB - start;
  if (rows == 0 || columns == 0 || rows * columns > _maxCells) return result;
  final width = columns + 1;
  // At most 2^20 cells, so the shorter side, and every length, fits 16 bits.
  final lengths = Uint16List((rows + 1) * width);
  for (var i = rows - 1; i >= 0; i--) {
    for (var j = columns - 1; j >= 0; j--) {
      lengths[i * width +
          j] = a.codeUnitAt(start + i) == b.codeUnitAt(start + j)
          ? lengths[(i + 1) * width + j + 1] + 1
          : math.max(lengths[(i + 1) * width + j], lengths[i * width + j + 1]);
    }
  }
  var i = 0;
  var j = 0;
  while (i < rows && j < columns) {
    if (a.codeUnitAt(start + i) == b.codeUnitAt(start + j)) {
      result[start + j] = start + i;
      i++;
      j++;
    } else if (lengths[(i + 1) * width + j] >= lengths[i * width + j + 1]) {
      i++;
    } else {
      j++;
    }
  }
  return result;
}
