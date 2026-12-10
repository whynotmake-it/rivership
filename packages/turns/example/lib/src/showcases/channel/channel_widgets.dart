import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/showcases/channel/channel_copy.dart';
import 'package:turns_example/src/showcases/channel/channel_data.dart';
import 'package:turns_example/src/showcases/channel/channel_motion.dart';

/// Kite's colors: neutral gray, ink on paper, with no accent. The brand is
/// the foreground, so the only color on screen is the people's.
CoilThemeData kiteTheme(CoilThemeData theme) => theme.copyWith(
  colors: CoilColors.fromSeed(
    brightness: theme.colors.brightness,
    brand: theme.colors.brightness == Brightness.dark
        ? const Color(0xFFF5F5F5)
        : const Color(0xFF171717),
  ),
  shape: CoilShape.rounded,
  plasticity: CoilPlasticity.subtle,
);

/// Whether the channel lays out for a phone.
bool isCompact(BuildContext context) => MediaQuery.sizeOf(context).width < 600;

/// The colors of [person]: a quiet tint to sit on, and an ink to write in.
({Color fill, Color ink}) personColors(BuildContext context, Teammate person) {
  final dark = CoilTheme.of(context).brightness == Brightness.dark;
  return (
    fill: HSLColor.fromAHSL(
      1,
      person.hue,
      dark ? 0.2 : 0.42,
      dark ? 0.24 : 0.9,
    ).toColor(),
    ink: HSLColor.fromAHSL(
      1,
      person.hue,
      dark ? 0.5 : 0.38,
      dark ? 0.8 : 0.34,
    ).toColor(),
  );
}

/// The light on the message a flight landed on: a gray a step stronger
/// than a hover, so it stays in the palette.
Color landedLight(BuildContext context) =>
    CoilTheme.of(context).colors.fillStrong;

class Avatar extends StatelessWidget {
  const Avatar({required this.person, required this.size, super.key});

  final Teammate person;
  final double size;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    final tint = personColors(context, person);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: tint.fill,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(size * 0.3),
            side: BorderSide(color: colors.borderFaint),
          ),
        ),
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child: Text(
              person.initials,
              style: text.micro.copyWith(
                fontSize: size * 0.36,
                height: 1,
                letterSpacing: 0.2,
                color: tint.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A day's header: a hairline with the day's label in the list, and the
/// label alone, raised, while it sticks to the top.
///
/// It reads its role from [TurnSectionHeader] in its context, so the same
/// widget serves as the inline header, the sticky copy and the stuck one
/// (the inline header while its sticky copy stands in for it: the line
/// stays, the label's gap waits for it to slot back).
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
        color: colors.borderFaint,
        child: const SizedBox(height: 1),
      ),
    );
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: sticky
            ? Center(child: pill)
            : Row(
                children: [
                  line,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Visibility.maintain(visible: !stuck, child: pill),
                  ),
                  line,
                ],
              ),
      ),
    );
  }
}

/// The day's label. The sticky copy has no shadow: an opaque fill and a
/// hairline keep it apart from what scrolls under it. As its day scrolls
/// past the top its fill turns to the raised surface; at rest it matches
/// the inline label exactly, so it slots back in unseen.
class _DayPill extends StatelessWidget {
  const _DayPill({required this.label, required this.floats});

  final String label;
  final bool floats;

  /// How far past the top the day scrolls for the label to fully lift.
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
        color: Color.lerp(colors.surface(1), colors.surface(2), lift),
        shape: StadiumBorder(
          side: BorderSide(
            color: Color.lerp(colors.border, colors.borderFaint, lift)!,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 3, 12, 4),
        child: Text(
          label,
          style: text.micro.copyWith(
            fontWeight: FontWeight.w600,
            color: colors.mutedForeground,
            letterSpacing: 0.1,
          ),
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

/// One message: avatar, name and time unless it continues the one before,
/// what it replies to, its text, a link preview, and reactions. Hovered, it
/// offers its actions.
class MessageRow extends StatefulWidget {
  const MessageRow({
    required this.message,
    required this.continues,
    required this.quoted,
    required this.highlighted,
    required this.onQuoteTap,
    required this.onReact,
    super.key,
    this.term,
    this.linked = false,
    this.unreadDivider = false,
    this.fresh = false,
  });

  final TeamMessage message;

  /// Same author, minutes after the message before: no avatar or name.
  final bool continues;

  /// The message this one replies to.
  final TeamMessage? quoted;

  /// Lit up after a flight lands on it.
  final bool highlighted;

  final VoidCallback onQuoteTap;
  final ValueChanged<int> onReact;

  /// A word being searched for, marked wherever it appears in the text.
  final String? term;

  /// The message the channel was opened at, from a link.
  final bool linked;

  /// Whether the "New" line goes above it.
  final bool unreadDivider;

  /// Whether it just came in, so it rises into place.
  final bool fresh;

  @override
  State<MessageRow> createState() => _MessageRowState();
}

class _MessageRowState extends State<MessageRow> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final compact = isCompact(context);
    final message = widget.message;
    final continues = widget.continues;
    final person = message.author;
    final quoted = widget.quoted;
    final avatar = compact ? 32.0 : 36.0;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!continues)
          Padding(
            padding: const EdgeInsets.only(bottom: 1),
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  person.name,
                  style: text.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(message.time, style: text.muted.micro.tabular),
                if (widget.linked)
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
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: _Quote(
                key: ValueKey('channel.quote.${message.id}'),
                quoted: quoted,
                onTap: widget.onQuoteTap,
              ),
            ),
          ),
        _MessageText(text: message.text, term: widget.term),
        if (message.unfurl)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: _Unfurl(),
          ),
        if (message.reactions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final (i, reaction) in message.reactions.indexed)
                  _ReactionChip(
                    reaction: reaction,
                    onTap: () => widget.onReact(i),
                  ),
              ],
            ),
          ),
      ],
    );

    final row = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Glow(
        on: widget.highlighted,
        color: landedLight(context),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: _hovered ? colors.hover : const Color(0x00000000),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 12 : 20,
                continues ? 2 : 10,
                compact ? 12 : 24,
                3,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: avatar,
                    child: continues
                        ? Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Visibility.maintain(
                              visible: _hovered,
                              child: Text(
                                message.time,
                                textAlign: TextAlign.right,
                                style: text.muted.micro.tabular.copyWith(
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Avatar(person: person, size: avatar),
                          ),
                  ),
                  SizedBox(width: compact ? 10 : 12),
                  Expanded(child: body),
                ],
              ),
            ),
            if (_hovered)
              const Positioned(top: -14, right: 20, child: _RowActions()),
          ],
        ),
      ),
    );

    return Stagger(
      shown: true,
      enter: widget.fresh,
      offset: const Offset(0, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.unreadDivider) const UnreadDivider(),
          row,
        ],
      ),
    );
  }
}

/// A message's text, with each case-insensitive [term] marked and
/// [turnsLink] set as a link.
class _MessageText extends StatelessWidget {
  const _MessageText({required this.text, required this.term});

  final String text;
  final String? term;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final dark = CoilTheme.of(context).brightness == Brightness.dark;
    final style = CoilTheme.textOf(context).body.copyWith(height: 1.45);

    // Where each style starts and ends, then one span per stretch between.
    final marks = <(int, int)>[];
    if (term case final term? when term.isNotEmpty) {
      final lower = text.toLowerCase();
      final needle = term.toLowerCase();
      for (
        var at = lower.indexOf(needle);
        at >= 0;
        at = lower.indexOf(needle, at + needle.length)
      ) {
        marks.add((at, at + needle.length));
      }
    }
    final linkAt = text.indexOf(turnsLink);
    final link = linkAt < 0 ? null : (linkAt, linkAt + turnsLink.length);
    if (marks.isEmpty && link == null) return Text(text, style: style);

    final cuts = {
      0,
      text.length,
      for (final (start, end) in marks) ...[start, end],
      if (link case (final start, final end)) ...[start, end],
    }.toList()..sort();
    final markColor = dark ? const Color(0xFF7A5A12) : const Color(0xFFFDE68A);
    bool inside((int, int)? range, int at) =>
        range != null && range.$1 <= at && at < range.$2;
    return Text.rich(
      TextSpan(
        children: [
          for (var i = 0; i + 1 < cuts.length; i++)
            TextSpan(
              text: text.substring(cuts[i], cuts[i + 1]),
              style: TextStyle(
                backgroundColor: marks.any((m) => inside(m, cuts[i]))
                    ? markColor
                    : null,
                color: inside(link, cuts[i]) ? colors.foreground : null,
                decoration: inside(link, cuts[i])
                    ? TextDecoration.underline
                    : null,
                decorationColor: colors.mutedForeground,
              ),
            ),
        ],
      ),
      style: style,
    );
  }
}

/// The preview under a message that sends [turnsLink].
class _Unfurl extends StatelessWidget {
  const _Unfurl();

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: colors.fill,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colors.borderFaint),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            spacing: 12,
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: colors.foreground,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: SizedBox.square(
                  dimension: 44,
                  child: Center(
                    child: Text(
                      't',
                      style: text.title.copyWith(
                        color: colors.background,
                        fontWeight: FontWeight.w700,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text('pub.dev', style: text.muted.micro),
                    Text(
                      'turns',
                      style: text.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'The hard parts of chat, already done.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.muted.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// React, reply, share, more: what a hovered message offers.
class _RowActions extends StatelessWidget {
  const _RowActions();

  @override
  Widget build(BuildContext context) => CoilSurface(
    offset: 1,
    shadowLevel: 2,
    borderRadius: BorderRadius.circular(9),
    child: Padding(
      padding: const EdgeInsets.all(2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (icon, label) in const [
            (LucideIcons.smilePlus, 'React'),
            (LucideIcons.reply, 'Reply'),
            (LucideIcons.forward, 'Share'),
            (LucideIcons.ellipsisVertical, 'More'),
          ])
            CoilButton.icon(
              size: CoilSize.compact,
              variant: CoilButtonVariant.ghost,
              onPressed: () {},
              semanticLabel: label,
              icon: Icon(icon),
            ),
        ],
      ),
    ),
  );
}

/// A reaction and its count; tapping it adds or takes back yours.
class _ReactionChip extends StatelessWidget {
  const _ReactionChip({required this.reaction, required this.onTap});

  final Reaction reaction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final mine = reaction.mine;
    return Semantics(
      button: true,
      toggled: mine,
      label: '${reaction.kind.label}, ${reaction.count}',
      child: CoilInteraction(
        onPressed: onTap,
        excludeFromSemantics: true,
        builder: (context, states, child) => DecoratedBox(
          decoration: ShapeDecoration(
            color: mine || states.contains(WidgetState.hovered)
                ? colors.fillStrong
                : colors.fill,
            shape: StadiumBorder(
              side: BorderSide(
                color: mine ? colors.mutedForeground : colors.borderFaint,
              ),
            ),
          ),
          child: child,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(7, 2, 9, 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              SizedBox(
                height: 17,
                child: Icon(
                  reaction.kind.icon,
                  size: 13,
                  color: mine ? colors.foreground : colors.mutedForeground,
                ),
              ),
              Text(
                '${reaction.count}',
                style: text.micro.tabular.copyWith(
                  fontWeight: FontWeight.w600,
                  color: mine ? colors.foreground : colors.mutedForeground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a message replies to; tapping it flies to the original.
class _Quote extends StatelessWidget {
  const _Quote({required this.quoted, required this.onTap, super.key});

  final TeamMessage quoted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final tint = personColors(context, quoted.author);
    return Semantics(
      button: true,
      label: 'Reply to ${quoted.author.name}. Show the original.',
      child: CoilInteraction(
        onPressed: onTap,
        excludeFromSemantics: true,
        builder: (context, states, child) => DecoratedBox(
          decoration: ShapeDecoration(
            color: states.contains(WidgetState.pressed)
                ? colors.pressed
                : states.contains(WidgetState.hovered)
                ? colors.fillStrong
                : colors.fill,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: colors.borderFaint),
            ),
          ),
          child: child,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 12, 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Avatar(person: quoted.author, size: 18),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 1,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: quoted.author.name,
                            style: TextStyle(
                              color: tint.ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          TextSpan(
                            text: '  ${dayLabel(quoted.day)} at ${quoted.time}',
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
                      style: text.caption.copyWith(
                        color: colors.foreground.withValues(alpha: 0.82),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  LucideIcons.cornerRightUp,
                  size: 14,
                  color: colors.mutedForeground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A round button that floats over the channel on a raised surface, and
/// fades and lifts away while it isn't [shown].
class FloatingButton extends StatelessWidget {
  const FloatingButton({
    required this.shown,
    required this.icon,
    required this.label,
    required this.semanticLabel,
    required this.onPressed,
    super.key,
  });

  final bool shown;
  final IconData icon;
  final String label;
  final String semanticLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final motion = CoilTheme.motionOf(context);
    return IgnorePointer(
      ignoring: !shown,
      child: ExcludeSemantics(
        excluding: !shown,
        child: SingleMotionBuilder(
          value: shown ? 1 : 0,
          motion: shown ? motion.quick : motion.quickExit,
          builder: (context, t, child) => Opacity(
            opacity: t.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, 6 * (1 - t)),
              child: Transform.scale(scale: 0.92 + 0.08 * t, child: child),
            ),
          ),
          child: CoilSurface(
            offset: 2,
            shadowLevel: 3,
            borderRadius: BorderRadius.circular(999),
            child: CoilButton(
              size: CoilSize.compact,
              style: const CoilButtonStyle(radius: 999),
              semanticLabel: semanticLabel,
              leading: Icon(icon),
              onPressed: onPressed,
              child: Text(label),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Maya is typing", or who else is, with three dots that rise and fall in
/// turn.
class TypingLine extends StatefulWidget {
  const TypingLine({required this.people, super.key});

  final List<Teammate> people;

  @override
  State<TypingLine> createState() => _TypingLineState();
}

class _TypingLineState extends State<TypingLine> {
  /// What it last said, kept while it fades out.
  var _said = const <Teammate>[];

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final typing = widget.people.isNotEmpty;
    if (typing) _said = widget.people;
    final names = [for (final p in _said) p.firstName];
    final strong = TextStyle(
      fontWeight: text.emphasis,
      color: colors.foreground,
    );
    final spans = switch (names.length) {
      0 => const <InlineSpan>[],
      1 => [
        TextSpan(text: names[0], style: strong),
        const TextSpan(text: ' is typing…'),
      ],
      2 => [
        TextSpan(text: names[0], style: strong),
        const TextSpan(text: ' and '),
        TextSpan(text: names[1], style: strong),
        const TextSpan(text: ' are typing…'),
      ],
      _ => [
        TextSpan(text: 'Several people', style: strong),
        const TextSpan(text: ' are typing…'),
      ],
    };
    return SingleMotionBuilder(
      value: typing ? 1 : 0,
      motion: CoilTheme.motionOf(context).standard,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 4 * (1 - t)),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            CoilPulse(
              active: typing,
              halfPeriod: const Duration(milliseconds: 520),
              builder: (context, t) => Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 3,
                children: [
                  for (var i = 0; i < 3; i++)
                    Opacity(
                      opacity:
                          0.3 +
                          0.7 *
                              (1 - ((t * 1.6 - i * 0.3) - 0.5).abs() * 2).clamp(
                                0.0,
                                1.0,
                              ),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: colors.mutedForeground,
                          shape: const CircleBorder(),
                        ),
                        child: const SizedBox.square(dimension: 4),
                      ),
                    ),
                ],
              ),
            ),
            Flexible(
              child: Text.rich(
                TextSpan(children: spans),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.micro.copyWith(color: colors.mutedForeground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kite's sidebar: the workspace, search, the channels with #launch-day's
/// unread count, and who is around.
class ChannelSidebar extends StatelessWidget {
  const ChannelSidebar({
    required this.channel,
    required this.unread,
    required this.onOpen,
    required this.onSearch,
    super.key,
  });

  /// The open channel's index in [TeamChannel.channels].
  final int channel;

  /// Messages that came into #launch-day while another channel was open.
  final int unread;

  final ValueChanged<int> onOpen;
  final VoidCallback onSearch;

  static const width = 252.0;

  /// Who is around: a dot for here, a ring for away.
  static bool _here(Teammate person) => person.index.isEven;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final apple = switch (defaultTargetPlatform) {
      TargetPlatform.macOS || TargetPlatform.iOS => true,
      _ => false,
    };
    return CoilSidebar(
      semanticLabel: 'Workspace',
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 10),
            child: Row(
              spacing: 10,
              children: [
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colors.foreground,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                  child: SizedBox.square(
                    dimension: 24,
                    child: Center(
                      child: Text(
                        'K',
                        style: text.caption.copyWith(
                          color: colors.background,
                          fontWeight: FontWeight.w700,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Kite',
                    style: text.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                Icon(
                  LucideIcons.squarePen,
                  size: 16,
                  color: colors.mutedForeground,
                ),
              ],
            ),
          ),
          CoilSidebarMenu(
            items: [
              CoilSidebarItem(
                label: const Text('Search'),
                leading: const Icon(LucideIcons.search),
                trailing: CoilKbd(apple ? '⌘K' : 'Ctrl K'),
                onPressed: onSearch,
              ),
              CoilSidebarItem(
                label: const Text('Activity'),
                leading: const Icon(LucideIcons.bell),
                onPressed: () {},
              ),
            ],
          ),
        ],
      ),
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
        child: Row(
          spacing: 10,
          children: [
            const Avatar(person: Teammate.you, size: 28),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'You',
                    style: text.caption.copyWith(fontWeight: text.emphasis),
                  ),
                  Text('Shipping today', style: text.muted.micro),
                ],
              ),
            ),
            Icon(
              LucideIcons.settings2,
              size: 16,
              color: colors.mutedForeground,
            ),
          ],
        ),
      ),
      children: [
        CoilSidebarGroup(
          label: const Text('Channels'),
          child: CoilSidebarMenu(
            items: [
              for (final (i, c) in TeamChannel.channels.indexed)
                CoilSidebarItem(
                  label: Text(c.copy.name),
                  leading: const Icon(LucideIcons.hash),
                  selected: i == channel,
                  onPressed: () => onOpen(i),
                  trailing: i == 0 && unread > 0
                      ? CoilBadge(child: Text('$unread'))
                      : null,
                ),
            ],
          ),
        ),
        CoilSidebarGroup(
          label: const Text('Direct messages'),
          child: CoilSidebarMenu(
            items: [
              for (final person in Teammate.values)
                if (person != Teammate.you)
                  CoilSidebarItem(
                    label: Text(person.name),
                    leading: CoilSidebarDot(
                      _here(person)
                          ? CoilSidebarDotStyle.filled
                          : CoilSidebarDotStyle.ring,
                    ),
                    onPressed: () {},
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The message field: a pill of a field in a card that floats over the
/// channel, an attach button at its start and the send button at its end.
/// Enter sends.
class ChannelComposer extends StatelessWidget {
  const ChannelComposer({
    required this.controller,
    required this.focusNode,
    required this.placeholder,
    required this.onSend,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String placeholder;
  final ValueChanged<String> onSend;

  /// Between the card's edge and the field's.
  static const _cardPadding = 4.0;

  /// Between the field's edge and its buttons.
  static const _inset = 4.0;

  void _send() {
    final text = controller.text.trim();
    if (text.isNotEmpty) onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    final colors = theme.colors;
    final metrics = CoilTheme.metricsOf(context, size: CoilSize.compact);
    final look = CoilInputStyle.fallback(
      theme,
      CoilTheme.metricsOf(context),
    ).merge(CoilTheme.styleOf<CoilInputStyle>(context));
    final style = look.textStyle ?? const TextStyle();
    final line = MediaQuery.textScalerOf(
      context,
    ).scale((style.fontSize ?? 15) * (style.height ?? 1.3));
    final box = math.max(metrics.controlHeight, line + 8);
    final cardRadius = _inset + box / 2 + _cardPadding;
    final pillRadius = CoilShape.nested(cardRadius, _cardPadding);

    return CoilSurface(
      offset: 1,
      shadowLevel: 3,
      color: Color.alphaBlend(colors.fill, colors.background),
      borderRadius: BorderRadius.circular(cardRadius),
      child: Padding(
        padding: const EdgeInsets.all(_cardPadding),
        child: _FieldChrome(
          focusNode: focusNode,
          radius: pillRadius,
          fill: colors.surface(5),
          child: Padding(
            padding: const EdgeInsets.all(_inset),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _Slot(
                  box: box,
                  child: CoilButton.icon(
                    size: CoilSize.compact,
                    variant: CoilButtonVariant.secondary,
                    style: const CoilButtonStyle(radius: 999),
                    onPressed: () {},
                    semanticLabel: 'Attach',
                    icon: const Icon(LucideIcons.plus),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      8,
                      (box - line) / 2,
                      8,
                      (box - line) / 2,
                    ),
                    child: CoilTextFieldCore(
                      controller: controller,
                      focusNode: focusNode,
                      placeholder: Text(
                        placeholder,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      placeholderColor: look.placeholder,
                      style: style,
                      strutStyle: StrutStyle.fromTextStyle(
                        style,
                        forceStrutHeight: true,
                      ),
                      cursorColor: look.cursorColor,
                      cursorWidth: look.cursorWidth ?? 2,
                      selectionColor: look.selectionColor,
                      keyboardAppearance: theme.brightness,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 1,
                      maxLines: 6,
                      shortcuts: {
                        const SingleActivator(LogicalKeyboardKey.enter):
                            VoidCallbackIntent(_send),
                        const SingleActivator(LogicalKeyboardKey.numpadEnter):
                            VoidCallbackIntent(_send),
                      },
                    ),
                  ),
                ),
                _Slot(
                  box: box,
                  child: ListenableBuilder(
                    listenable: controller,
                    builder: (context, _) => CoilPlasticityScope(
                      elevated: false,
                      child: CoilButton.icon(
                        size: CoilSize.compact,
                        variant: CoilButtonVariant.brand,
                        style: const CoilButtonStyle(radius: 999),
                        onPressed: controller.text.trim().isEmpty
                            ? null
                            : _send,
                        semanticLabel: 'Send',
                        icon: const Icon(LucideIcons.arrowUp),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({required this.box, required this.child});

  final double box;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: box,
    child: Center(child: child),
  );
}

final _borderTrack = Track<Color>(
  .colorRgb,
  debugLabel: 'ChannelComposer.border',
);
final _fillTrack = Track<Color>(.colorRgb, debugLabel: 'ChannelComposer.fill');

/// The field's fill and edge, which light up on hover and focus.
class _FieldChrome extends StatefulWidget {
  const _FieldChrome({
    required this.focusNode,
    required this.radius,
    required this.fill,
    required this.child,
  });

  final FocusNode focusNode;
  final double radius;
  final Color fill;
  final Widget child;

  @override
  State<_FieldChrome> createState() => _FieldChromeState();
}

class _FieldChromeState extends State<_FieldChrome> {
  final _states = WidgetStatesController();

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    final colors = theme.colors;
    final look = CoilInputStyle.fallback(
      theme,
      CoilTheme.metricsOf(context),
    ).merge(CoilTheme.styleOf<CoilInputStyle>(context));
    final fade = CoilTheme.motionOf(context).fade;
    ShapeBorder shape(BorderSide side) => RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(widget.radius),
      side: side,
    );
    return CoilInteractionDetector(
      states: _states,
      focusNode: widget.focusNode,
      onTap: widget.focusNode.requestFocus,
      trackPress: false,
      excludeFromSemantics: true,
      child: ListenableBuilder(
        listenable: _states,
        builder: (context, child) {
          final states = _states.value;
          final focused = states.contains(WidgetState.focused);
          final hovered = states.contains(WidgetState.hovered);
          final border =
              look.border?.resolve({
                if (focused) WidgetState.focused,
                if (hovered) WidgetState.hovered,
              }) ??
              colors.border;
          final fill = hovered
              ? Color.alphaBlend(colors.hover, widget.fill)
              : widget.fill;
          return TrackBuilder(
            initialValues: [
              _borderTrack.value(border),
              _fillTrack.value(fill),
            ],
            animations: [
              _borderTrack([.to(border, motion: fade)]),
              _fillTrack([.to(fill, motion: fade)]),
            ],
            builder: (context, value, child) => DecoratedBox(
              decoration: CoilRelief.decorate(
                ShapeDecoration(
                  color: value(_fillTrack),
                  shape: shape(BorderSide.none),
                ),
                CoilTheme.reliefOf(
                  context,
                  CoilReliefRole.field,
                  hover: hovered ? 1 : 0,
                ),
              ),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: shape(BorderSide(color: value(_borderTrack))),
                ),
                position: DecorationPosition.foreground,
                child: child,
              ),
            ),
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}
