import 'dart:async';
import 'dart:math' as math;

import 'package:auto_route/auto_route.dart';
import 'package:coil/coil.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:turns_example/src/course/code_block.dart';
import 'package:turns_example/src/shell/turns_environment.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// The layout every chapter shares, as an experiment, top to bottom:
///
/// 1. its claim, and what to do;
/// 2. the buttons that do it;
/// 3. the live stage, usually the same chat in a `ListView` and a
///    `TurnScrollView` side by side;
/// 4. what happened, measured on the stage;
/// 5. why, as a diagram and a short paragraph;
/// 6. the code, and the next chapter.
///
/// The headline and the setup come from the chapter's entry in
/// [turnsChapters], so the sidebar, the overview and the page agree.
class ChapterPage extends StatelessWidget {
  const ChapterPage({
    required this.routeName,
    required this.stage,
    super.key,
    this.actions = const [],
    this.result,
    this.why,
    this.code,
    this.stageHeight = 480,
  });

  /// This chapter's route, to find its entry and the one after it.
  final String routeName;

  /// What to press: one or two buttons, and a reset.
  final List<Widget> actions;

  /// The live demo. It fills the stage, edge to edge.
  final Widget stage;

  /// What happened, measured, under the stage.
  final Widget? result;

  /// Why it happened.
  final ChapterWhy? why;

  /// The code that matters. Pages may update it as you interact.
  final ValueListenable<String>? code;

  /// The stage's height where there is room. Shorter screens get a
  /// shorter stage, never under [minStageHeight].
  final double stageHeight;

  static const maxContentWidth = 880.0;
  static const minStageHeight = 340.0;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    final padding = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    final phone = size.width < turnsPhoneBreakpoint;
    final gutter = phone ? 16.0 : 28.0;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final index = turnsChapters.indexWhere((c) => c.routeName == routeName);
    final entry = index >= 0 ? turnsChapters[index] : null;
    final next = index >= 0 && index + 1 < turnsChapters.length
        ? turnsChapters[index + 1]
        : turnsShowcases.first;
    final height =
        math.max(
          minStageHeight,
          math.min(stageHeight, size.height * (phone ? 0.62 : 0.7)),
        ) *
        math.max(1, textScale);

    return ColoredBox(
      color: colors.background,
      child: CoilScrollArea(
        child: SingleChildScrollView(
          padding: EdgeInsetsDirectional.fromSTEB(
            gutter + padding.left,
            phone ? 16 : 36,
            gutter + padding.right,
            48 + padding.bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: ChapterPage.maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (entry != null) ...[
                    Semantics(
                      header: true,
                      child: Text(
                        entry.headline ?? entry.title,
                        style: phone ? text.title : text.display,
                      ),
                    ),
                    if (entry.setup case final setup?) ...[
                      SizedBox(height: phone ? 6 : 10),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: Text(setup, style: text.muted.body),
                      ),
                    ],
                    SizedBox(height: phone ? 12 : 20),
                  ],
                  if (actions.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: actions,
                    ),
                    const SizedBox(height: 12),
                  ],
                  SizedBox(
                    height: height,
                    child: ChapterStage(child: stage),
                  ),
                  if (result case final result?) ...[
                    const SizedBox(height: 14),
                    result,
                  ],
                  if (why case final why?) ...[
                    SizedBox(height: phone ? 32 : 44),
                    why,
                  ],
                  if (code case final code?) ...[
                    const SizedBox(height: 24),
                    ValueListenableBuilder(
                      valueListenable: code,
                      builder: (context, code, _) => ChapterCode(code),
                    ),
                  ],
                  const SizedBox(height: 32),
                  _Next(next: next),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The surface a live demo plays on: a hairline card, clipped to its
/// corners.
class ChapterStage extends StatelessWidget {
  const ChapterStage({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(CoilTheme.radiiOf(context).container);
    final colors = CoilTheme.of(context).colors;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.border),
        ),
      ),
      child: ClipRSuperellipse(
        borderRadius: radius,
        child: ColoredBox(color: colors.surfaces[1], child: child),
      ),
    );
  }
}

/// Why a chapter's experiment came out the way it did: a [diagram] and a
/// few short paragraphs of [text], side by side where there is room.
class ChapterWhy extends StatelessWidget {
  const ChapterWhy({
    required this.text,
    super.key,
    this.title = 'Why',
    this.diagram,
    this.diagramHeight = 240,
  });

  final String title;

  /// Short paragraphs, separated by blank lines (`\n\n`).
  final String text;
  final Widget? diagram;
  final double diagramHeight;

  @override
  Widget build(BuildContext context) {
    final styles = CoilTheme.textOf(context);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        for (final paragraph in text.split('\n\n'))
          Text(paragraph, style: styles.body.copyWith(height: 1.5)),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 680;
        final diagram = this.diagram;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(header: true, child: Text(title, style: styles.title)),
            const SizedBox(height: 14),
            if (diagram == null)
              body
            else if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 340,
                    height: diagramHeight,
                    child: ExcludeSemantics(child: diagram),
                  ),
                  const SizedBox(width: 32),
                  Expanded(child: body),
                ],
              )
            else ...[
              SizedBox(
                height: diagramHeight,
                child: ExcludeSemantics(child: diagram),
              ),
              const SizedBox(height: 16),
              body,
            ],
          ],
        );
      },
    );
  }
}

/// A few lines of Dart, rendered as a fenced code block.
class ChapterCode extends StatelessWidget {
  const ChapterCode(this.code, {super.key});

  final String code;

  @override
  Widget build(BuildContext context) => CodeBlock(code);
}

/// A sentence or two under the stage that says what the experiment found,
/// once it has run.
class ChapterResult extends StatelessWidget {
  const ChapterResult({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    return DefaultTextStyle.merge(
      style: text.body,
      child: CoilSizeSwitcher(child: child),
    );
  }
}

class _Next extends StatelessWidget {
  const _Next({required this.next});

  final TurnsDemoEntry next;

  @override
  Widget build(BuildContext context) => CoilCard(
    variant: CoilCardVariant.inline,
    semanticLabel: 'Next: ${next.title}',
    icon: TurnsGlyphIcon(next.glyph),
    title: Text('Next: ${next.headline ?? next.title}'),
    description: Text(next.description),
    onPressed: () =>
        unawaited(openTurnsRoute(AutoRouter.of(context), next.routeName)),
  );
}
