import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:turns_example/src/course/compare.dart';

/// One message in a chapter's chat.
@immutable
class ChatLine {
  const ChatLine({
    required this.id,
    required this.text,
    this.mine = false,
    this.day = 0,
  });

  /// Stable identity, also shown as the message's number.
  final int id;
  final String text;

  /// Sent by you: drawn on the right.
  final bool mine;

  /// Which day it belongs to, for its tint: every day looks different, so a
  /// day loading above you is easy to tell from the one you were reading.
  final int day;
}

/// Day names, oldest first, for chats that span a week.
const chatDayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// A hue per day.
const _dayHues = [210.0, 150.0, 30.0, 280.0, 0.0, 95.0, 330.0];

/// The tint of [day]'s bubbles, readable in light and dark.
Color chatDayColor(BuildContext context, int day) {
  final dark = CoilTheme.of(context).brightness == Brightness.dark;
  return HSLColor.fromAHSL(
    1,
    _dayHues[day % _dayHues.length],
    dark ? 0.32 : 0.62,
    dark ? 0.24 : 0.91,
  ).toColor();
}

/// The ink of [day]'s accents, such as its header.
Color chatDayInk(BuildContext context, int day) {
  final dark = CoilTheme.of(context).brightness == Brightness.dark;
  return HSLColor.fromAHSL(
    1,
    _dayHues[day % _dayHues.length],
    dark ? 0.6 : 0.55,
    dark ? 0.72 : 0.36,
  ).toColor();
}

/// A chat bubble with its number beside it, tinted by its day.
///
/// [reading] outlines it: the message you are reading. Draws small inside
/// a compact [PaneScale].
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    required this.line,
    super.key,
    this.reading = false,
    this.child,
  });

  final ChatLine line;
  final bool reading;

  /// Something under the text, such as a photo.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final compact = PaneScale.compactOf(context);
    final radius = BorderRadius.circular(compact ? 12 : 16);
    final number = Text(
      '${line.id}',
      style: text.muted.micro.tabular.copyWith(fontSize: compact ? 9 : 10),
    );
    final bubble = Flexible(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: chatDayColor(context, line.day),
          shape: RoundedSuperellipseBorder(
            borderRadius: radius,
            side: reading
                ? BorderSide(color: colors.brandInk, width: 2)
                : BorderSide.none,
          ),
        ),
        child: Padding(
          padding: compact
              ? const EdgeInsets.symmetric(horizontal: 7, vertical: 4)
              : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                line.text,
                style: (compact ? text.caption : text.body).copyWith(
                  color: colors.foreground,
                ),
              ),
              if (child case final child?) ...[
                SizedBox(height: compact ? 4 : 6),
                child,
              ],
            ],
          ),
        ),
      ),
    );
    final gap = SizedBox(width: compact ? 3 : 6);
    return Padding(
      padding: EdgeInsets.only(
        left: line.mine ? (compact ? 6 : 40) : 0,
        right: line.mine ? 0 : (compact ? 6 : 40),
      ),
      child: Row(
        mainAxisAlignment: line.mine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: line.mine ? [number, gap, bubble] : [bubble, gap, number],
      ),
    );
  }
}

/// [style] in the monospace face, for API names and measurements.
TextStyle monoStyle(TextStyle style) => style.copyWith(
  fontFamily: 'JetBrains Mono',
  fontFamilyFallback: const ['monospace'],
);
