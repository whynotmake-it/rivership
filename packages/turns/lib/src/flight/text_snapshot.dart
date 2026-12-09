import 'package:flutter/rendering.dart';
import 'package:meta/meta.dart';

/// A render object whose text belongs to it alone, so a [TextSnapshot]
/// taken further up stops there.
@internal
abstract interface class TextSnapshotBoundary implements RenderObject {}

/// The text below a box as it was laid out, one [TextPainter] per paragraph,
/// to paint after the text itself changed.
///
/// Takes an editor's text when there is one below the box, and else every
/// paragraph's, so an editor's placeholder, buttons and icons stay behind.
@internal
class TextSnapshot {
  TextSnapshot._(this._paragraphs, this.bounds);

  /// The text below [root], in its coordinates.
  factory TextSnapshot.capture(RenderBox root) {
    final editables = <RenderEditable>[];
    final paragraphs = <RenderParagraph>[];
    void visit(RenderObject node) {
      if (node != root && node is TextSnapshotBoundary) return;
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
    final taken = <_Paragraph>[];
    Rect? bounds;
    void take(_Paragraph? paragraph) {
      if (paragraph == null) return;
      taken.add(paragraph);
      bounds = bounds?.expandToInclude(paragraph.bounds) ?? paragraph.bounds;
    }

    if (editables.isNotEmpty) {
      for (final editable in editables) {
        take(_Paragraph.ofEditable(editable, root));
      }
    } else {
      for (final paragraph in paragraphs) {
        take(_Paragraph.ofParagraph(paragraph, root));
      }
    }
    return TextSnapshot._(taken, bounds ?? Rect.zero);
  }

  final List<_Paragraph> _paragraphs;

  /// Where the text shows, in the coordinates it was taken in.
  final Rect bounds;

  /// Whether there is no text.
  bool get isEmpty => _paragraphs.isEmpty;

  /// Paints the text where it was laid out.
  void paint(Canvas canvas) {
    for (final paragraph in _paragraphs) {
      paragraph.paint(canvas);
    }
  }

  /// Frees the painters.
  void dispose() {
    for (final paragraph in _paragraphs) {
      paragraph.painter.dispose();
    }
  }
}

class _Paragraph {
  _Paragraph._({
    required this.painter,
    required this.transform,
    required this.visible,
    required this.bounds,
  });

  /// Lays out [text] again, the way [render] laid it out, and places it
  /// where [render] painted it, in [root]'s coordinates.
  static _Paragraph? _of(
    RenderBox render,
    RenderBox root, {
    required InlineSpan text,
    required TextPainter painter,
    required double minWidth,
    required double maxWidth,
    required List<TextBox> Function(TextSelection selection) boxesFor,
    required Rect visible,
  }) {
    painter.layout(minWidth: minWidth, maxWidth: maxWidth);
    final all = TextSelection(
      baseOffset: 0,
      extentOffset: text.toPlainText().length,
    );
    final boxes = boxesFor(all);
    final own = painter.getBoxesForSelection(all);
    if (boxes.isEmpty || own.isEmpty) {
      painter.dispose();
      return null;
    }
    var shown = Rect.zero;
    for (final box in boxes) {
      final rect = box.toRect().intersect(visible);
      if (rect.isEmpty) continue;
      shown = shown.isEmpty ? rect : shown.expandToInclude(rect);
    }
    if (shown.isEmpty) {
      painter.dispose();
      return null;
    }
    final toRoot = render.getTransformTo(root);
    final offset = boxes.first.toRect().topLeft - own.first.toRect().topLeft;
    return _Paragraph._(
      painter: painter,
      transform: toRoot.clone()..translateByDouble(offset.dx, offset.dy, 0, 1),
      visible: visible.shift(-offset),
      bounds: MatrixUtils.transformRect(toRoot, shown),
    );
  }

  static _Paragraph? ofEditable(RenderEditable editable, RenderBox root) {
    final text = editable.text;
    if (text == null || !editable.hasSize) return null;
    final multiline = editable.maxLines != 1;
    // As RenderEditable leaves room for the caret: a gap of one pixel and
    // the caret's width.
    final width = multiline
        ? (editable.size.width - 1 - editable.cursorWidth).clamp(
            0.0,
            double.infinity,
          )
        : double.infinity;
    return _of(
      editable,
      root,
      text: text,
      painter: TextPainter(
        text: text,
        textAlign: editable.textAlign,
        textDirection: editable.textDirection,
        textScaler: editable.textScaler,
        // An editor's maxLines is how many lines show before it scrolls,
        // not where its text is cut off.
        locale: editable.locale,
        strutStyle: editable.strutStyle,
        textWidthBasis: editable.textWidthBasis,
        textHeightBehavior: editable.textHeightBehavior,
      ),
      minWidth: 0,
      maxWidth: width,
      boxesFor: editable.getBoxesForSelection,
      // A long draft scrolls inside its field: only what shows flies.
      visible: Offset.zero & editable.size,
    );
  }

  static _Paragraph? ofParagraph(RenderParagraph paragraph, RenderBox root) {
    var stale = !paragraph.hasSize;
    assert(() {
      stale = stale || paragraph.debugNeedsLayout;
      return true;
    }(), 'only reads whether the paragraph needs layout');
    if (stale) return null;
    final constraints = paragraph.constraints;
    final wraps =
        paragraph.softWrap || paragraph.overflow == TextOverflow.ellipsis;
    return _of(
      paragraph,
      root,
      text: paragraph.text,
      painter: TextPainter(
        text: paragraph.text,
        textAlign: paragraph.textAlign,
        textDirection: paragraph.textDirection,
        textScaler: paragraph.textScaler,
        maxLines: paragraph.maxLines,
        ellipsis: paragraph.overflow == TextOverflow.ellipsis ? '…' : null,
        locale: paragraph.locale,
        strutStyle: paragraph.strutStyle,
        textWidthBasis: paragraph.textWidthBasis,
        textHeightBehavior: paragraph.textHeightBehavior,
      ),
      minWidth: constraints.minWidth,
      maxWidth: wraps ? constraints.maxWidth : double.infinity,
      boxesFor: paragraph.getBoxesForSelection,
      visible: Offset.zero & paragraph.size,
    );
  }

  final TextPainter painter;

  /// From the painter's coordinates to the snapshot's.
  final Matrix4 transform;

  /// Where the text showed, in the painter's coordinates.
  final Rect visible;

  /// Where the text showed, in the snapshot's coordinates.
  final Rect bounds;

  void paint(Canvas canvas) {
    canvas
      ..save()
      ..transform(transform.storage)
      ..clipRect(visible);
    painter.paint(canvas, Offset.zero);
    canvas.restore();
  }
}
