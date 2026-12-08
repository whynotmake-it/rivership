import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:turns/scroll.dart';

/// Draws the active [SliverTurnStage] over the transcript: the turn it lays
/// out (the prompt and its reply) and the empty space it reserves below so
/// the prompt can stay pinned while the reply is still short.
///
/// Reads the stage's render object after every frame; nothing here feeds
/// back into layout.
class StageOverlay extends StatefulWidget {
  const StageOverlay({required this.scrollViewKey, super.key});

  final GlobalKey scrollViewKey;

  @override
  State<StageOverlay> createState() => _StageOverlayState();
}

class _StageOverlayState extends State<StageOverlay> {
  ({Rect turn, Rect reserved, double reservedExtent})? _geometry;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(_measure);
  }

  RenderViewport? _findViewport(RenderObject node) {
    if (node is RenderViewport) return node;
    RenderViewport? found;
    node.visitChildren((child) {
      found ??= _findViewport(child);
    });
    return found;
  }

  void _measure(Duration _) {
    if (!mounted) return;
    // Every frame, for as long as the overlay is shown.
    WidgetsBinding.instance.addPostFrameCallback(_measure);
    final root = widget.scrollViewKey.currentContext?.findRenderObject();
    final self = context.findRenderObject();
    final viewport = root == null ? null : _findViewport(root);
    RenderSliverTurnStage? stage;
    viewport?.visitChildren((child) {
      if (child is RenderSliverTurnStage) stage = child;
    });
    final next = _geometryOf(viewport, stage, self);
    if (next != _geometry) setState(() => _geometry = next);
  }

  ({Rect turn, Rect reserved, double reservedExtent})? _geometryOf(
    RenderViewport? viewport,
    RenderSliverTurnStage? stage,
    RenderObject? self,
  ) {
    if (viewport == null ||
        stage == null ||
        self is! RenderBox ||
        !self.hasSize ||
        stage.geometry == null ||
        stage.geometry!.paintExtent <= 0) {
      return null;
    }
    final parentData = stage.parentData;
    if (parentData is! SliverPhysicalParentData) return null;
    // Where the stage's leading edge sits in the viewport, even when it has
    // scrolled partly off the top.
    final top =
        parentData.paintOffset.dy -
        stage.constraints.scrollOffset +
        stage.anchorOffset;
    final origin = self.globalToLocal(viewport.localToGlobal(Offset(0, top)));
    final width = self.size.width;
    final content = stage.actualContentExtent;
    final total = math.max(stage.minExtent, content);
    return (
      turn: Rect.fromLTWH(8, origin.dy, width - 16, content),
      reserved: Rect.fromLTWH(
        8,
        origin.dy + content,
        width - 16,
        total - content,
      ),
      reservedExtent: total - content,
    );
  }

  @override
  Widget build(BuildContext context) {
    final geometry = _geometry;
    if (geometry == null) return const SizedBox.expand();
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    return ClipRect(
      child: CustomPaint(
        painter: _StagePainter(
          turn: geometry.turn,
          reserved: geometry.reserved,
          stroke: colors.ring,
          fill: colors.selection.fill,
          labelStyle: text.micro.copyWith(
            color: colors.brandInk,
            fontWeight: text.emphasis,
          ),
          turnLabel: 'Pinned turn',
          reservedLabel: geometry.reservedExtent < 1
              ? null
              : 'Reserved · ${geometry.reservedExtent.round()} px',
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _StagePainter extends CustomPainter {
  const _StagePainter({
    required this.turn,
    required this.reserved,
    required this.stroke,
    required this.fill,
    required this.labelStyle,
    required this.turnLabel,
    required this.reservedLabel,
  });

  final Rect turn;
  final Rect reserved;
  final Color stroke;
  final Color fill;
  final TextStyle labelStyle;
  final String turnLabel;
  final String? reservedLabel;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = stroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;
    _dashedRect(canvas, turn, line);
    if (reserved.height > 0.5) {
      canvas.drawRect(
        reserved,
        Paint()..color = fill.withValues(alpha: fill.a * 0.55),
      );
      _hatch(canvas, reserved, stroke.withValues(alpha: 0.18));
      _dashedRect(canvas, reserved, line);
    }
    _label(canvas, turnLabel, turn.topLeft + const Offset(6, 4));
    if (reservedLabel case final label?) {
      _label(canvas, label, reserved.topLeft + const Offset(6, 6));
    }
  }

  void _label(Canvas canvas, String label, Offset at) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final box = (at & painter.size).inflate(4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(4)),
      Paint()..color = fill,
    );
    painter.paint(canvas, at);
  }

  void _hatch(Canvas canvas, Rect rect, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    canvas
      ..save()
      ..clipRect(rect);
    for (var x = rect.left - rect.height; x < rect.right; x += 10) {
      canvas.drawLine(
        Offset(x, rect.bottom),
        Offset(x + rect.height, rect.top),
        paint,
      );
    }
    canvas.restore();
  }

  void _dashedRect(Canvas canvas, Rect rect, Paint paint) {
    void dashed(Offset a, Offset b) {
      final length = (b - a).distance;
      if (length <= 0) return;
      final dir = (b - a) / length;
      for (var d = 0.0; d < length; d += 9) {
        canvas.drawLine(
          a + dir * d,
          a + dir * math.min(d + 5, length),
          paint,
        );
      }
    }

    dashed(rect.topLeft, rect.topRight);
    dashed(rect.topRight, rect.bottomRight);
    dashed(rect.bottomRight, rect.bottomLeft);
    dashed(rect.bottomLeft, rect.topLeft);
  }

  @override
  bool shouldRepaint(_StagePainter old) =>
      old.turn != turn ||
      old.reserved != reserved ||
      old.stroke != stroke ||
      old.fill != fill ||
      old.turnLabel != turnLabel ||
      old.reservedLabel != reservedLabel;
}
