import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/showcases/channel/channel_data.dart';

/// The colors of [person], readable in light and dark.
({Color fill, Color ink}) personColors(BuildContext context, Person person) {
  final dark = CoilTheme.of(context).brightness == Brightness.dark;
  return (
    fill: HSLColor.fromAHSL(
      1,
      person.hue,
      dark ? 0.35 : 0.55,
      dark ? 0.3 : 0.86,
    ).toColor(),
    ink: HSLColor.fromAHSL(
      1,
      person.hue,
      dark ? 0.65 : 0.6,
      dark ? 0.75 : 0.32,
    ).toColor(),
  );
}

/// A day's header: a hairline with the day's pill in the list, and the pill
/// alone, floating, while it sticks to the top.
///
/// It reads its role from [TurnSectionHeader] in its context, so the same
/// widget serves as the inline header, the sticky copy and the stuck one
/// (the inline header while its sticky copy stands in for it: the line
/// stays, the pill's gap waits for it to slot back).
class DayHeader extends StatelessWidget {
  const DayHeader({required this.label, super.key});

  final String label;

  static const height = 40.0;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final sticky = TurnSectionHeader.isStickyOf(context);
    final stuck = TurnSectionHeader.isStuckOf(context);
    final pill = _DayPill(label: label, floats: sticky);
    final line = Expanded(
      child: ColoredBox(
        color: colors.border,
        child: const SizedBox(height: 1),
      ),
    );
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: sticky
            ? Center(child: pill)
            : Row(
                children: [
                  line,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Visibility.maintain(visible: !stuck, child: pill),
                  ),
                  line,
                ],
              ),
      ),
    );
  }
}

/// The day pill. The floating copy gains a fill and a shadow as its day
/// scrolls past the top, and loses them as the day comes back, so it slots
/// into the line looking exactly like the pill there.
class _DayPill extends StatelessWidget {
  const _DayPill({required this.label, required this.floats});

  final String label;
  final bool floats;

  /// How far past the top the day scrolls for the pill to fully lift.
  static const _liftDistance = 16.0;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    // Only the floating copy reads its slot offset, so only it rebuilds as
    // the list scrolls.
    final lift = floats
        ? (-TurnSectionHeader.slotOffsetOf(context) / _liftDistance).clamp(
            0.0,
            1.0,
          )
        : 0.0;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: Color.lerp(colors.background, colors.surfaces[2], lift),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(color: colors.border),
        ),
        shadows: [
          BoxShadow(
            color: colors.shadowColor.withValues(alpha: 0.2 * lift),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Text(
          label,
          style: text.micro.copyWith(fontWeight: text.emphasis),
        ),
      ),
    );
  }
}

/// The red "New" line above the first message you have not read.
class UnreadDivider extends StatelessWidget {
  const UnreadDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    return Padding(
      key: const Key('channel.unread_divider'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: ColoredBox(
              color: colors.error.on.withValues(alpha: 0.7),
              child: const SizedBox(height: 1.5),
            ),
          ),
          const SizedBox(width: 8),
          const CoilBadge(
            color: CoilBadgeColor.red,
            shape: CoilBadgeShape.pill,
            size: CoilSize.compact,
            child: Text('New'),
          ),
        ],
      ),
    );
  }
}

/// [body] with each case-insensitive [term] in it marked.
TextSpan _marked(String body, String? term, CoilColors colors) {
  if (term == null || term.isEmpty) return TextSpan(text: body);
  final lower = body.toLowerCase();
  final needle = term.toLowerCase();
  final spans = <TextSpan>[];
  var start = 0;
  for (
    var at = lower.indexOf(needle);
    at >= 0;
    at = lower.indexOf(needle, start)
  ) {
    if (at > start) spans.add(TextSpan(text: body.substring(start, at)));
    spans.add(
      TextSpan(
        text: body.substring(at, at + needle.length),
        style: TextStyle(
          backgroundColor: colors.brandInk.withValues(alpha: 0.2),
          color: colors.foreground,
        ),
      ),
    );
    start = at + needle.length;
  }
  if (start < body.length) spans.add(TextSpan(text: body.substring(start)));
  return TextSpan(children: spans);
}

/// One message: avatar, name and time unless it continues the one before,
/// what it replies to, its text, an attachment, and reactions.
class MessageRow extends StatelessWidget {
  const MessageRow({
    required this.message,
    required this.continues,
    required this.quoted,
    required this.highlighted,
    required this.linked,
    required this.unreadDivider,
    required this.onQuoteTap,
    required this.onReact,
    super.key,
    this.term,
  });

  final ChannelMessage message;

  /// A word being searched for, marked wherever it appears in the text.
  final String? term;

  /// Same author, minutes after the message before: no avatar or name.
  final bool continues;

  /// The message this one replies to.
  final ChannelMessage? quoted;

  /// Lit up after a jump lands on it.
  final bool highlighted;

  /// The message the channel was opened at, from a link.
  final bool linked;

  /// Whether the "New" line goes above it.
  final bool unreadDivider;

  final VoidCallback onQuoteTap;
  final ValueChanged<int> onReact;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final motion = CoilTheme.motionOf(context);
    final compact = MediaQuery.sizeOf(context).width < 600;
    final avatarSize = compact ? 30.0 : 34.0;
    final gutter = compact ? 12.0 : 20.0;
    final person = message.author;
    final quoted = this.quoted;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!continues)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  person.name,
                  style: text.body.copyWith(fontWeight: text.emphasis),
                ),
                Text(message.time, style: text.muted.caption.tabular),
                if (linked)
                  const CoilBadge(
                    size: CoilSize.compact,
                    shape: CoilBadgeShape.pill,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        Icon(LucideIcons.link, size: 11),
                        Text('Linked'),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (quoted != null)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: _Quote(
                key: ValueKey('channel.quote.${message.id}'),
                quoted: quoted,
                onTap: onQuoteTap,
              ),
            ),
          ),
        Text.rich(
          _marked(message.text, term, colors),
          style: text.body.copyWith(height: 1.4),
        ),
        if (message.attachment case final attachment?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: switch (attachment) {
              PhotoAttachment() => _Photo(photo: attachment),
              FileAttachment() => _File(file: attachment),
            },
          ),
        if (message.reactions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (i, reaction) in message.reactions.indexed)
                  _ReactionChip(reaction: reaction, onTap: () => onReact(i)),
              ],
            ),
          ),
      ],
    );

    final row = Padding(
      padding: EdgeInsets.fromLTRB(
        gutter,
        continues ? 2 : 10,
        gutter,
        4,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: avatarSize,
            child: continues ? null : _Avatar(person: person, size: avatarSize),
          ),
          SizedBox(width: compact ? 10 : 12),
          Expanded(child: body),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (unreadDivider) const UnreadDivider(),
        SingleMotionBuilder(
          value: highlighted ? 1.0 : 0.0,
          motion: highlighted ? motion.quick : motion.gentleExit,
          child: row,
          builder: (context, t, child) => DecoratedBox(
            decoration: BoxDecoration(
              color: colors.brandInk.withValues(
                alpha: 0.12 * t.clamp(0.0, 1.0),
              ),
            ),
            child: child,
          ),
        ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.person, required this.size});

  final Person person;
  final double size;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final tint = personColors(context, person);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: tint.fill,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(size * 0.32),
          ),
        ),
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child: Text(
              person.initials,
              style: text.caption.copyWith(
                color: tint.ink,
                fontWeight: text.emphasis,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What a message replies to; tapping it flies to the original.
class _Quote extends StatelessWidget {
  const _Quote({required this.quoted, required this.onTap, super.key});

  final ChannelMessage quoted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final tint = personColors(context, quoted.author);
    final radius = BorderRadius.circular(CoilTheme.radiiOf(context).item);
    return Semantics(
      button: true,
      label:
          'Reply to ${quoted.author.name}, ${quoted.dayLabel}. '
          'Show the original.',
      child: CoilInteraction(
        onPressed: onTap,
        excludeFromSemantics: true,
        builder: (context, states, child) => CoilFocusRing(
          visible: states.contains(WidgetState.focused),
          borderRadius: radius,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: states.contains(WidgetState.pressed)
                  ? colors.pressed
                  : states.contains(WidgetState.hovered)
                  ? colors.hover
                  : colors.fill.withValues(alpha: 0.5),
              shape: RoundedSuperellipseBorder(borderRadius: radius),
            ),
            child: child,
          ),
        ),
        child: IntrinsicHeight(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: ColoredBox(
                  color: tint.ink,
                  child: const SizedBox(width: 3),
                ),
              ),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 12, 7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: quoted.author.name,
                              style: TextStyle(
                                color: tint.ink,
                                fontWeight: text.emphasis,
                              ),
                            ),
                            TextSpan(
                              text: '  ${quoted.dayLabel}, ${quoted.time}',
                              style: TextStyle(color: colors.mutedForeground),
                            ),
                          ],
                        ),
                        style: text.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        quoted.text,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.muted.caption,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A photo from the all-sky camera or the dome: a night sky, painted from
/// the photo's seed so every one is different.
class _Photo extends StatelessWidget {
  const _Photo({required this.photo});

  final PhotoAttachment photo;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(CoilTheme.radiiOf(context).container);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Semantics(
        image: true,
        label: 'Photo',
        child: ClipRSuperellipse(
          borderRadius: radius,
          child: AspectRatio(
            aspectRatio: photo.aspect,
            child: CustomPaint(painter: _SkyPainter(photo.seed)),
          ),
        ),
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  const _SkyPainter(this.seed);

  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(seed);
    final hue = 200 + random.nextDouble() * 70;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            HSLColor.fromAHSL(1, hue, 0.55, 0.07).toColor(),
            HSLColor.fromAHSL(1, hue + 20, 0.45, 0.2).toColor(),
            HSLColor.fromAHSL(1, hue + 40, 0.35, 0.34).toColor(),
          ],
        ).createShader(rect),
    );
    // A faint band of the galaxy across some skies.
    if (random.nextBool()) {
      final band = Path()
        ..moveTo(0, size.height * random.nextDouble())
        ..quadraticBezierTo(
          size.width * 0.5,
          size.height * random.nextDouble(),
          size.width,
          size.height * random.nextDouble(),
        );
      canvas.drawPath(
        band,
        Paint()
          ..color = const Color(0x22FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.height * 0.22
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
      );
    }
    final star = Paint();
    for (var i = 0; i < 90; i++) {
      final point = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height * 0.85,
      );
      final r = random.nextDouble() < 0.08 ? 1.6 : 0.7;
      star.color = Color.fromRGBO(
        255,
        255,
        255,
        0.4 + random.nextDouble() * 0.6,
      );
      canvas.drawCircle(point, r, star);
    }
    // The ridge line and the dome on it.
    final ridge = Path()..moveTo(0, size.height);
    var x = 0.0;
    var y = size.height * (0.8 + random.nextDouble() * 0.08);
    ridge.lineTo(0, y);
    while (x < size.width) {
      x += size.width / 12;
      y = (y + (random.nextDouble() - 0.5) * size.height * 0.06).clamp(
        size.height * 0.74,
        size.height * 0.92,
      );
      ridge.lineTo(x, y);
    }
    ridge
      ..lineTo(size.width, size.height)
      ..close();
    final ground = Paint()..color = const Color(0xFF05070C);
    canvas.drawPath(ridge, ground);
    final domeX = size.width * (0.2 + random.nextDouble() * 0.6);
    final domeR = size.height * 0.07;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(domeX, size.height * 0.84), radius: domeR),
      math.pi,
      math.pi,
      true,
      ground,
    );
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.seed != seed;
}

class _File extends StatelessWidget {
  const _File({required this.file});

  final FileAttachment file;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final radius = BorderRadius.circular(CoilTheme.radiiOf(context).item);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.surfaces[1],
        shape: RoundedSuperellipseBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.border),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.fileText, size: 18, color: colors.brandInk),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.caption.copyWith(fontWeight: text.emphasis),
                  ),
                  Text(file.size, style: text.muted.micro),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReactionChip extends StatelessWidget {
  const _ReactionChip({required this.reaction, required this.onTap});

  final Reaction reaction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final mine = reaction.mine;
    final radius = BorderRadius.circular(999);
    return Semantics(
      button: true,
      toggled: mine,
      label: '${reaction.kind.label}, ${reaction.count}',
      child: CoilInteraction(
        onPressed: onTap,
        excludeFromSemantics: true,
        builder: (context, states, child) => CoilFocusRing(
          visible: states.contains(WidgetState.focused),
          borderRadius: radius,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: mine
                  ? colors.brandInk.withValues(alpha: 0.12)
                  : states.contains(WidgetState.hovered)
                  ? colors.hover
                  : colors.fill.withValues(alpha: 0.6),
              shape: RoundedSuperellipseBorder(
                borderRadius: radius,
                side: BorderSide(
                  color: mine
                      ? colors.brandInk.withValues(alpha: 0.5)
                      : colors.border,
                ),
              ),
            ),
            child: child,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 3, 9, 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              Icon(
                reaction.kind.icon,
                size: 13,
                color: mine ? colors.brandInk : colors.mutedForeground,
              ),
              Text(
                '${reaction.count}',
                style: text.caption.tabular.copyWith(
                  color: mine ? colors.brandInk : colors.foreground,
                  fontWeight: text.emphasis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A pill that floats over the channel: brand-filled, with a shadow.
class FloatingPill extends StatelessWidget {
  const FloatingPill({
    required this.icon,
    required this.label,
    required this.onPressed,
    super.key,
    this.semanticLabel,
  });

  final IconData icon;
  final String label;
  final String? semanticLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: colors.shadowColor.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: CoilButton(
        variant: CoilButtonVariant.brand,
        size: CoilSize.compact,
        semanticLabel: semanticLabel,
        leading: Icon(icon, size: 14),
        onPressed: onPressed,
        child: Text(label),
      ),
    );
  }
}

/// Fades and slides [child] in while [shown], and out after.
class PillPresence extends StatelessWidget {
  const PillPresence({
    required this.shown,
    required this.child,
    super.key,
    this.from = 12,
  });

  final bool shown;

  /// How far it slides, down for positive values.
  final double from;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final motion = CoilTheme.motionOf(context);
    return SingleMotionBuilder(
      value: shown ? 1.0 : 0.0,
      motion: shown ? motion.standard : motion.fadeExit,
      child: child,
      builder: (context, t, child) {
        final opacity = t.clamp(0.0, 1.0);
        if (!shown && opacity <= 0.01) return const SizedBox.shrink();
        return IgnorePointer(
          ignoring: !shown,
          child: Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: Offset(0, (1 - t) * from),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
