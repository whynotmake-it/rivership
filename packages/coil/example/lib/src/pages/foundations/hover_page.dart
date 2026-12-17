import 'package:coil/coil.dart';
import 'package:coil_example/src/registry.dart';
import 'package:coil_example/src/widgets/catalog_page.dart';
import 'package:coil_example/src/widgets/icons.dart';
import 'package:coil_example/src/widgets/reference.dart';
import 'package:flutter/widgets.dart';

const hoverEntry = CatalogEntry(
  slug: 'hover',
  title: 'Hover',
  group: CatalogGroup.foundations,
  summary:
      'One gliding highlight per list, edge-to-edge dead-space sharing, '
      'exclusions and shared sidebar hover.',
  page: HoverPage.new,
);

const _usageSnippet = '''
CoilHoverHighlight(
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final item in items)
        CoilHoverItem(
          enabled: item.enabled,
          builder: (context, active, _) => CoilInteraction(
            onPressed: item.enabled ? () => onSelect(item) : null,
            builder: (context, states, _) => MyRow(
              item: item,
              active: active || states.contains(WidgetState.focused),
            ),
          ),
        ),
    ],
  ),
)''';

const _scopeSnippet = '''
CoilHoverScope(
  nearest: false,
  child: CoilSidebar(children: groups),
)''';

const _excludeSnippet = '''
CoilHoverExclude(
  excluding: enabled,
  child: MyCustomToggle(...),
)''';

class HoverPage extends StatelessWidget {
  const HoverPage({super.key});

  @override
  Widget build(BuildContext context) => const CatalogPage(
    title: 'Hover',
    summary:
        'A single gliding highlight replaces per-item hover fills. Regions '
        'default to direct hits with a 4 px seam hold; opt into '
        'nearest: true directly or via CoilHoverScope to split gaps, disabled '
        'rows and dividers 50/50 from edge to edge.',
    hero: _DeadSpaceComparison(),
    usage: _usageSnippet,
    notes: [
      CatalogNote(
        'Gap clicks',
        'What is lit is what a click hits. With gapClick on (the default), a '
            'pointer click in a seam or dead space routes directly to the '
            'currently lit item’s CoilInteraction, and the cursor stays '
            'clickable across it.',
      ),
      CatalogNote(
        'Default vs nearest',
        'Menus and custom regions use direct hits and a 4 px seam hold. '
            'Sidebars and card groups use nearest by default: gaps split '
            'halfway between neighboring edges. Static cards stay inert.',
      ),
      CatalogNote(
        'Full cells and fields',
        'Calendar and DatePicker light the nearest day or month all the way '
            'to the cell edge. Disabled cells stay inert. InputGroup lights '
            'the nearest field, but clicks in gaps do not focus a field.',
      ),
      CatalogNote(
        'CoilHoverScope',
        'Wrap a built-in component (such as CoilSidebar or CoilCardGroup), a '
            'subtree, or your app in CoilHoverScope(nearest: true, ...) to '
            'configure nearest, gapClick, and gapClickMaxDistance without '
            'editing component internals. Nested scopes merge unset fields and '
            'propagate into overlays; explicit parameters on a region win.',
      ),
      CatalogNote(
        'Exclusions',
        'Independent interactive controls inside a region are not dead space. '
            'CoilButton, CoilInput, CoilSidebarAction, collapsible group '
            'headers, open accordion panels and nested CoilHoverRegions '
            'exclude themselves automatically; wrap custom controls in '
            'CoilHoverExclude.',
      ),
      CatalogNote(
        'Touch',
        'Touch pointers never light a hover highlight and never route through '
            'gap clicks. Pair CoilHoverItem with CoilInteraction so taps still '
            'get press feedback and keyboard focus.',
      ),
    ],
    children: [
      _SidebarHoverSection(),
      _AxesSection(),
      _NestedExclusionSection(),
    ],
  );
}

/// Side-by-side comparison of `nearest: true` vs `nearest: false` (default).
class _DeadSpaceComparison extends StatefulWidget {
  const _DeadSpaceComparison();

  @override
  State<_DeadSpaceComparison> createState() => _DeadSpaceComparisonState();
}

class _DeadSpaceComparisonState extends State<_DeadSpaceComparison> {
  var _selectedLeft = 'tall';
  var _selectedRight = 'tall';

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final left = _ComparisonCard(
        title: 'nearest: true',
        subtitle: 'Dead space splits 50/50; clicks land on the lit row',
        nearest: true,
        selected: _selectedLeft,
        onSelect: (id) => setState(() => _selectedLeft = id),
      );
      final right = _ComparisonCard(
        title: 'nearest: false (default)',
        subtitle: 'Direct hits + 4 px seam hold; wider gaps stay inert',
        nearest: false,
        selected: _selectedRight,
        onSelect: (id) => setState(() => _selectedRight = id),
      );
      if (constraints.maxWidth >= 560) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            Expanded(child: left),
            Expanded(child: right),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [left, right],
      );
    },
  );
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({
    required this.title,
    required this.subtitle,
    required this.nearest,
    required this.selected,
    required this.onSelect,
  });

  final String title;
  final String subtitle;
  final bool nearest;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    final colors = theme.colors;
    final text = CoilTheme.textOf(context);
    final radii = CoilTheme.radiiOf(context);
    final metrics = CoilTheme.metricsOf(context);

    Widget row({
      required String id,
      required String label,
      String? detail,
      Glyph? icon,
      bool enabled = true,
    }) {
      final isSelected = enabled && selected == id;
      return CoilHoverItem(
        enabled: enabled,
        builder: (context, active, _) {
          final lit = active || isSelected;
          final fg = isSelected
              ? colors.selection.on
              : lit
              ? colors.foreground
              : colors.mutedForeground;
          return CoilInteraction(
            onPressed: enabled ? () => onSelect(id) : null,
            minHitTarget: metrics.minHitTarget,
            builder: (context, states, _) => Opacity(
              opacity: enabled ? 1 : metrics.disabledOpacity,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: isSelected
                      ? _selectedFill(colors, active: active)
                      : const Color(0x00000000),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(radii.item),
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: metrics.itemPaddingX,
                    vertical: detail == null ? 7 : 10,
                  ),
                  child: Row(
                    spacing: metrics.gap,
                    children: [
                      if (icon != null)
                        IconTheme(
                          data: IconThemeData(
                            size: metrics.iconSize,
                            applyTextScaling: true,
                            color: fg,
                            weight: lit
                                ? CoilIconWeight.emphasis
                                : CoilIconWeight.rest,
                          ),
                          child: CatalogIcon(icon),
                        ),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.body.copyWith(
                                fontWeight: isSelected ? text.emphasis : null,
                                color: fg,
                              ),
                            ),
                            if (detail != null)
                              Text(
                                detail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.caption.copyWith(
                                  color: isSelected
                                      ? colors.selection.onMuted
                                      : colors.mutedForeground,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: text.body.copyWith(fontWeight: text.emphasis)),
        const SizedBox(height: 2),
        Text(subtitle, style: text.muted.caption),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: ShapeDecoration(
            color: colors.surface(1),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(radii.container),
              side: BorderSide(color: colors.border),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: CoilHoverHighlight(
              nearest: nearest,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  row(
                    id: 'tall',
                    label: 'Tall item',
                    detail: 'Two lines · measured from edges',
                    icon: Glyph.home,
                  ),
                  row(
                    id: 'disabled',
                    label: 'Disabled item',
                    icon: Glyph.lock,
                    enabled: false,
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: metrics.itemPaddingX,
                      vertical: 8,
                    ),
                    child: Row(
                      spacing: 8,
                      children: [
                        Text(
                          'DECORATIVE DIVIDER',
                          style: text.micro.copyWith(
                            color: colors.mutedForeground,
                          ),
                        ),
                        Expanded(
                          child: SizedBox(
                            height: 1,
                            child: ColoredBox(color: colors.border),
                          ),
                        ),
                      ],
                    ),
                  ),
                  row(id: 'compact', label: 'Compact item', icon: Glyph.chart),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: CoilButton(
                      variant: CoilButtonVariant.secondary,
                      size: CoilSize.compact,
                      onPressed: () {},
                      child: const Text('Independent button'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  row(id: 'settings', label: 'Settings', icon: Glyph.settings),
                  const SizedBox(height: 28),
                  Center(
                    child: Text(
                      'Trailing empty space stays unlit',
                      style: text.micro.copyWith(color: colors.mutedForeground),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Live `CoilSidebar` showing shared hover and selection gliding across groups.
class _SidebarHoverSection extends StatefulWidget {
  const _SidebarHoverSection();

  @override
  State<_SidebarHoverSection> createState() => _SidebarHoverSectionState();
}

class _SidebarHoverSectionState extends State<_SidebarHoverSection> {
  var _selected = 'Chat';
  var _archiveOpen = true;
  var _nearest = true;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final radii = CoilTheme.radiiOf(context);
    return DemoSection(
      title: 'Shared hover and CoilHoverScope',
      description:
          'Sibling CoilSidebarGroups share one gliding hover and selection '
          'pill. Nearest is on by default. Turn it off to compare how '
          'separators and static group labels respond. Collapsible headers '
          'and their actions always keep their own targets.',
      controls: DemoControls(
        children: [
          DemoControl.toggle(
            label: 'CoilHoverScope(nearest: true)',
            value: _nearest,
            onChanged: (v) => setState(() => _nearest = v),
          ),
        ],
      ),
      child: DemoColumn(
        spacing: 16,
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: colors.surface(1),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(radii.container),
                    side: BorderSide(color: colors.border),
                  ),
                ),
                child: ClipRSuperellipse(
                  borderRadius: BorderRadius.circular(radii.container),
                  child: SizedBox(
                    height: 380,
                    child: CoilHoverScope(
                      nearest: _nearest,
                      child: CoilSidebar(
                        children: [
                          CoilSidebarGroup(
                            label: const Text('Workspace'),
                            child: CoilSidebarMenu(
                              items: [
                                CoilSidebarItem(
                                  label: const Text('Chat'),
                                  leading: const CatalogIcon(Glyph.message),
                                  selected: _selected == 'Chat',
                                  onPressed: () =>
                                      setState(() => _selected = 'Chat'),
                                ),
                                const CoilSidebarItem(
                                  label: Text('Archived (disabled)'),
                                  leading: CatalogIcon(Glyph.lock),
                                ),
                                CoilSidebarItem(
                                  label: const Text('Agents'),
                                  leading: const CatalogIcon(Glyph.bot),
                                  selected: _selected == 'Agents',
                                  onPressed: () =>
                                      setState(() => _selected = 'Agents'),
                                ),
                              ],
                            ),
                          ),
                          const CoilSidebarSeparator(),
                          CoilSidebarGroup(
                            label: const Text('Projects'),
                            child: CoilSidebarMenu(
                              items: [
                                CoilSidebarItem(
                                  label: const Text('Rivership'),
                                  leading: const CatalogIcon(Glyph.folder),
                                  selected: _selected == 'Rivership',
                                  actions: [
                                    CoilAction(
                                      label: const Text('New item'),
                                      searchText: 'New item',
                                      leading: const CatalogIcon(Glyph.plus),
                                      onPressed: () {},
                                    ),
                                  ],
                                  onPressed: () =>
                                      setState(() => _selected = 'Rivership'),
                                ),
                                CoilSidebarItem(
                                  label: const Text('Motor'),
                                  leading: const CatalogIcon(Glyph.flask),
                                  selected: _selected == 'Motor',
                                  onPressed: () =>
                                      setState(() => _selected = 'Motor'),
                                ),
                              ],
                            ),
                          ),
                          CoilSidebarGroup(
                            label: const Text('Archive (collapsible)'),
                            expanded: _archiveOpen,
                            onExpandedChanged: (open) =>
                                setState(() => _archiveOpen = open),
                            actions: [
                              CoilSidebarAction(
                                icon: const CatalogIcon(Glyph.plus),
                                semanticLabel: 'New archive',
                                tooltip: const Text('New archive'),
                                onPressed: () {},
                              ),
                            ],
                            child: CoilSidebarMenu(
                              items: [
                                CoilSidebarItem(
                                  label: const Text('Old thread'),
                                  leading: const CatalogIcon(Glyph.inbox),
                                  selected: _selected == 'Old thread',
                                  onPressed: () =>
                                      setState(() => _selected = 'Old thread'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const UsageSnippet(code: _scopeSnippet),
        ],
      ),
    );
  }
}

/// Horizontal (`axis: .x`) and 2-D grid (`axis: .xy`) dead-space splitting.
class _AxesSection extends StatefulWidget {
  const _AxesSection();

  @override
  State<_AxesSection> createState() => _AxesSectionState();
}

class _AxesSectionState extends State<_AxesSection> {
  var _selectedTile = 0;

  static const _tiles = [
    ('Overview', Glyph.home, true),
    ('Analytics', Glyph.chart, true),
    ('Locked', Glyph.lock, false),
    ('Inbox', Glyph.inbox, true),
    ('Calendar', Glyph.calendar, true),
    ('Settings', Glyph.settings, true),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final radii = CoilTheme.radiiOf(context);
    return DemoSection(
      title: 'Horizontal strips and 2-D grids',
      description:
          'Pass axis: CoilHoverAxis.x for strips with separators or disabled '
          'items, and axis: CoilHoverAxis.xy for 2-D tile grids.',
      child: DemoColumn(
        spacing: 20,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('CoilHoverAxis.x', style: text.muted.caption),
              const SizedBox(height: 8),
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: colors.surface(1),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(radii.container),
                    side: BorderSide(color: colors.border),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: CoilHoverHighlight(
                      axis: CoilHoverAxis.x,
                      nearest: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _StripItem(
                            label: 'Workspace Overview',
                            onPressed: () {},
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text('/', style: text.muted.body),
                          ),
                          const _StripItem(label: 'Billing', enabled: false),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text('/', style: text.muted.body),
                          ),
                          _StripItem(label: 'API', onPressed: () {}),
                          const SizedBox(width: 48),
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: Text(
                              'trailing empty space',
                              style: text.micro.copyWith(
                                color: colors.mutedForeground,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('CoilHoverAxis.xy', style: text.muted.caption),
              const SizedBox(height: 8),
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: colors.surface(1),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(radii.container),
                    side: BorderSide(color: colors.border),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: CoilHoverHighlight(
                    axis: CoilHoverAxis.xy,
                    nearest: true,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth >= 420 ? 3 : 2;
                        final rows = (_tiles.length / columns).ceil();
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 8,
                          children: [
                            for (var r = 0; r < rows; r++)
                              Row(
                                spacing: 8,
                                children: [
                                  for (var c = 0; c < columns; c++)
                                    Expanded(
                                      child: r * columns + c < _tiles.length
                                          ? _gridTile(
                                              context,
                                              index: r * columns + c,
                                            )
                                          : const CoilHoverExclude(
                                              child: SizedBox.shrink(),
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
            ],
          ),
        ],
      ),
    );
  }

  Widget _gridTile(BuildContext context, {required int index}) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final radii = CoilTheme.radiiOf(context);
    final metrics = CoilTheme.metricsOf(context);
    final (label, glyph, enabled) = _tiles[index];
    final selected = enabled && _selectedTile == index;
    return CoilHoverItem(
      enabled: enabled,
      builder: (context, active, _) {
        final lit = active || selected;
        final fg = selected
            ? colors.selection.on
            : lit
            ? colors.foreground
            : colors.mutedForeground;
        return CoilInteraction(
          onPressed: enabled
              ? () => setState(() => _selectedTile = index)
              : null,
          minHitTarget: metrics.minHitTarget,
          builder: (context, states, _) => Opacity(
            opacity: enabled ? 1 : metrics.disabledOpacity,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: selected
                    ? _selectedFill(colors, active: active)
                    : const Color(0x00000000),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(radii.item),
                  side: BorderSide(color: colors.borderFaint),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    IconTheme(
                      data: IconThemeData(
                        size: metrics.iconSize,
                        applyTextScaling: true,
                        color: fg,
                        weight: lit
                            ? CoilIconWeight.emphasis
                            : CoilIconWeight.rest,
                      ),
                      child: CatalogIcon(glyph),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.caption.copyWith(
                        fontWeight: selected ? text.emphasis : null,
                        color: fg,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StripItem extends StatelessWidget {
  const _StripItem({required this.label, this.enabled = true, this.onPressed});

  final String label;
  final bool enabled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final metrics = CoilTheme.metricsOf(context);
    return CoilHoverItem(
      enabled: enabled,
      builder: (context, active, _) => CoilInteraction(
        onPressed: enabled ? onPressed : null,
        minHitTarget: metrics.minHitTarget,
        builder: (context, states, _) => Opacity(
          opacity: enabled ? 1 : metrics.disabledOpacity,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Text(
              label,
              style: text.body.copyWith(
                color: active ? colors.foreground : colors.mutedForeground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Nested standalone `CoilHoverHighlight` + custom `CoilHoverExclude`.
class _NestedExclusionSection extends StatefulWidget {
  const _NestedExclusionSection();

  @override
  State<_NestedExclusionSection> createState() =>
      _NestedExclusionSectionState();
}

class _NestedExclusionSectionState extends State<_NestedExclusionSection> {
  var _selectedRow = 'Overview';
  var _selectedRange = 'Week';
  var _excludeToggle = true;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final radii = CoilTheme.radiiOf(context);
    final metrics = CoilTheme.metricsOf(context);
    return DemoSection(
      title: 'Nested highlights and exclusions',
      description:
          'A nested CoilHoverHighlight creates its own isolated region and '
          'clears the outer highlight on entry. Toggle CoilHoverExclude on the '
          'custom strip below to see how an independent control opts out of '
          'dead-space snapping.',
      controls: DemoControls(
        children: [
          DemoControl.toggle(
            label: 'CoilHoverExclude',
            value: _excludeToggle,
            onChanged: (v) => setState(() => _excludeToggle = v),
          ),
        ],
      ),
      child: DemoColumn(
        spacing: 16,
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: colors.surface(1),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(radii.container),
                    side: BorderSide(color: colors.border),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: CoilHoverHighlight(
                    nearest: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final name in ['Overview', 'Analytics'])
                          CoilHoverItem(
                            builder: (context, active, _) {
                              final selected = _selectedRow == name;
                              return CoilInteraction(
                                onPressed: () =>
                                    setState(() => _selectedRow = name),
                                minHitTarget: metrics.minHitTarget,
                                builder: (context, states, _) => DecoratedBox(
                                  decoration: ShapeDecoration(
                                    color: selected
                                        ? _selectedFill(colors, active: active)
                                        : const Color(0x00000000),
                                    shape: RoundedSuperellipseBorder(
                                      borderRadius: BorderRadius.circular(
                                        radii.item,
                                      ),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: metrics.itemPaddingX,
                                      vertical: 7,
                                    ),
                                    child: Text(
                                      name,
                                      style: text.body.copyWith(
                                        fontWeight: selected
                                            ? text.emphasis
                                            : null,
                                        color: selected
                                            ? colors.selection.on
                                            : active
                                            ? colors.foreground
                                            : colors.mutedForeground,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        const SizedBox(height: 6),
                        CoilHoverExclude(
                          excluding: _excludeToggle,
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              color: colors.fill,
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(radii.item),
                                side: BorderSide(color: colors.border),
                              ),
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: metrics.itemPaddingX,
                                vertical: 8,
                              ),
                              child: Text(
                                _excludeToggle
                                    ? 'Excluded zone (no neighbor lights)'
                                    : 'Not excluded (splits to nearest row)',
                                style: text.caption.copyWith(
                                  color: colors.mutedForeground,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        DecoratedBox(
                          decoration: ShapeDecoration(
                            color: colors.surface(2),
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(radii.item),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: CoilHoverHighlight(
                              axis: CoilHoverAxis.x,
                              child: Row(
                                children: [
                                  for (final range in ['Day', 'Week', 'Month'])
                                    Expanded(
                                      child: _RangeChip(
                                        label: range,
                                        selected: _selectedRange == range,
                                        onPressed: () => setState(
                                          () => _selectedRange = range,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const UsageSnippet(code: _excludeSnippet),
        ],
      ),
    );
  }
}

class _RangeChip extends StatelessWidget {
  const _RangeChip({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final radii = CoilTheme.radiiOf(context);
    final metrics = CoilTheme.metricsOf(context);
    return CoilHoverItem(
      builder: (context, active, _) => CoilInteraction(
        onPressed: onPressed,
        minHitTarget: metrics.minHitTarget,
        builder: (context, states, _) => DecoratedBox(
          decoration: ShapeDecoration(
            color: selected
                ? _selectedFill(colors, active: active)
                : const Color(0x00000000),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(radii.item),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Center(
              child: Text(
                label,
                style: text.caption.copyWith(
                  fontWeight: selected ? text.emphasis : null,
                  color: selected
                      ? colors.selection.on
                      : active
                      ? colors.foreground
                      : colors.mutedForeground,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Color _selectedFill(CoilColors colors, {required bool active}) =>
    active && colors.selection.hover.a == 1
    ? colors.selection.hover
    : colors.selection.fill;
