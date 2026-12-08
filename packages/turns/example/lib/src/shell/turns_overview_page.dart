import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:turns_example/src/course/code_block.dart';
import 'package:turns_example/src/shell/overview_chat.dart';
import 'package:turns_example/src/shell/turns_environment.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// The front page: the one idea behind turns beside a small chat built
/// with it, the course in three parts, and the showcases.
class TurnsOverviewPage extends StatelessWidget {
  const TurnsOverviewPage({super.key});

  static const _maxContentWidth = 940.0;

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
            phone ? 24 : 48,
            gutter + padding.right,
            56 + padding.bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxContentWidth),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 760;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (wide)
                        const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _Hero(phone: false)),
                            SizedBox(width: 40),
                            SizedBox(
                              width: 440,
                              height: 500,
                              child: OverviewChat(),
                            ),
                          ],
                        )
                      else ...[
                        _Hero(phone: phone),
                        const SizedBox(height: 28),
                        const SizedBox(height: 480, child: OverviewChat()),
                      ],
                      SizedBox(height: phone ? 44 : 64),
                      const _SectionTitle(
                        title: 'The course',
                        subtitle:
                            'Seven short experiments. Most run the same chat '
                            'in ListView and TurnScrollView side by side and '
                            'measure the difference.',
                      ),
                      const SizedBox(height: 20),
                      for (final (i, group)
                          in TurnsChapterGroup.values.indexed) ...[
                        if (i > 0) const SizedBox(height: 24),
                        _ChapterGroup(group: group, wide: wide),
                      ],
                      SizedBox(height: phone ? 44 : 64),
                      const _SectionTitle(
                        title: 'Showcases',
                        subtitle:
                            'Three full apps putting these pieces together.',
                      ),
                      const SizedBox(height: 16),
                      CoilCardGroup(
                        columns: wide ? 3 : 1,
                        children: [
                          for (final showcase in turnsShowcases)
                            CoilCard(
                              variant: CoilCardVariant.inline,
                              icon: TurnsGlyphIcon(showcase.glyph),
                              title: Text(showcase.title),
                              description: Text(showcase.description),
                              onPressed: () => unawaited(
                                openTurnsRoute(
                                  AutoRouter.of(context),
                                  showcase.routeName,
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
        SizedBox(height: phone ? 18 : 28),
        Semantics(
          header: true,
          child: Text(
            'Chats grow at both ends while you read',
            style: text.display,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Older messages load above while new replies arrive below. '
          "ListView measures from one end, pushing what you're reading when "
          'that end grows. TurnScrollView measures from a message in the '
          'middle instead.',
          style: text.muted.subtitle.copyWith(height: 1.45),
        ),
        const SizedBox(height: 24),
        const SizedBox(
          width: double.infinity,
          child: CodeBlock('flutter pub add turns'),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            CoilButton(
              key: const Key('overview.start'),
              trailing: const Icon(LucideIcons.arrowRight, size: 16),
              onPressed: () => unawaited(
                openTurnsRoute(
                  AutoRouter.of(context),
                  turnsChapters.first.routeName,
                ),
              ),
              child: const Text('Start the course'),
            ),
          ],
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
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Text(subtitle, style: text.muted.body),
        ),
      ],
    );
  }
}

/// One part of the course: its name and what it covers, beside its
/// chapters as numbered steps.
class _ChapterGroup extends StatelessWidget {
  const _ChapterGroup({required this.group, required this.wide});

  final TurnsChapterGroup group;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(group.label, style: text.body.copyWith(fontWeight: text.emphasis)),
        const SizedBox(height: 2),
        Text(group.description, style: text.muted.caption),
      ],
    );
    final cards = CoilCardGroup(
      children: [
        for (final chapter in turnsChaptersIn(group))
          CoilCard(
            variant: CoilCardVariant.inline,
            icon: _StepNumber(turnsChapters.indexOf(chapter) + 1),
            title: Text(chapter.headline ?? chapter.title),
            description: Text(chapter.description),
            onPressed: () => unawaited(
              openTurnsRoute(AutoRouter.of(context), chapter.routeName),
            ),
          ),
      ],
    );
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [label, const SizedBox(height: 10), cards],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 220,
          child: Padding(
            padding: const EdgeInsets.only(top: 12, right: 24),
            child: label,
          ),
        ),
        Expanded(child: cards),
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
