import 'dart:async';
import 'dart:math' as math;

import 'package:auto_route/auto_route.dart';
import 'package:coil/coil.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:turns_example/src/shell/turns_environment.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// The layout every concept shares, top to bottom:
///
/// 1. where it sits in the path and its claim, in one line each;
/// 2. the one or two things to do, right above the stage;
/// 3. the live stage, with its x-ray beside it;
/// 4. up to three numbers the stage measured;
/// 5. the code that is running, and the next concept.
///
/// Settings that are not the point stay folded away. The headline and the
/// lead come from the concept's entry in [turnsConcepts], so the sidebar,
/// the overview and the page say the same thing.
class ConceptPage extends StatefulWidget {
  const ConceptPage({
    required this.routeName,
    required this.stage,
    super.key,
    this.actions = const [],
    this.settings = const [],
    this.xray,
    this.xrayWidth = 180,
    this.stats = const [],
    this.below,
    this.code,
    this.stageHeight = 460,
  });

  /// This concept's route, to find its entry and the one after it.
  final String routeName;

  /// The buttons that drive the stage: what to try, one or two of them.
  final List<Widget> actions;

  /// Settings that change the setup, folded under "Settings".
  final List<Widget> settings;

  /// The live demo. It fills the stage, edge to edge.
  final Widget stage;

  /// What the stage does, drawn: beside it, slimmer on a phone (see
  /// [ConceptLayout.compactOf]).
  final Widget? xray;

  /// The x-ray's width where there is room for its labels.
  final double xrayWidth;

  /// What the stage measured: up to three [ConceptStat]s.
  final List<Widget> stats;

  /// Anything else under the stats, such as a log.
  final Widget? below;

  /// The code the stage runs. Pages may update it as you interact.
  final ValueListenable<String>? code;

  final double stageHeight;

  static const maxContentWidth = 860.0;

  /// Below this content width the x-ray drops its labels.
  static const compactWidth = 560.0;

  @override
  State<ConceptPage> createState() => _ConceptPageState();
}

class _ConceptPageState extends State<ConceptPage> {
  var _settingsOpen = false;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    final padding = MediaQuery.paddingOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final phone = width < turnsPhoneBreakpoint;
    final gutter = phone ? 16.0 : 28.0;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final index = turnsConcepts.indexWhere(
      (c) => c.routeName == widget.routeName,
    );
    final entry = index >= 0 ? turnsConcepts[index] : null;
    final next = index >= 0 && index + 1 < turnsConcepts.length
        ? turnsConcepts[index + 1]
        : null;

    return ColoredBox(
      color: colors.background,
      child: CoilScrollArea(
        child: SingleChildScrollView(
          padding: EdgeInsetsDirectional.fromSTEB(
            gutter + padding.left,
            phone ? 20 : 32,
            gutter + padding.right,
            48 + padding.bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: ConceptPage.maxContentWidth,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact =
                      constraints.maxWidth < ConceptPage.compactWidth;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (entry != null) ...[
                        _Eyebrow(entry: entry, index: index),
                        const SizedBox(height: 8),
                        Semantics(
                          header: true,
                          child: Text(
                            entry.headline ?? entry.title,
                            style: phone ? text.title : text.display,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(entry.description, style: text.muted.body),
                        SizedBox(height: phone ? 16 : 20),
                      ],
                      if (widget.actions.isNotEmpty ||
                          widget.settings.isNotEmpty) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ...widget.actions,
                            if (widget.settings.isNotEmpty)
                              CoilButton(
                                key: const Key('concept.settings'),
                                variant: CoilButtonVariant.ghost,
                                size: CoilSize.compact,
                                selected: _settingsOpen,
                                leading: const Icon(
                                  LucideIcons.slidersHorizontal,
                                  size: 14,
                                ),
                                onPressed: () => setState(
                                  () => _settingsOpen = !_settingsOpen,
                                ),
                                child: const Text('Settings'),
                              ),
                          ],
                        ),
                        CoilCollapsible(
                          expanded: _settingsOpen,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: _SettingsPanel(children: widget.settings),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      SizedBox(
                        height: widget.stageHeight * math.max(1, textScale),
                        child: ConceptLayout(
                          compact: compact,
                          child: ConceptStage(
                            xray: widget.xray,
                            xrayWidth: compact
                                ? math.min(96, widget.xrayWidth)
                                : widget.xrayWidth,
                            child: widget.stage,
                          ),
                        ),
                      ),
                      if (widget.stats.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        ConceptStats(children: widget.stats),
                      ],
                      if (widget.below case final below?) ...[
                        const SizedBox(height: 12),
                        below,
                      ],
                      if (widget.code case final code?) ...[
                        const SizedBox(height: 20),
                        ValueListenableBuilder(
                          valueListenable: code,
                          builder: (context, code, _) => ConceptCode(code),
                        ),
                      ],
                      if (next != null) ...[
                        const SizedBox(height: 28),
                        _NextConcept(next: next),
                      ],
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

/// "2 of 8 · The live edge", above a concept's headline.
class _Eyebrow extends StatelessWidget {
  const _Eyebrow({required this.entry, required this.index});

  final TurnsDemoEntry entry;
  final int index;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '${index + 1} of ${turnsConcepts.length}',
            style: TextStyle(
              color: colors.brandInk,
              fontWeight: text.emphasis,
            ),
          ),
          if (entry.group case final group?)
            TextSpan(text: '  ·  ${group.label}'),
        ],
      ),
      style: text.muted.caption,
    );
  }
}

class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.surfaces[1],
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(
            CoilTheme.radiiOf(context).container,
          ),
          side: BorderSide(color: colors.border),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Two columns where they fit, one on a phone.
            final columns = constraints.maxWidth >= 520 ? 2 : 1;
            final itemWidth =
                (constraints.maxWidth - (columns - 1) * 20) / columns;
            return Wrap(
              spacing: 20,
              runSpacing: 12,
              children: [
                for (final child in children)
                  SizedBox(width: itemWidth, child: child),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Whether a concept's stage is narrow, so its x-ray drops its labels.
class ConceptLayout extends InheritedWidget {
  const ConceptLayout({
    required this.compact,
    required super.child,
    super.key,
  });

  final bool compact;

  static bool compactOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ConceptLayout>()?.compact ??
      false;

  @override
  bool updateShouldNotify(ConceptLayout oldWidget) =>
      compact != oldWidget.compact;
}

/// The surface a live demo plays on: a hairline card, clipped to its
/// corners, with its x-ray beside it.
class ConceptStage extends StatelessWidget {
  const ConceptStage({
    required this.child,
    super.key,
    this.xray,
    this.xrayWidth = 180,
  });

  final Widget child;
  final Widget? xray;
  final double xrayWidth;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(CoilTheme.radiiOf(context).container);
    final colors = CoilTheme.of(context).colors;
    final xray = this.xray;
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
        child: ColoredBox(
          color: colors.surfaces[1],
          child: xray == null
              ? child
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: child),
                    SizedBox(width: 1, child: ColoredBox(color: colors.border)),
                    SizedBox(
                      width: xrayWidth,
                      child: ColoredBox(color: colors.background, child: xray),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// A small caption on top of an x-ray: what it draws.
class ConceptXRayTitle extends StatelessWidget {
  const ConceptXRayTitle(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    return Text(
      label,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: text.muted.micro.copyWith(fontWeight: text.emphasis),
    );
  }
}

/// A few lines of Dart, rendered as a fenced code block.
class ConceptCode extends StatelessWidget {
  const ConceptCode(this.code, {super.key});

  final String code;

  @override
  Widget build(BuildContext context) => CoilMarkdown('```dart\n$code\n```');
}

/// A labelled number under a stage, such as "Rows built · 23".
class ConceptStat extends StatelessWidget {
  const ConceptStat({
    required this.label,
    required this.value,
    super.key,
    this.tone = ConceptTone.neutral,
  });

  final String label;
  final String value;
  final ConceptTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final ink = switch (tone) {
      ConceptTone.neutral => colors.foreground,
      ConceptTone.good => colors.brandInk,
      ConceptTone.bad => colors.destructive.on,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: text.title.tabular.copyWith(
            color: ink,
            fontWeight: text.emphasis,
          ),
        ),
        Text(label, style: text.muted.caption),
      ],
    );
  }
}

enum ConceptTone { neutral, good, bad }

/// A row of [ConceptStat]s that wraps on narrow screens.
class ConceptStats extends StatelessWidget {
  const ConceptStats({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 28,
    runSpacing: 12,
    children: children,
  );
}

class _NextConcept extends StatelessWidget {
  const _NextConcept({required this.next});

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
