import 'package:auto_route/auto_route.dart';
import 'package:coil/coil.dart';
import 'package:coil_example/src/shell/catalog_shell.dart';
import 'package:coil_example/src/shell/navigation.dart';
import 'package:coil_example/src/shell/preview_settings.dart';
import 'package:coil_example/src/widgets/icons.dart';
import 'package:coil_example/src/widgets/reference.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// Layout values from DESIGN.md §4.3 that the catalog's pages use.
abstract final class CatalogLayout {
  /// The widest a page's content gets; wider windows center it.
  static const maxContentWidth = 760.0;

  /// Page gutter: 16 on a touch phone, 24 everywhere else.
  static double gutterOf(BuildContext context) =>
      CoilTheme.tierOf(context) == CoilTier.touch &&
          MediaQuery.sizeOf(context).width < 600
      ? 16
      : 24;

  /// Section → section: 24 pointer, 32 touch.
  static double sectionGapOf(BuildContext context) =>
      CoilTheme.tierOf(context) == CoilTier.touch ? 32 : 24;
}

/// A catalog page: a header with the sidebar and settings buttons, then a
/// centered, scrolling column: the [summary], the [hero], its [usage], the
/// sections in [children] and the [notes].
class CatalogPage extends StatelessWidget {
  const CatalogPage({
    required this.title,
    required this.children,
    super.key,
    this.summary,
    this.hero,
    this.usage,
    this.notes = const [],
  });

  final String title;

  /// One or two sentences under the header.
  final String? summary;

  /// The component at its best, in a realistic context, on a
  /// [HeroStage].
  final Widget? hero;

  /// The few lines of code behind the hero.
  final String? usage;

  /// The variants, sizes, states and options, usually [DemoSection]s.
  final List<Widget> children;

  /// What's worth knowing about its behavior: keyboard, touch versus
  /// pointer, motion, accessibility.
  final List<CatalogNote> notes;

  @override
  Widget build(BuildContext context) {
    final gutter = CatalogLayout.gutterOf(context);
    final sectionGap = CatalogLayout.sectionGapOf(context);
    final summary = this.summary;
    final hero = this.hero;
    final usage = this.usage;
    final blocks = [
      if (hero != null) HeroStage(child: hero),
      if (usage != null) UsageSnippet(code: usage),
      ...children,
      if (notes.isNotEmpty) NotesSection(notes: notes),
    ];
    final padding = MediaQuery.paddingOf(context);
    // The page draws behind the keyboard; padding its end by the
    // keyboard's height lets the last field scroll above it.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final text = CoilTheme.textOf(context);
    final phone = CatalogChrome.isPhoneOf(context);
    final content = Padding(
      padding: EdgeInsets.fromLTRB(
        gutter + padding.left,
        phone ? 16 : 8,
        gutter + padding.right,
        gutter + padding.bottom + keyboard,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: CatalogLayout.maxContentWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (summary != null) ...[
                Text(summary, style: text.muted.subtitle),
                SizedBox(height: sectionGap),
              ],
              for (final (i, child) in blocks.indexed) ...[
                if (i > 0) SizedBox(height: sectionGap),
                child,
              ],
            ],
          ),
        ),
      ),
    );
    return CatalogPageFrame(title: title, large: phone, child: content);
  }
}

/// The header and content share one viewport, so rows can pass behind
/// the toolbar on wide layouts as well as on phones.
class CatalogPageFrame extends StatefulWidget {
  const CatalogPageFrame({
    required this.title,
    required this.child,
    super.key,
    this.large = false,
  });

  final String title;
  final Widget child;
  final bool large;

  @override
  State<CatalogPageFrame> createState() => _CatalogPageFrameState();
}

class _CatalogPageFrameState extends State<CatalogPageFrame> {
  @override
  Widget build(BuildContext context) {
    final surface = CoilTheme.of(context).colors.background;
    return ColoredBox(
      color: surface,
      child: CustomScrollView(
        slivers: [
          if (CatalogChrome.isPhoneOf(context))
            _PhoneBar(title: widget.title, large: widget.large)
          else
            CoilAppBar.sliver(
              centerTitle: false,
              leading: CoilSidebarTrigger(icon: _panelIcon(context)),
              title: Text(widget.title),
              style: CoilAppBarStyle(
                padding: EdgeInsets.symmetric(
                  horizontal: CatalogLayout.gutterOf(context) - 8,
                  vertical: 8,
                ),
                gap: 4,
              ),
            ),
          SliverToBoxAdapter(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: widget.child,
            ),
          ),
        ],
      ),
    );
  }
}

Widget _panelIcon(BuildContext context) => CatalogIcon(
  Directionality.of(context) == TextDirection.rtl
      ? Glyph.panelRight
      : Glyph.panelLeft,
);

class _PhoneBar extends StatelessWidget {
  const _PhoneBar({required this.title, this.large = false});

  final String title;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final leading = CoilSidebarTrigger(
      size: CoilSize.regular,
      icon: _panelIcon(context),
      openLabel: const Text('Open catalog'),
      closeLabel: const Text('Close catalog'),
    );
    final actions = [
      Builder(
        builder: (button) => CoilButton.icon(
          variant: CoilButtonVariant.ghost,
          semanticLabel: 'Search components',
          icon: const CatalogIcon(Glyph.search),
          onPressed: () => showCatalogSearch(
            context,
            AutoRouter.of(context),
            origin: CoilModalRoute.originOf(button),
          ),
        ),
      ),
      if (!CatalogChrome.hasTopBarOf(context)) const SettingsButton(),
    ];
    if (large) {
      final entry = catalogEntryForRoute(context.routeData.name);
      return CoilAppBar.sliver(
        large: true,
        leading: leading,
        title: Text(title),
        subtitle: entry == null ? null : Text(entry.group.title),
        actions: actions,
      );
    }
    return CoilAppBar.sliver(
      leading: leading,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CoilMark(),
          SizedBox(width: CoilTheme.metricsOf(context).buttonGap),
          Flexible(child: Text(title)),
        ],
      ),
      actions: actions,
    );
  }
}

/// A titled block on a page, with the live example on a raised stage.
class DemoSection extends StatelessWidget {
  const DemoSection({
    required this.title,
    required this.child,
    super.key,
    this.description,
    this.padding = 16,
    this.controls,
  });

  final String title;
  final String? description;
  final Widget child;

  /// Live controls for [child], in a band at the top of the stage: build
  /// them with [DemoControl]s in a [DemoControls].
  final Widget? controls;

  /// The stage's padding; 0 lets the example meet the stage's edges.
  final double padding;

  @override
  Widget build(BuildContext context) {
    final description = this.description;
    final text = CoilTheme.textOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: text.subtitle.copyWith(fontWeight: text.emphasis),
          ),
        ),
        if (description != null) ...[
          const SizedBox(height: 4),
          Text(description, style: text.muted.caption),
        ],
        const SizedBox(height: 12),
        if (controls case final controls?)
          DemoStage(
            padding: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: controls,
                ),
                SizedBox(
                  height: 1,
                  child: ColoredBox(
                    color: CoilTheme.of(context).colors.border,
                  ),
                ),
                Padding(padding: EdgeInsets.all(padding), child: child),
              ],
            ),
          )
        else
          DemoStage(padding: padding, child: child),
      ],
    );
  }
}

/// The surface live examples sit on: a popover's level (3 on the page)
/// with a hairline and no drop shadow, so examples are seen on a raised
/// surface as well as on the page. Its border darkens while keyboard focus
/// is inside, so you can see which example takes your keys. Examples on it
/// count as on the page for plasticity.
class DemoStage extends StatelessWidget {
  const DemoStage({required this.child, super.key, this.padding = 16});

  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final motion = CoilTheme.motionOf(context);
    final radius = BorderRadius.circular(CoilTheme.radiiOf(context).container);
    final focusedBorder = colors.foreground.withValues(
      alpha: colors.brightness == Brightness.dark ? 0.7 : 0.65,
    );
    return CoilSurface(
      offset: CoilSurface.popoverOffset,
      shadowLevel: 1,
      borderRadius: radius,
      child: CoilFocusWithin(
        builder: (context, focused, child) => SingleMotionBuilder(
          value: focused ? 1 : 0,
          motion: focused ? motion.fade : motion.fadeExit,
          debugLabel: 'DemoStage focus',
          builder: (context, t, child) => DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: radius,
                side: BorderSide(
                  color: Color.lerp(
                    colors.border,
                    focusedBorder,
                    t.clamp(0, 1),
                  )!,
                ),
              ),
            ),
            child: child,
          ),
          child: child,
        ),
        // The stage stands in for a page, so controls on it are lit under
        // plasticity like controls on the page (a raised surface would
        // otherwise keep them flat).
        child: CoilPlasticityScope(
          elevated: false,
          child: Padding(padding: EdgeInsets.all(padding), child: child),
        ),
      ),
    );
  }
}

/// Examples laid out in a wrapping row, each with an optional caption.
class DemoWrap extends StatelessWidget {
  const DemoWrap({
    required this.children,
    super.key,
    this.spacing,
    this.crossAxisAlignment = WrapCrossAlignment.center,
  });

  final List<Widget> children;
  final double? spacing;
  final WrapCrossAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    final gap = spacing ?? CoilTheme.metricsOf(context).gap;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      crossAxisAlignment: crossAxisAlignment,
      children: children,
    );
  }
}

/// A caption above an example, naming its variant or state.
class Labeled extends StatelessWidget {
  const Labeled(this.label, {required this.child, super.key});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: CoilTheme.textOf(context).muted.caption),
      const SizedBox(height: 6),
      child,
    ],
  );
}

/// A vertical stack with DESIGN.md's field → field spacing.
class DemoColumn extends StatelessWidget {
  const DemoColumn({required this.children, super.key, this.spacing});

  final List<Widget> children;
  final double? spacing;

  @override
  Widget build(BuildContext context) {
    final gap =
        spacing ?? (CoilTheme.tierOf(context) == CoilTier.touch ? 16.0 : 12.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) SizedBox(height: gap),
          child,
        ],
      ],
    );
  }
}
