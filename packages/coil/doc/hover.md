# Hover primitives

Coil uses one gliding highlight per list, sidebar, menu, tab strip, or grid
instead of per-item `MouseRegion` hover fills. The highlight tracks the active
item across resizes and scrolls, fades in fresh on entry, glides smoothly
between neighbors on `quick`, and never leaves a sticky state after touch.

The same primitives Coil's own components use are public in
`package:coil/coil.dart` (and `package:coil/primitives.dart`) so custom lists,
nav bars, sidebars, and toolbars get identical behavior.

## Quick start

Wrap the group in `CoilHoverHighlight` and each interactive item in
`CoilHoverItem`. You do not need to wrap in `CoilHoverRegion` or track integer
indices:

```dart
CoilHoverHighlight(
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final item in items)
        CoilHoverItem(
          enabled: item.enabled,
          builder: (context, active, child) => CoilInteraction(
            onPressed: item.enabled ? () => onSelect(item) : null,
            builder: (context, states, _) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: DefaultTextStyle(
                style: CoilTheme.textOf(context).body.copyWith(
                  color: active || item == current
                      ? CoilTheme.of(context).colors.foreground
                      : CoilTheme.of(context).colors.mutedForeground,
                ),
                child: Text(item.label),
              ),
            ),
          ),
        ),
    ],
  ),
)
```

- **No `CoilHoverRegion` wrapper needed:** `CoilHoverHighlight` creates its own
  `CoilHoverRegion` automatically when none is above it (or when you pass
  `axis`, `nearest`, or `followFocus`).
- **No manual `index` needed:** omitting `index` allocates a unique identifier
  automatically, so items in separate widgets or sections share one hover
  without colliding.
- **Targeted rebuilds:** `builder: (context, active, child)` and
  `CoilHoverItem.isActiveOf(context)` rebuild only the two items whose lit state
  changes when the pointer moves, not the entire list.
- **Selected rows:** `CoilHoverHighlight` paints its neutral hover plate
  underneath `background` (selection pills or `CoilSelectionBlocks`) and
  composites `selectedColor` (defaulting to `selection.hover`) strictly onto
  `background`'s painted pixels via `BlendMode.srcATop` — so hovering across a
  selected item never flashes an opaque selection tint over unselected items.
  Custom items that paint their own selection inside `CoilHoverItem.builder`
  can use `active` directly to switch between `selection.fill` and
  `selection.hover`.

## Dead space and gap clicks

`CoilHoverRegion` and standalone `CoilHoverHighlight` default to
`nearest: false`, `gapClick: true`. The rule for actions is **what is lit
is what a click hits**:

- **Direct hits + 4 px seam hold:** only the item under the pointer lights;
  crossing a hairline gap (up to 4 px) between two adjacent enabled items holds
  the active item so gliding never blinks off, and a click in that seam routes
  to the lit item's primary activator. Wider empty space, disabled items, and
  dividers clear the highlight and stay inert.
- **Opt-in `nearest: true`:** enable `nearest: true` (directly on
  `CoilHoverHighlight` / `CoilHoverRegion`, or via `CoilHoverScope` for
  built-in components and subtrees) when gaps, padding, disabled
  `CoilHoverItem`s (`enabled: false`), and purely decorative widgets
  (separators, static section headings) should split their space equally from
  edge to edge between adjacent enabled items — regardless of each item's size.
  Empty space outside the bounding span of the registered items stays unlit
  unless the region explicitly sets `extendToEdges: true`.
- **Automatic gap clicks:** with `gapClick: true` (default), clicking anywhere
  a seam or `nearest: true` lights an enabled item automatically invokes the
  outermost `CoilInteraction` / `CoilInteractionDetector` inside that item (or
  its explicit `CoilHoverItem.onActivate`), and keeps `controlCursor` over that
  dead space. Touch taps never route through gap clicks. Pass `gapClick: false`
  to keep gaps non-clickable, or `gapClickMaxDistance` to cap reach (for
  example, `16` on a card grid).
- **Axis:** pass `axis: CoilHoverAxis.x` for horizontal strips (tabs,
  breadcrumbs, toolbars), `CoilHoverAxis.y` (default) for vertical lists, and
  `axis: CoilHoverAxis.xy` for 2-D grids.

### Choosing a hover policy

| Surface | Which area lights? | What a click does |
| --- | --- | --- |
| Sidebars and card groups | Nearest by default. Set `CoilHoverScope(nearest: false)` for direct hits and narrow seams only. | Gaps activate the lit neighbor. Static cards, empty grid cells and collapsible group headers are not gaps. |
| Accordion, menus, commands, select and combobox options | Direct hits and narrow seams by default. Inherit `CoilHoverScope` for wider gaps. | Activates the lit action. Keep `nearest` off if a disabled row must never run a neighbor. |
| Tabs, breadcrumbs, carousel dots, choice groups, question options and table rows | The row or segment, not just its label or icon. Inherit `CoilHoverScope`. | The item's own action, if any. |
| `CoilCalendar` and `CoilDatePicker` | Nearest day or month through the cell edges, including corners outside the painted fill. Disabled cells are excluded. | The cell handles the click once. No gap routing. |
| `CoilInputGroup` | Nearest field, even in the gap between fields. | Only a direct click enters a field. |
| Standalone controls and independent actions | Their own interaction area. No shared highlight. | Only the control itself responds. |

### Scoping hover options with `CoilHoverScope`

Wrap a built-in Coil component, a subtree, or your entire app in
`CoilHoverScope` to configure `nearest`, `gapClick`, and `gapClickMaxDistance`
for descendant regions without modifying component internals:

```dart
CoilHoverScope(
  nearest: false,
  child: CoilSidebar(children: groups),
)
```

Or cap gap-click reach on a spaced card grid:

```dart
CoilHoverScope(
  nearest: true,
  gapClickMaxDistance: 16,
  child: CoilCardGroup(children: cards),
)
```

- Unset parameters inherit from any enclosing `CoilHoverScope` (so an inner
  `CoilHoverScope(gapClick: false, ...)` keeps an outer `nearest: true`).
- An explicit parameter on `CoilHoverRegion` or `CoilHoverHighlight` always
  wins over an enclosing `CoilHoverScope`.
- Like `CoilAdaptiveScope`, `CoilHoverScope` uses an `InheritedTheme`, so
  popovers and menus opened below it inherit its settings.

### Excluding independent interactive controls

When `nearest: true` is enabled, disabled controls and decorative elements are
dead space and share space with neighboring items. **Independent interactive
controls** that sit between items without participating in the gliding
highlight (such as a collapsible section header, an icon button beside a
heading, a search field, or an open accordion body) are not dead space —
hovering them should show their own state without lighting a neighboring item.

Wrap custom interactive controls in `CoilHoverExclude`:

```dart
CoilHoverExclude(
  excluding: enabled, // disabled controls still share space
  child: MyCustomToggle(...),
)
```

- Coil's own `CoilButton`, `CoilInput`, `CoilSidebarAction`, collapsible
  `CoilSidebarGroup` headers, `CoilSidebarCalloutStack`, open `CoilAccordion`
  panels, and nested `CoilHoverRegion`s exclude themselves automatically.
- A `CoilHoverExclude` **inside** an enabled `CoilHoverItem` (such as a hover
  action button inside a sidebar row) never suppresses that item's own hover,
  because direct hits on enabled items win first.
- Collapsed `CoilCollapsible` subtrees automatically suspend descendant hover
  items and exclusions so hidden rows never capture hover.

## Sharing one hover across sections

`CoilSidebar` wraps its scrolling content in one shared `CoilHoverRegion` and
`CoilHoverHighlight`, so every `CoilSidebarGroup` and `CoilSidebarMenu` inside
it shares both the gliding hover and cross-group selection automatically. By
default, moving or clicking across static group labels, `CoilSidebarSeparator`s,
padding and disabled items targets the nearest available row. Wrap `CoilSidebar`
in `CoilHoverScope(nearest: false, child: ...)` for direct hits and narrow seams.

You can do the same in any custom multi-section layout: put one
`CoilHoverHighlight` around all sections and use index-free `CoilHoverItem`s in
each child widget. If a nested section paints its own selection fill or focus
ring against those targets, attach them to the shared layer with
`CoilLayerContribution`:

```dart
CoilLayerContribution(
  background: [selectionHighlight], // paints above neutral hover, tinted on hover
  foreground: [focusRingHighlight], // paints over the rows
  child: sectionRows,
)
```

## Scroll views

Put `CoilHoverHighlight` **inside** the scrolled content so the highlight
scrolls with the items and clips cleanly to the scroll viewport:

```dart
SingleChildScrollView(
  child: CoilHoverHighlight(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final item in items) CoilHoverItem(child: ...),
      ],
    ),
  ),
)
```

## Advanced composition with `CoilHoverRegion`

Wrap explicitly with `CoilHoverRegion` when you need to:

- read `CoilHoverRegion.maybeOf(context)` without the default
  `CoilHoverHighlight` (for example, `CoilTabs` builds a custom
  `CoilMotionLayer` with its own tab pill and hover pill, and `CoilInputGroup`
  shares hover across fields without a background highlight);
- sync with a `CoilActiveItemController` (`activeItem:`) for keyboard arrow
  navigation and typeahead;
- observe changes with `onActiveIndexChanged:`;
- hold the active item while the pointer crosses a submenu safe triangle
  (`hold:`); or
- place `CoilHoverRegion` outside a scroll view while `CoilHoverHighlight` sits
  inside the scrolled content.

When coordinating by index with `CoilActiveItemController`,
`CoilSelectionBlocks`, or an explicit `CoilHighlight(target:)`, pass unique
non-negative `index:` values to `CoilHoverItem` (or allocate collision-free IDs
with `CoilHoverRegion.allocateId()`).
