import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:lucide_icons_flutter/lucide_icons_400.dart';
import 'package:turns_example/src/shell/turns_environment.dart';

/// Route names for the turns gallery, prefixed to avoid collisions when
/// mounted inside the aggregate example app.
const turnsShellRouteName = 'turns:shell';
const turnsOverviewRouteName = 'turns:overview';
const turnsBothEndsRouteName = 'turns:chapter-both-ends';
const turnsHoldRouteName = 'turns:chapter-hold';
const turnsJumpRouteName = 'turns:chapter-jump';
const turnsPinRouteName = 'turns:chapter-pin';
const turnsFollowRouteName = 'turns:chapter-follow';
const turnsSectionsRouteName = 'turns:chapter-sections';
const turnsMarkdownRouteName = 'turns:chapter-markdown';
const turnsAssistantRouteName = 'turns:assistant';
const turnsChannelRouteName = 'turns:channel';
const turnsOnboardingRouteName = 'turns:onboarding';

/// A Lucide glyph paired across stroke weights so Coil controls can emphasize
/// icons on hover and selection while remaining tree-shakeable.
@immutable
class TurnsGlyph {
  const TurnsGlyph(this.rest, this.emphasis);

  final IconData rest;
  final IconData emphasis;

  static const home = TurnsGlyph(LucideIcons300.house, LucideIcons400.house);
  static const panelLeft = TurnsGlyph(
    LucideIcons300.panelLeft,
    LucideIcons400.panelLeft,
  );
  static const sparkles = TurnsGlyph(
    LucideIcons300.sparkles,
    LucideIcons400.sparkles,
  );
  static const messagesSquare = TurnsGlyph(
    LucideIcons300.messagesSquare,
    LucideIcons400.messagesSquare,
  );
  static const hash = TurnsGlyph(LucideIcons300.hash, LucideIcons400.hash);
  static const messageCircle = TurnsGlyph(
    LucideIcons300.messageCircle,
    LucideIcons400.messageCircle,
  );
  static const compass = TurnsGlyph(
    LucideIcons300.compass,
    LucideIcons400.compass,
  );
  static const sun = TurnsGlyph(LucideIcons300.sun, LucideIcons400.sun);
  static const moon = TurnsGlyph(LucideIcons300.moon, LucideIcons400.moon);
  static const smartphone = TurnsGlyph(
    LucideIcons300.smartphone,
    LucideIcons400.smartphone,
  );
  static const monitor = TurnsGlyph(
    LucideIcons300.monitor,
    LucideIcons400.monitor,
  );
  static const arrowUpToLine = TurnsGlyph(
    LucideIcons300.arrowUpToLine,
    LucideIcons400.arrowUpToLine,
  );
  static const layers = TurnsGlyph(
    LucideIcons300.layers,
    LucideIcons400.layers,
  );
  static const zap = TurnsGlyph(LucideIcons300.zap, LucideIcons400.zap);
  static const pin = TurnsGlyph(LucideIcons300.pin, LucideIcons400.pin);
  static const textCursor = TurnsGlyph(
    LucideIcons300.textCursorInput,
    LucideIcons400.textCursorInput,
  );
  static const arrowDownToLine = TurnsGlyph(
    LucideIcons300.arrowDownToLine,
    LucideIcons400.arrowDownToLine,
  );
  static const keyboard = TurnsGlyph(
    LucideIcons300.keyboard,
    LucideIcons400.keyboard,
  );
  static const unfoldVertical = TurnsGlyph(
    LucideIcons300.unfoldVertical,
    LucideIcons400.unfoldVertical,
  );
  static const image = TurnsGlyph(LucideIcons300.image, LucideIcons400.image);
  static const locate = TurnsGlyph(
    LucideIcons300.locateFixed,
    LucideIcons400.locateFixed,
  );
  static const copy = TurnsGlyph(LucideIcons300.copy, LucideIcons400.copy);
  static const check = TurnsGlyph(LucideIcons300.check, LucideIcons400.check);
  static const calendarDays = TurnsGlyph(
    LucideIcons300.calendarDays,
    LucideIcons400.calendarDays,
  );
}

/// Renders a [TurnsGlyph] matching the ambient [IconTheme]'s weight.
class TurnsGlyphIcon extends StatelessWidget {
  const TurnsGlyphIcon(
    this.glyph, {
    super.key,
    this.size,
    this.semanticLabel,
  });

  final TurnsGlyph glyph;
  final double? size;
  final String? semanticLabel;

  static const _emphasisFrom = 466.0;

  @override
  Widget build(BuildContext context) {
    final weight = IconTheme.of(context).weight ?? 400;
    return Icon(
      weight >= _emphasisFrom ? glyph.emphasis : glyph.rest,
      size: size,
      semanticLabel: semanticLabel,
    );
  }
}

/// One page of the gallery: a chapter of the course or a showcase app.
@immutable
class TurnsDemoEntry {
  const TurnsDemoEntry({
    required this.routeName,
    required this.path,
    required this.title,
    required this.primitive,
    required this.description,
    required this.glyph,
    this.headline,
    this.setup,
    this.group,
  });

  final String routeName;
  final String path;

  /// The short name, in the sidebar.
  final String title;

  /// The API the page is about, in the top bar.
  final String primitive;

  /// One short line: what it shows, on a card.
  final String description;
  final TurnsGlyph glyph;

  /// A chapter's claim, the heading of its page.
  final String? headline;

  /// What a chapter asks you to do, under its headline.
  final String? setup;

  /// The part of the course a chapter belongs to.
  final TurnsChapterGroup? group;
}

/// The three parts of the course.
enum TurnsChapterGroup {
  anchor('The anchor', 'Where a list measures from, and why it matters.'),
  liveEdge(
    'The live edge',
    'Pin the question for AI chats, or follow the newest message.',
  ),
  content('Inside the list', 'Sticky day headers and streamed markdown.');

  const TurnsChapterGroup(this.label, this.description);

  final String label;
  final String description;
}

/// The course, in reading order: one idea per chapter, shown live.
const turnsChapters = <TurnsDemoEntry>[
  TurnsDemoEntry(
    routeName: turnsBothEndsRouteName,
    path: 'chapters/both-ends',
    title: 'Both ends grow',
    primitive: 'TurnScrollView',
    headline: 'Nothing jumps when either end grows',
    description:
        'Load history above or new messages below without losing your spot.',
    setup:
        'Load an older day above, then add a new message below. Watch which '
        'lists push your outlined message around.',
    glyph: TurnsGlyph.unfoldVertical,
    group: TurnsChapterGroup.anchor,
  ),
  TurnsDemoEntry(
    routeName: turnsHoldRouteName,
    path: 'chapters/hold-your-place',
    title: 'Hold your place',
    primitive: 'holdReadingAt',
    headline: 'Stay put when messages resize',
    description:
        'Photos load and grow around you, while your message stays still.',
    setup:
        'Let the photos finish loading. Watch how far each list shifts your '
        'outlined message.',
    glyph: TurnsGlyph.image,
    group: TurnsChapterGroup.anchor,
  ),
  TurnsDemoEntry(
    routeName: turnsJumpRouteName,
    path: 'chapters/jump-anywhere',
    title: 'Jump anywhere',
    primitive: 'scrollTo',
    headline: 'Jump across 10,000 messages without freezing',
    description: 'Land on message 4,812 of 10,000 by building just one screen.',
    setup:
        'Both lists hold 10,000 messages of varying heights. Jump to 4,812 in '
        'TurnScrollView first, then try ListView and watch the frame time.',
    glyph: TurnsGlyph.locate,
    group: TurnsChapterGroup.anchor,
  ),
  TurnsDemoEntry(
    routeName: turnsPinRouteName,
    path: 'chapters/pin-the-prompt',
    title: 'Pin the prompt',
    primitive: 'pinnedId',
    headline: 'Pin your question while the answer streams',
    description: 'Keep your question at the top while a long reply streams in.',
    setup:
        'Send the question and watch where it goes as the answer streams in. '
        'Try switching to Tall and dragging the two sliders.',
    glyph: TurnsGlyph.pin,
    group: TurnsChapterGroup.liveEdge,
  ),
  TurnsDemoEntry(
    routeName: turnsFollowRouteName,
    path: 'chapters/follow-the-bottom',
    title: 'Follow the bottom',
    primitive: 'followBottom',
    headline: 'Follow new messages until you scroll up',
    description:
        'Track incoming messages at the bottom, and pause when you scroll up.',
    setup:
        'Press Start and watch the chat follow new messages. Scroll up to '
        'read older ones, then head back to the bottom.',
    glyph: TurnsGlyph.arrowDownToLine,
    group: TurnsChapterGroup.liveEdge,
  ),
  TurnsDemoEntry(
    routeName: turnsSectionsRouteName,
    path: 'chapters/sticky-sections',
    title: 'Sticky sections',
    primitive: 'TurnSectionHeader',
    headline: "Sticky headers that know they're floating",
    description:
        'One widget switches from inline divider to floating pill on scroll.',
    setup:
        'Scroll through the week and watch the day headers float at the top. '
        'Toggle Show header state to see their live offsets.',
    glyph: TurnsGlyph.calendarDays,
    group: TurnsChapterGroup.content,
  ),
  TurnsDemoEntry(
    routeName: turnsMarkdownRouteName,
    path: 'chapters/streaming-markdown',
    title: 'Streaming markdown',
    primitive: 'MarkdownSession',
    headline: 'Stream markdown without reparsing the reply',
    description:
        'Freeze finished blocks and close open syntax while tokens stream in.',
    setup:
        'Tap Stream or step token by token. Watch the tinted last block '
        'reparse while finished blocks above stay frozen.',
    glyph: TurnsGlyph.textCursor,
    group: TurnsChapterGroup.content,
  ),
];

/// Whole apps built on turns, after the course.
const turnsShowcases = <TurnsDemoEntry>[
  TurnsDemoEntry(
    routeName: turnsAssistantRouteName,
    path: 'assistant',
    title: 'Assistant',
    primitive: 'TurnScrollView',
    description:
        'An AI chat where you can tune pinning, following, and streaming live.',
    glyph: TurnsGlyph.sparkles,
  ),
  TurnsDemoEntry(
    routeName: turnsChannelRouteName,
    path: 'channel',
    title: 'Channel',
    primitive: 'TurnScrollView.sectioned',
    description:
        'A busy team chat, 6,000 messages deep, where search and quote taps '
        'jump straight there.',
    glyph: TurnsGlyph.hash,
  ),
  TurnsDemoEntry(
    routeName: turnsOnboardingRouteName,
    path: 'onboarding',
    title: 'Onboarding',
    primitive: 'CustomTurnScrollView',
    description:
        'Combine custom slivers with a pinned chat in CustomTurnScrollView.',
    glyph: TurnsGlyph.compass,
  ),
];

/// The chapters in [group], in reading order.
Iterable<TurnsDemoEntry> turnsChaptersIn(TurnsChapterGroup group) =>
    turnsChapters.where((c) => c.group == group);

/// Navigates to [routeName] inside the gallery shell without stacking pages.
Future<void> openTurnsRoute(StackRouter router, String routeName) async {
  final stack = router.stackData;
  if (stack.length == 1 && stack.single.name == routeName) return;
  await router.replaceAll([NamedRoute(routeName)]);
}

/// The turns gallery shell: Coil theme environment, sidebar navigation,
/// top chrome bar with theme/viewport controls, and the active demo.
class TurnsShell extends StatefulWidget {
  const TurnsShell({super.key, this.onHome});

  /// Leads back to the aggregate rivership app when mounted inside it.
  /// Null leaves the sidebar brand header inert.
  final VoidCallback? onHome;

  @override
  State<TurnsShell> createState() => _TurnsShellState();
}

class _TurnsShellState extends State<TurnsShell> {
  Brightness? _brightnessOverride;
  var _mobileFrame = false;

  void _toggleBrightness(Brightness current) {
    setState(() {
      _brightnessOverride = current == Brightness.dark
          ? Brightness.light
          : Brightness.dark;
    });
  }

  void _toggleMobileFrame() {
    setState(() => _mobileFrame = !_mobileFrame);
  }

  @override
  Widget build(BuildContext context) => TurnsEnvironment(
    brightnessOverride: _brightnessOverride,
    child: AutoRouter(
      builder: (context, navigator) => _TurnsNavigation(
        router: AutoRouter.of(context),
        onHome: widget.onHome,
        mobileFrame: _mobileFrame,
        onToggleMobileFrame: _toggleMobileFrame,
        onToggleBrightness: () =>
            _toggleBrightness(CoilTheme.of(context).brightness),
        child: navigator,
      ),
    ),
  );
}

class _TurnsNavigation extends StatefulWidget {
  const _TurnsNavigation({
    required this.router,
    required this.child,
    required this.mobileFrame,
    required this.onToggleMobileFrame,
    required this.onToggleBrightness,
    this.onHome,
  });

  final StackRouter router;
  final Widget child;
  final VoidCallback? onHome;
  final bool mobileFrame;
  final VoidCallback onToggleMobileFrame;
  final VoidCallback onToggleBrightness;

  @override
  State<_TurnsNavigation> createState() => _TurnsNavigationState();
}

class _TurnsNavigationState extends State<_TurnsNavigation> {
  final _sidebar = CoilSidebarController(width: 244);
  final _bodyKey = GlobalKey(debugLabel: 'TurnsShell.body');

  @override
  void dispose() {
    _sidebar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.router,
    builder: (context, _) {
      final current =
          widget.router.stackData.lastOrNull?.name ?? turnsOverviewRouteName;
      return CoilSidebarScaffold(
        controller: _sidebar,
        sidebar: _sidebarFor(context, current),
        body: _bodyFor(context, current),
      );
    },
  );

  Widget _sidebarFor(BuildContext context, String current) => CoilSidebar(
    semanticLabel: 'Turns examples',
    header: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Brand(onHome: widget.onHome),
        const SizedBox(height: 8),
        CoilSidebarMenu(
          items: [
            CoilSidebarItem(
              label: const Text('Overview'),
              leading: const TurnsGlyphIcon(TurnsGlyph.home),
              selected: current == turnsOverviewRouteName,
              onPressed: () => unawaited(
                openTurnsRoute(widget.router, turnsOverviewRouteName),
              ),
            ),
          ],
        ),
      ],
    ),
    children: [
      for (final group in TurnsChapterGroup.values)
        CoilSidebarGroup(
          label: Text(group.label),
          child: CoilSidebarMenu(
            items: [
              for (final concept in turnsChaptersIn(group))
                CoilSidebarItem(
                  label: Text(concept.title),
                  leading: TurnsGlyphIcon(concept.glyph),
                  selected: concept.routeName == current,
                  onPressed: () => unawaited(
                    openTurnsRoute(widget.router, concept.routeName),
                  ),
                ),
            ],
          ),
        ),
      CoilSidebarGroup(
        label: const Text('Showcases'),
        child: CoilSidebarMenu(
          items: [
            for (final demo in turnsShowcases)
              CoilSidebarItem(
                label: Text(demo.title),
                leading: TurnsGlyphIcon(demo.glyph),
                selected: demo.routeName == current,
                onPressed: () =>
                    unawaited(openTurnsRoute(widget.router, demo.routeName)),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _bodyFor(BuildContext context, String current) {
    final demo = [
      ...turnsShowcases,
      ...turnsChapters,
    ].where((d) => d.routeName == current).firstOrNull;
    final title = demo?.title ?? 'Overview';
    final primitive = demo?.primitive;
    final isOverview = current == turnsOverviewRouteName;

    return LayoutBuilder(
      builder: (context, constraints) {
        final canFrame = !isOverview && constraints.maxWidth >= 560;
        final framed = canFrame && widget.mobileFrame;
        final colors = CoilTheme.of(context).colors;
        final body = KeyedSubtree(key: _bodyKey, child: widget.child);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ShellTopBar(
              title: title,
              primitive: constraints.maxWidth >= 520 ? primitive : null,
              showViewportToggle: canFrame,
              mobileFrame: widget.mobileFrame,
              onToggleMobileFrame: widget.onToggleMobileFrame,
              onToggleBrightness: widget.onToggleBrightness,
            ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: framed
                    ? _PhonePreviewFrame(background: colors.fill, child: body)
                    : body,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ShellTopBar extends StatelessWidget {
  const _ShellTopBar({
    required this.title,
    required this.showViewportToggle,
    required this.mobileFrame,
    required this.onToggleMobileFrame,
    required this.onToggleBrightness,
    this.primitive,
  });

  final String title;
  final String? primitive;
  final bool showViewportToggle;
  final bool mobileFrame;
  final VoidCallback onToggleMobileFrame;
  final VoidCallback onToggleBrightness;

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    final colors = theme.colors;
    final text = CoilTheme.textOf(context);
    final padding = MediaQuery.paddingOf(context);
    final dark = theme.brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          8 + padding.left,
          padding.top + 6,
          10 + padding.right,
          6,
        ),
        child: Row(
          children: [
            const CoilSidebarTrigger(
              icon: TurnsGlyphIcon(TurnsGlyph.panelLeft),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.body.copyWith(fontWeight: text.emphasis),
                      ),
                    ),
                  ),
                  if (primitive case final primitive?) ...[
                    const SizedBox(width: 10),
                    CoilBadge(
                      size: CoilSize.compact,
                      child: Text(primitive),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (showViewportToggle) ...[
              CoilTooltip(
                message: Text(
                  mobileFrame ? 'Full width' : 'Phone width (412 px)',
                ),
                child: CoilButton.icon(
                  key: const Key('turns.toggle_viewport'),
                  variant: CoilButtonVariant.ghost,
                  size: CoilSize.compact,
                  selected: mobileFrame,
                  semanticLabel: mobileFrame
                      ? 'Switch to full width'
                      : 'Switch to phone preview width',
                  icon: TurnsGlyphIcon(
                    mobileFrame ? TurnsGlyph.monitor : TurnsGlyph.smartphone,
                  ),
                  onPressed: onToggleMobileFrame,
                ),
              ),
              const SizedBox(width: 4),
            ],
            CoilTooltip(
              message: Text(dark ? 'Light theme' : 'Dark theme'),
              child: CoilButton.icon(
                key: const Key('turns.toggle_brightness'),
                variant: CoilButtonVariant.ghost,
                size: CoilSize.compact,
                semanticLabel: dark
                    ? 'Switch to light theme'
                    : 'Switch to dark theme',
                icon: TurnsGlyphIcon(dark ? TurnsGlyph.sun : TurnsGlyph.moon),
                onPressed: onToggleBrightness,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhonePreviewFrame extends StatelessWidget {
  const _PhonePreviewFrame({required this.background, required this.child});

  final Color background;
  final Widget child;

  static const _phoneWidth = 412.0;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final radius = BorderRadius.circular(CoilTheme.radiiOf(context).container);
    return ColoredBox(
      color: background,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          child: SizedBox(
            width: _phoneWidth,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: ShapeDecoration(
                shape: RoundedSuperellipseBorder(
                  borderRadius: radius,
                  side: BorderSide(color: colors.border),
                ),
              ),
              child: ClipRSuperellipse(
                borderRadius: radius,
                child: CoilAdaptiveScope(tier: CoilTier.touch, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The logo, "turns", and version badge at the top of the sidebar.
///
/// With [onHome], links back to the aggregate rivership overview with Coil's
/// hover, active, and focus states; without it, renders inert.
class _Brand extends StatelessWidget {
  const _Brand({this.onHome});

  final VoidCallback? onHome;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final metrics = CoilTheme.metricsOf(context);
    final colors = CoilTheme.of(context).colors;
    final radius = BorderRadius.circular(CoilTheme.radiiOf(context).item);
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: metrics.controlHeight),
      child: Padding(
        padding: EdgeInsetsDirectional.symmetric(
          horizontal: metrics.itemPaddingX,
        ),
        child: Row(
          children: [
            TurnsLogo(size: metrics.iconSize + 4),
            SizedBox(width: metrics.gap),
            Flexible(
              child: Text(
                'turns',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.title,
              ),
            ),
            const SizedBox(width: 8),
            const CoilBadge(child: Text('0.1')),
          ],
        ),
      ),
    );
    final onHome = this.onHome;
    if (onHome == null) {
      return Semantics(label: 'turns 0.1', excludeSemantics: true, child: row);
    }
    return Semantics(
      button: true,
      label: 'Back to all packages',
      onTap: onHome,
      excludeSemantics: true,
      child: CoilInteraction(
        onPressed: onHome,
        excludeFromSemantics: true,
        child: row,
        builder: (context, states, child) => CoilFocusRing(
          visible: states.contains(WidgetState.focused),
          borderRadius: radius,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: states.contains(WidgetState.pressed)
                  ? colors.pressed
                  : states.contains(WidgetState.hovered)
                  ? colors.hover
                  : null,
              shape: RoundedSuperellipseBorder(borderRadius: radius),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Minimal geometric mark for `turns`: two staggered conversational turn bars.
class TurnsLogo extends StatelessWidget {
  const TurnsLogo({this.size = 20, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _TurnsLogoPainter(
          primary: colors.foreground,
          accent: colors.brand,
        ),
      ),
    );
  }
}

class _TurnsLogoPainter extends CustomPainter {
  const _TurnsLogoPainter({required this.primary, required this.accent});

  final Color primary;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height * 0.28;
    final r = Radius.circular(h * 0.5);
    final topBar = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.24,
        size.height * 0.16,
        size.width * 0.72,
        h,
      ),
      r,
    );
    final bottomBar = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.04,
        size.height * 0.56,
        size.width * 0.72,
        h,
      ),
      r,
    );
    canvas
      ..drawRRect(topBar, Paint()..color = accent)
      ..drawRRect(bottomBar, Paint()..color = primary);
  }

  @override
  bool shouldRepaint(_TurnsLogoPainter old) =>
      old.primary != primary || old.accent != accent;
}
