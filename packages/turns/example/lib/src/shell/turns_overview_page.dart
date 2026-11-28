import 'dart:async';
import 'dart:math' as math;

import 'package:auto_route/auto_route.dart';
import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:turns_example/src/shell/turns_environment.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// The front page: what turns is in one line and one picture, the eight
/// ideas as a path through the two halves of a chat, and the demos.
class TurnsOverviewPage extends StatelessWidget {
  const TurnsOverviewPage({super.key});

  static const _maxContentWidth = 920.0;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final padding = MediaQuery.paddingOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final phone = width < turnsPhoneBreakpoint;
    final gutter = phone ? 16.0 : 28.0;

    return ColoredBox(
      color: colors.background,
      child: CoilScrollArea(
        child: SingleChildScrollView(
          padding: EdgeInsetsDirectional.fromSTEB(
            gutter + padding.left,
            phone ? 24 : 40,
            gutter + padding.right,
            56 + padding.bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxContentWidth),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 720;
                  final hero = _Hero(phone: phone);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (wide)
                        Row(
                          children: [
                            Expanded(child: hero),
                            const SizedBox(width: 32),
                            const SizedBox(
                              width: 340,
                              height: 340,
                              child: TurnsAnatomy(),
                            ),
                          ],
                        )
                      else ...[
                        hero,
                        const SizedBox(height: 24),
                        const SizedBox(height: 300, child: TurnsAnatomy()),
                      ],
                      SizedBox(height: phone ? 40 : 56),
                      const _SectionTitle(
                        title: 'Learn it in eight steps',
                        subtitle: 'Each one is a live demo with its x-ray.',
                      ),
                      const SizedBox(height: 16),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (i, group)
                                in TurnsConceptGroup.values.indexed) ...[
                              if (i > 0) const SizedBox(width: 20),
                              Expanded(child: _ConceptGroup(group: group)),
                            ],
                          ],
                        )
                      else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 24,
                          children: [
                            for (final group in TurnsConceptGroup.values)
                              _ConceptGroup(group: group),
                          ],
                        ),
                      SizedBox(height: phone ? 40 : 56),
                      const _SectionTitle(
                        title: 'See it together',
                        subtitle: 'Real apps, rebuilt on turns.',
                      ),
                      const SizedBox(height: 16),
                      CoilCardGroup(
                        columns: wide ? 2 : 1,
                        children: [
                          for (final demo in turnsDemos)
                            CoilCard(
                              variant: CoilCardVariant.inline,
                              icon: TurnsGlyphIcon(demo.glyph),
                              title: Text(demo.title),
                              description: Text(demo.description),
                              onPressed: () => unawaited(
                                openTurnsRoute(
                                  AutoRouter.of(context),
                                  demo.routeName,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.phone});

  final bool phone;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const TurnsLogo(size: 24),
            const SizedBox(width: 10),
            Text('turns', style: text.title),
            const SizedBox(width: 8),
            const CoilBadge(child: Text('0.1')),
          ],
        ),
        SizedBox(height: phone ? 16 : 24),
        Semantics(
          header: true,
          child: Text('Scroll views built for chat.', style: text.display),
        ),
        const SizedBox(height: 10),
        Text(
          'Pin a prompt, follow its reply as it streams, and open any message '
          'in a long history without building what is above it.',
          style: text.muted.subtitle,
        ),
        const SizedBox(height: 20),
        const CoilInputCopy(
          value: 'flutter pub add turns',
          variant: CoilInputCopyVariant.button,
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(title, style: text.title)),
        const SizedBox(height: 4),
        Text(subtitle, style: text.muted.body),
      ],
    );
  }
}

/// One half of the path: its name, and its concepts as numbered steps.
class _ConceptGroup extends StatelessWidget {
  const _ConceptGroup({required this.group});

  final TurnsConceptGroup group;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          group.label,
          style: text.caption.copyWith(fontWeight: text.emphasis),
        ),
        Text(group.description, style: text.muted.caption),
        const SizedBox(height: 10),
        CoilCardGroup(
          children: [
            for (final concept in turnsConceptsIn(group))
              CoilCard(
                variant: CoilCardVariant.inline,
                icon: _StepNumber(turnsConcepts.indexOf(concept) + 1),
                title: Text(concept.headline ?? concept.title),
                description: Text(concept.description),
                onPressed: () => unawaited(
                  openTurnsRoute(AutoRouter.of(context), concept.routeName),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _StepNumber extends StatelessWidget {
  const _StepNumber(this.number);

  final int number;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    return Text(
      '$number',
      style: text.subtitle.tabular.copyWith(
        color: colors.brandInk,
        fontWeight: text.emphasis,
      ),
    );
  }
}

/// The idea of turns in one picture: a chat whose history runs up out of
/// view, a prompt pinned at the top, its reply streaming in, and the room
/// kept for the rest of it, each labelled.
class TurnsAnatomy extends StatelessWidget {
  const TurnsAnatomy({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.infinite,
        painter: _AnatomyPainter(
          frame: colors.border,
          screen: colors.surfaces[1],
          history: colors.muted,
          prompt: colors.brandFill,
          reply: colors.mutedForeground.withValues(alpha: 0.35),
          room: colors.brandMark,
          ink: colors.foreground,
          label: text.caption.copyWith(fontWeight: text.emphasis),
          note: text.muted.micro,
        ),
      ),
    );
  }
}

class _AnatomyPainter extends CustomPainter {
  const _AnatomyPainter({
    required this.frame,
    required this.screen,
    required this.history,
    required this.prompt,
    required this.reply,
    required this.room,
    required this.ink,
    required this.label,
    required this.note,
  });

  final Color frame;
  final Color screen;
  final Color history;
  final Color prompt;
  final Color reply;
  final Color room;
  final Color ink;
  final TextStyle label;
  final TextStyle note;

  @override
  void paint(Canvas canvas, Size size) {
    // The phone on the left, the labels on the right.
    final phoneWidth = math.min(size.width * 0.5, size.height * 0.58);
    final phone = Rect.fromLTWH(4, 8, phoneWidth, size.height - 16);
    final radius = Radius.circular(phoneWidth * 0.12);
    final screenRect = RRect.fromRectAndRadius(phone, radius);
    canvas
      ..drawRRect(screenRect, Paint()..color = screen)
      ..save()
      ..clipRRect(screenRect);

    final pad = phoneWidth * 0.09;
    final inner = phone.deflate(pad);
    double y(double f) => inner.top + inner.height * f;
    RRect bubble(
      double top,
      double height,
      double widthFactor, {
      bool mine = false,
    }) {
      final w = inner.width * widthFactor;
      final left = mine ? inner.right - w : inner.left;
      return RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, w, height),
        Radius.circular(height / 2.4),
      );
    }

    // History, running up out of view.
    final historyPaint = Paint()..color = history;
    canvas
      ..drawRRect(bubble(y(-0.06), y(0.1) - y(0), 0.62), historyPaint)
      ..drawRRect(
        bubble(y(0.07), y(0.08) - y(0), 0.5, mine: true),
        historyPaint,
      );

    // The prompt, pinned near the top.
    final promptRect = bubble(y(0.2), y(0.1) - y(0), 0.72, mine: true);
    canvas.drawRRect(promptRect, Paint()..color = prompt);

    // The reply, three lines and a half.
    final linePaint = Paint()..color = reply;
    final lineHeight = inner.height * 0.028;
    for (final (i, f) in [1.0, 0.92, 0.97, 0.55].indexed) {
      final top = y(0.37) + i * lineHeight * 2.2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(inner.left, top, inner.width * 0.9 * f, lineHeight),
          Radius.circular(lineHeight / 2),
        ),
        linePaint,
      );
    }
    final caretTop = y(0.37) + 3 * lineHeight * 2.2;
    canvas.drawCircle(
      Offset(
        inner.left + inner.width * 0.9 * 0.55 + lineHeight * 1.4,
        caretTop + lineHeight / 2,
      ),
      lineHeight * 0.7,
      Paint()..color = prompt,
    );

    // The room kept for the rest of the reply.
    final roomTop = caretTop + lineHeight * 2.6;
    final roomRect = Rect.fromLTRB(inner.left, roomTop, inner.right, y(1));
    canvas
      ..save()
      ..clipRect(roomRect);
    final hatch = Paint()
      ..color = room.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    for (var v = roomRect.top - roomRect.width; v < roomRect.bottom; v += 7) {
      canvas.drawLine(
        Offset(roomRect.left, v + roomRect.width),
        Offset(roomRect.right, v),
        hatch,
      );
    }
    canvas
      ..restore()
      ..drawRRect(
        RRect.fromRectAndRadius(roomRect, const Radius.circular(6)),
        Paint()
          ..color = room
          ..style = PaintingStyle.stroke,
      )
      ..restore()
      // A fade at the top: the history goes on.
      ..drawRect(
        Rect.fromLTWH(phone.left, phone.top, phone.width, pad * 2.2),
        Paint()
          ..shader =
              LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [screen, screen.withValues(alpha: 0)],
              ).createShader(
                Rect.fromLTWH(phone.left, phone.top, phone.width, pad * 2.2),
              ),
      )
      ..drawRRect(
        screenRect,
        Paint()
          ..color = frame
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );

    // Labels with leader lines.
    final labelLeft = phone.right + 18;
    final maxWidth = size.width - labelLeft;
    final leader = Paint()
      ..color = frame
      ..strokeWidth = 1;
    void annotate(double atY, double fromX, String title, String detail) {
      final painter = TextPainter(
        text: TextSpan(
          children: [
            TextSpan(text: '$title\n', style: label),
            TextSpan(text: detail, style: note),
          ],
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: math.max(0, maxWidth));
      canvas
        ..drawLine(Offset(fromX, atY), Offset(labelLeft - 6, atY), leader)
        ..drawCircle(Offset(fromX, atY), 2.5, Paint()..color = ink);
      painter.paint(canvas, Offset(labelLeft, atY - painter.height / 2));
    }

    if (maxWidth < 60) return;
    annotate(
      y(0.03),
      inner.left + inner.width * 0.5,
      'History',
      'any length, built lazily',
    );
    annotate(
      promptRect.center.dy,
      promptRect.right - 6,
      'Your prompt',
      'pinned to the top',
    );
    annotate(
      y(0.37) + lineHeight * 3,
      inner.right - inner.width * 0.15,
      'The reply',
      'streams in below',
    );
    annotate(
      (roomRect.top + roomRect.bottom) / 2,
      inner.right - 8,
      'Room for the rest',
      'reserved, shrinks as it grows',
    );
  }

  @override
  bool shouldRepaint(_AnatomyPainter old) =>
      old.frame != frame || old.prompt != prompt || old.ink != ink;
}
