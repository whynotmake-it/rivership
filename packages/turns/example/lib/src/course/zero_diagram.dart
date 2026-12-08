import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:turns_example/src/course/chat.dart';

/// The idea of turns in one picture: three lists of the same chat, each
/// with a line where its scroll offset is zero, and a bracket for the
/// distance it keeps fixed between zero and the message you read.
///
/// Whatever is added inside that bracket pushes your message: older
/// messages for `ListView`, new ones for `reverse: true`, and nothing for
/// `TurnScrollView`, whose zero is at a message in the middle.
class ZeroDiagram extends StatelessWidget {
  const ZeroDiagram({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final dark = CoilTheme.of(context).brightness == Brightness.dark;
    final mono = monoStyle(text.micro).copyWith(fontSize: 10.5);
    return CustomPaint(
      size: Size.infinite,
      painter: _ZeroPainter(
        frame: colors.mutedForeground.withValues(alpha: 0.5),
        screen: colors.background,
        message: colors.mutedForeground,
        reading: colors.brandInk,
        zero: colors.foreground,
        good: dark ? const Color(0xFF34D399) : const Color(0xFF047857),
        bad: colors.error.on,
        title: mono.copyWith(
          fontWeight: text.emphasis,
          color: colors.foreground,
        ),
        turnsTitle: mono.copyWith(
          fontWeight: text.emphasis,
          color: colors.brandInk,
        ),
        detail: mono.copyWith(color: colors.mutedForeground),
        note: text.micro.copyWith(fontWeight: text.emphasis),
      ),
    );
  }
}

class _ZeroPainter extends CustomPainter {
  const _ZeroPainter({
    required this.frame,
    required this.screen,
    required this.message,
    required this.reading,
    required this.zero,
    required this.good,
    required this.bad,
    required this.title,
    required this.turnsTitle,
    required this.detail,
    required this.note,
  });

  final Color frame;
  final Color screen;
  final Color message;
  final Color reading;
  final Color zero;
  final Color good;
  final Color bad;
  final TextStyle title;
  final TextStyle turnsTitle;
  final TextStyle detail;
  final TextStyle note;

  static const _count = 9;

  /// The message you are reading, the same in all three.
  static const _reading = 4;

  /// The rows the screen shows.
  static const _firstOnScreen = 2;
  static const _lastOnScreen = 6;

  static const _titleHeight = 30.0;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 16.0;
    final columnWidth = (size.width - 2 * gap) / 3;
    const columns = [
      (name: 'ListView', detail: null, zeroAt: 0),
      (name: 'ListView', detail: 'reverse: true', zeroAt: _count),
      (name: 'TurnScrollView', detail: null, zeroAt: _reading),
    ];
    for (final (i, column) in columns.indexed) {
      _paintColumn(
        canvas,
        Rect.fromLTWH(i * (columnWidth + gap), 0, columnWidth, size.height),
        name: column.name,
        detail: column.detail,
        turns: i == 2,
        zeroAt: column.zeroAt,
      );
    }
  }

  void _paintColumn(
    Canvas canvas,
    Rect column, {
    required String name,
    required String? detail,
    required bool turns,
    required int zeroAt,
  }) {
    // The name, bottom-aligned so one- and two-line names line up.
    final titlePainter = TextPainter(
      text: TextSpan(
        children: [
          if (detail != null) TextSpan(text: '$detail\n', style: this.detail),
          TextSpan(text: name, style: turns ? turnsTitle : title),
        ],
      ),
      textDirection: TextDirection.ltr,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: column.width);
    titlePainter.paint(
      canvas,
      Offset(column.left, column.top + _titleHeight - titlePainter.height),
    );

    final listTop = column.top + _titleHeight + 10;
    final listBottom = column.bottom;
    final rowHeight = (listBottom - listTop) / _count;
    double rowTop(int index) => listTop + index * rowHeight;

    // The screen.
    final view = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        column.left,
        rowTop(_firstOnScreen) - 3,
        column.right,
        rowTop(_lastOnScreen + 1) + 1,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(view, Paint()..color = screen);

    // The messages: solid on screen, faint off it.
    for (var index = 0; index < _count; index++) {
      final onScreen = index >= _firstOnScreen && index <= _lastOnScreen;
      final width = column.width * (0.42 + 0.3 * ((index * 37) % 7) / 7);
      final left = index.isOdd ? column.right - width - 8 : column.left + 8;
      final bubble = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, rowTop(index) + 2.5, width, rowHeight - 5),
        Radius.circular((rowHeight - 5) / 2),
      );
      if (index == _reading) {
        canvas
          ..drawRRect(bubble, Paint()..color = reading.withValues(alpha: 0.18))
          ..drawRRect(
            bubble,
            Paint()
              ..color = reading
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
      } else {
        canvas.drawRRect(
          bubble,
          Paint()..color = message.withValues(alpha: onScreen ? 0.3 : 0.12),
        );
      }
    }
    canvas.drawRRect(
      view,
      Paint()
        ..color = frame
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // The distance the list keeps fixed, from zero to your message.
    final zeroY = rowTop(zeroAt);
    final readingEdge = zeroAt <= _reading
        ? rowTop(_reading) + 2.5
        : rowTop(_reading + 1) - 2.5;
    if ((readingEdge - zeroY).abs() > 4) {
      final x = column.right - 2;
      final bracket = Paint()
        ..color = zero
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;
      canvas
        ..drawLine(Offset(x, zeroY), Offset(x, readingEdge), bracket)
        ..drawLine(Offset(x - 5, readingEdge), Offset(x, readingEdge), bracket);
    }

    // Zero.
    canvas.drawLine(
      Offset(column.left, zeroY),
      Offset(column.right, zeroY),
      Paint()
        ..color = zero
        ..strokeWidth = 1.5,
    );
    final label = TextPainter(
      text: TextSpan(
        text: '0',
        style: title.copyWith(color: screen),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(column.left + 9, zeroY),
        width: label.width + 10,
        height: label.height + 2,
      ),
      Radius.circular(label.height),
    );
    canvas.drawRRect(pill, Paint()..color = zero);
    label.paint(
      canvas,
      pill.center - Offset(label.width / 2, label.height / 2),
    );
  }

  @override
  bool shouldRepaint(_ZeroPainter old) =>
      old.frame != frame ||
      old.reading != reading ||
      old.zero != zero ||
      old.good != good ||
      old.title != title;
}
