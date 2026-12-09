import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';
import 'package:turns_example/src/course/chat.dart';

/// Finds the messages inside one pane of a comparison, so a chapter can
/// measure where the message you are reading was before a change and
/// where it is after.
///
/// Give each message [keyFor] its id and put [viewportKey] on the pane's
/// scroll view. Messages in the scroll view's cache are laid out though not
/// painted, so a message pushed just out of view is still found: give the
/// scroll view a generous cache extent.
class ReadingProbe {
  final viewportKey = GlobalKey(debugLabel: 'ReadingProbe.viewport');
  final _keys = <Object, GlobalKey>{};

  /// The key to put on message [id].
  GlobalKey keyFor(Object id) => _keys.putIfAbsent(id, GlobalKey.new);

  /// Forgets every message, for a pane that starts over.
  void clear() => _keys.clear();

  RenderBox? get _viewport {
    final box = viewportKey.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box : null;
  }

  /// The pane's height.
  double get height => _viewport?.size.height ?? 0;

  /// Where message [id] is in the pane, or null when it is not laid out.
  Rect? rectOf(Object id) {
    final box = _keys[id]?.currentContext?.findRenderObject();
    final viewport = _viewport;
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    if (viewport == null) return null;
    final topLeft = viewport.globalToLocal(box.localToGlobal(Offset.zero));
    return topLeft & box.size;
  }

  /// Whether message [id] is on screen in the pane, at least half of it.
  bool isOnScreen(Object id) {
    final rect = rectOf(id);
    if (rect == null) return false;
    final visible = rect.intersect(Offset.zero & Size(rect.right, height));
    return visible.height >= rect.height / 2;
  }

  /// The message across the pane's middle, or the one nearest it.
  Object? middleItem() {
    final middle = height / 2;
    Object? best;
    var bestDistance = double.infinity;
    for (final id in _keys.keys) {
      final rect = rectOf(id);
      if (rect == null || rect.bottom < 0 || rect.top > height) continue;
      final distance = rect.top <= middle && rect.bottom >= middle
          ? 0.0
          : math.min((rect.top - middle).abs(), (rect.bottom - middle).abs());
      if (distance < bestDistance) {
        bestDistance = distance;
        best = id;
      }
    }
    return best;
  }
}

/// Where the message you were reading was, and where it went.
@immutable
class ReadingMove {
  const ReadingMove({required this.id, required this.before, this.after});

  /// The message you were reading.
  final Object id;

  /// Where it was, in the pane.
  final Rect before;

  /// Where it is now, or null when it left the laid-out part of the list.
  final Rect? after;

  /// How far it moved down (negative: up), or null when it left.
  double? get moved => switch (after) {
    final after? => after.top - before.top,
    null => null,
  };

  /// Whether it stayed where it was, to the pixel.
  bool get stayed => switch (moved) {
    final moved? => moved.abs() < 0.5,
    null => false,
  };
}

/// The motion a chapter's change plays on, such as a message arriving or a
/// photo finishing loading: slower than Coil's tokens, so you can follow
/// where each list moves. Instant under reduced motion; the panes still say
/// how far the message you read moved.
Motion changeMotionOf(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false
    ? const Motion.instant()
    : const Motion.smoothSpring(duration: Duration(milliseconds: 450));

/// The most frames [measureReadingMoves] waits for animations to settle, in
/// case something keeps ticking, such as a fling you started meanwhile.
const _maxSettleFrames = 240;

/// Runs [change] and measures, in every probe, how far the message you are
/// reading moved: [reading] for that probe while it is on screen, otherwise
/// the message across the pane's middle.
///
/// Waits [frames] frames after the change, so lists that correct their
/// position in the frames after a change are measured once they have. With
/// [untilSettled], it also waits for the animations the change started
/// (a message growing in on [changeMotionOf]) to come to rest, so the move
/// is measured where the message ends up.
Future<List<ReadingMove?>> measureReadingMoves(
  List<ReadingProbe> probes,
  VoidCallback change, {
  List<Object?> reading = const [],
  int frames = 2,
  bool untilSettled = false,
}) async {
  final references = [
    for (final (i, probe) in probes.indexed)
      switch (i < reading.length ? reading[i] : null) {
        final id? when probe.isOnScreen(id) => id,
        _ => probe.middleItem(),
      },
  ];
  final befores = [
    for (final (i, probe) in probes.indexed)
      switch (references[i]) {
        final id? => probe.rectOf(id),
        null => null,
      },
  ];
  change();
  bool animating() => SchedulerBinding.instance.transientCallbackCount > 0;
  for (
    var i = 0;
    i < frames || (untilSettled && animating() && i < _maxSettleFrames);
    i++
  ) {
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
  }
  return [
    for (final (i, probe) in probes.indexed)
      switch ((references[i], befores[i])) {
        (final id?, final before?) => ReadingMove(
          id: id,
          before: before,
          after: probe.rectOf(id),
        ),
        _ => null,
      },
  ];
}

/// Side-by-side panes of the same chat, each a different scroll view, with
/// hairlines between them.
class ComparePanes extends StatelessWidget {
  const ComparePanes({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final border = CoilTheme.of(context).colors.border;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) SizedBox(width: 1, child: ColoredBox(color: border)),
          Expanded(child: child),
        ],
      ],
    );
  }
}

/// Whether a pane is narrow enough that its messages draw small.
class PaneScale extends InheritedWidget {
  const PaneScale({required this.compact, required super.child, super.key});

  final bool compact;

  /// Whether the pane around [context] is narrow.
  static bool compactOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PaneScale>()?.compact ?? false;

  @override
  bool updateShouldNotify(PaneScale oldWidget) => compact != oldWidget.compact;
}

/// One pane of a comparison: its scroll view's name on top, what happened
/// to the message you were reading under it, and the list itself with the
/// move drawn over it.
class ComparePane extends StatelessWidget {
  const ComparePane({
    required this.title,
    required this.child,
    super.key,
    this.detail,
    this.turns = false,
    this.move,
    this.verdict,
    this.onUserScroll,
  });

  /// The scroll view, such as `ListView`.
  final String title;

  /// How it is set up, such as `reverse: true`.
  final String? detail;

  /// Whether this is the turns pane, named in the brand color.
  final bool turns;

  /// The last measured move, drawn over the list.
  final ReadingMove? move;

  /// A short status under the pane's name, only for a chapter whose result
  /// is not a [move] drawn on the list. Most panes leave it out: the arrow
  /// over the list, labelled with its distance, is the result.
  final Widget? verdict;

  /// Called when you drag or wheel the list, to clear a stale [move].
  final VoidCallback? onUserScroll;

  final Widget child;

  /// Below this width a pane draws its messages small.
  static const compactWidth = 220.0;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final move = this.move;
    final verdict = this.verdict;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < compactWidth;
        return PaneScale(
          compact: compact,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.background,
                  border: Border(bottom: BorderSide(color: colors.border)),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 8 : 12,
                    8,
                    compact ? 8 : 12,
                    8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: title,
                              style: TextStyle(
                                fontWeight: text.emphasis,
                                color: turns ? colors.brandInk : null,
                              ),
                            ),
                            if (detail case final detail?)
                              TextSpan(
                                text: compact ? '\n$detail' : '  $detail',
                                style: TextStyle(
                                  color: colors.mutedForeground,
                                ),
                              ),
                          ],
                        ),
                        style: monoStyle(text.caption).copyWith(
                          fontSize: compact ? 11 : 12,
                        ),
                      ),
                      if (verdict != null) ...[
                        const SizedBox(height: 6),
                        verdict,
                      ],
                    ],
                  ),
                ),
              ),
              Expanded(
                child: NotificationListener<ScrollUpdateNotification>(
                  onNotification: (notification) {
                    if (notification.dragDetails != null) onUserScroll?.call();
                    return false;
                  },
                  child: Listener(
                    onPointerSignal: (_) => onUserScroll?.call(),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        child,
                        if (move != null)
                          IgnorePointer(
                            child: CustomPaint(
                              painter: MovePainter(
                                before: move.before,
                                after: move.after,
                                color: move.stayed
                                    ? colors.brandInk
                                    : colors.error.on,
                                label: MoveVerdict.labelOf(move),
                                labelStyle: monoStyle(text.micro).copyWith(
                                  color: colors.background,
                                  fontWeight: text.emphasis,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// What a pane did to the message you were reading, in a few words:
/// "Stayed put", "Moved 212 px down", "Pushed out of view".
class MoveVerdict extends StatelessWidget {
  const MoveVerdict({required this.move, super.key});

  final ReadingMove move;

  /// The distance [move] moved, in a few characters: "0 px", "264 px".
  static String labelOf(ReadingMove move) => switch (move.moved) {
    _ when move.stayed => '0 px',
    null => 'out of view',
    final moved => '${moved.abs().round()} px',
  };

  @override
  Widget build(BuildContext context) {
    final moved = move.moved;
    final label = switch (moved) {
      _ when move.stayed => 'Stayed put',
      null => 'Pushed out of view',
      final moved =>
        'Moved ${moved.abs().round()} px ${moved > 0 ? 'down' : 'up'}',
    };
    return VerdictBadge(good: move.stayed, label: label);
  }
}

/// A small dot-and-words badge: brand when [good], red otherwise.
class VerdictBadge extends StatelessWidget {
  const VerdictBadge({required this.good, required this.label, super.key});

  final bool good;
  final String label;

  @override
  Widget build(BuildContext context) => CoilBadge(
    variant: CoilBadgeVariant.dot,
    color: good ? CoilBadgeColor.emerald : CoilBadgeColor.red,
    shape: CoilBadgeShape.pill,
    size: CoilSize.compact,
    child: Text(label, maxLines: 2),
  );
}

/// A dashed outline where the message was, and an arrow to where it went.
class MovePainter extends CustomPainter {
  const MovePainter({
    required this.before,
    required this.after,
    required this.color,
    this.label,
    this.labelStyle,
  });

  final Rect before;
  final Rect? after;
  final Color color;

  /// The distance, in a pill on the arrow, or beside the outline when the
  /// message stayed.
  final String? label;
  final TextStyle? labelStyle;

  void _paintLabel(Canvas canvas, Size size, Offset center) {
    final label = this.label;
    if (label == null) return;
    final painter = TextPainter(
      text: TextSpan(text: label, style: labelStyle),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final pill = Rect.fromCenter(
      center: center,
      width: painter.width + 12,
      height: painter.height + 6,
    );
    // Kept inside the pane.
    final dx = pill.left < 4
        ? 4 - pill.left
        : pill.right > size.width - 4
        ? size.width - 4 - pill.right
        : 0.0;
    final dy = pill.top < 4
        ? 4 - pill.top
        : pill.bottom > size.height - 4
        ? size.height - 4 - pill.bottom
        : 0.0;
    final placed = pill.shift(Offset(dx, dy));
    canvas.drawRRect(
      RRect.fromRectAndRadius(placed, Radius.circular(placed.height / 2)),
      Paint()..color = color,
    );
    painter.paint(canvas, placed.topLeft + const Offset(6, 3));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final ghost = before.inflate(3);
    for (final (a, b) in [
      (ghost.topLeft, ghost.topRight),
      (ghost.topRight, ghost.bottomRight),
      (ghost.bottomRight, ghost.bottomLeft),
      (ghost.bottomLeft, ghost.topLeft),
    ]) {
      final length = (b - a).distance;
      if (length == 0) continue;
      final direction = (b - a) / length;
      for (var d = 0.0; d < length; d += 8) {
        canvas.drawLine(
          a + direction * d,
          a + direction * math.min(d + 4, length),
          paint,
        );
      }
    }

    final x = before.center.dx;
    final after = this.after;
    final down = after == null || after.top >= before.top;
    final start = Offset(x, down ? before.bottom + 5 : before.top - 5);
    final end = switch (after) {
      null => Offset(x, size.height - 4),
      _ when down => Offset(x, math.min(after.top - 3, size.height - 4)),
      _ => Offset(x, math.max(after.bottom + 3, 4)),
    };
    if ((end.dy - start.dy).abs() < 10 || (down != (end.dy > start.dy))) {
      // No arrow: the label sits on the outline's corner.
      _paintLabel(canvas, size, Offset(ghost.right - 20, ghost.top));
      return;
    }
    final line = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final tip = down ? -8.0 : 8.0;
    canvas
      ..drawLine(start, end, line)
      ..drawPath(
        Path()
          ..moveTo(end.dx - 6, end.dy + tip)
          ..lineTo(end.dx, end.dy)
          ..lineTo(end.dx + 6, end.dy + tip),
        line,
      );
    _paintLabel(canvas, size, Offset(x, (start.dy + end.dy) / 2));
  }

  @override
  bool shouldRepaint(MovePainter old) =>
      old.before != before ||
      old.after != after ||
      old.color != color ||
      old.label != label;
}
