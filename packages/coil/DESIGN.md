# Coil design system

This document is the source of truth for how Coil looks, moves, and behaves, for people and for agents. It states Coil's design language: the tokens, the anatomy of each component, how it responds to input, and the style rules that define it. Where the Flutter package and this document disagree, one of them is a bug: fix the code, or update this document in the same change.

Values are logical pixels (pt/dp). Token names are the Dart names in `lib/src/foundation/`.

Contents: [1 Principles](#1-principles) · [2 Color](#2-color) · [3 Type](#3-type) · [4 Spacing and sizing](#4-spacing-and-sizing) · [5 Shape](#5-shape) · [6 Elevation and borders](#6-elevation-and-borders) · [7 Motion](#7-motion) · [8 Interaction](#8-interaction) · [9 Adaptivity](#9-adaptivity) · [10 Accessibility floor](#10-accessibility-floor) · [11 Iconography](#11-iconography) · [12 Writing](#12-writing) · [13 Shared anatomy](#13-shared-anatomy) · [14 Components](#14-components)

---

## 1. Principles

- **Coil is a Flutter design system on Motor springs.** You use it like `material_ui` or `cupertino_ui`: import it under any `WidgetsApp`. It has no app shell and no Material dependency.
- **It's inspired by [Fluid Functionalism](https://www.fluidfunctionalism.com)** (MIT; see the README and `LICENSE.fluid-functionalism`). From it, Coil takes:
  - the spacing rhythm and the type scale;
  - color restraint;
  - the gliding hover highlight;
  - merged selections;
  - the 1 px press collapse.

  Coil is its own system, not a port: it doesn't aim for pixel or timing parity.
- **It's platform-idiomatic in behavior and one design in look.** Coil follows each OS where users have learned a convention: context-menu trigger, scroll physics, text selection, haptics, back gesture, modifier glyphs, and hit-target size. Visuals, motion, and component shapes are the same everywhere. Coil is never a Cupertino or Material skin: no ripple, no elevation tint, no 3D wheels.
- **Visual restraint.**
  - Interactive states use neutral tints, while color is reserved for semantic meaning (brand focus, active switches, destructive actions, and status indicators).
  - Each list shows at most one highlight at a time.
  - Hierarchy relies on spacing and font weight rather than extra boxes or borders.
- **A state lasts only as long as the input that caused it.** Hover lasts while a hovering pointer is over the element. Press lasts while something is down. The focus ring shows while the keyboard is the last input. Selection is the only persistent state, and it never looks like hover or press.
- **Everything retargetable is a spring.** Interrupting a transition keeps its velocity; nothing restarts.
- **Text scales and everything grows with it.** Heights are minimums (`pad + line box + pad`), never fixed.

## 2. Color

### 2.0 Every painted color is a token

Any color Coil paints is a token in `CoilColors`, so any of them can be overridden with `copyWith` (for the whole app, or for one subtree with `CoilTheme.override`). Component styles and widgets read tokens directly: no `withValues(alpha:)`, no Oklab mix, no `Color.lerp` between tokens for a resting or state color. The only color math left at paint time is interpolation over an animation (a fade between two tokens, a hover amount, a press). Everything else is derived once, in constructors and helpers: `CoilColors.light` and `.dark`, `CoilColors.fromSeed` (OKLCH tinting, the contrast floors), `highContrast()`, `copyWith` (which derives again what follows from a changed token), and `CoilColorRole`'s factories.

Plain tokens are single colors. A **role** (`CoilColorRole`) bundles the five colors of one kind of painted surface:

| Field | Meaning |
|---|---|
| `fill` | resting fill |
| `hover` | fill under the pointer |
| `pressed` | fill when pressed, or held selected |
| `on` | label and glyph on the fill |
| `onMuted` | secondary content on the fill: chevrons, trailing text, captions |

`CoilColorRole.solid(fill, on)` does the opaque case once (hover 10 % and pressed 20 % toward `on` in Oklab, `onMuted` an opaque blend of `on` over `fill`); `.wash(base, on, ...)` the translucent case; `.accessible(fill, ...)` moves an opaque fill in Oklch lightness until its label reaches 4.5 : 1 at rest, hovered and pressed; `.accent(mark)` makes the checked-control color.

### 2.1 Neutrals and surfaces

| Token | Light | Dark | Use |
|---|---|---|---|
| `background` = `surface(1)` | `#FAFAFA` | `#171717` | page |
| `surface(2)` | `#FCFCFC` | `#1E1E1E` | inset panels, sidebar `inset` card |
| `surface(3)` | `#FFFFFF` | `#252525` | popovers, sheets, cards |
| `surface(4)` | `#FFFFFF` | `#2C2C2C` | nested surfaces, such as a card on a popover |
| `surface(5)` | `#FFFFFF` | `#333333` | dialogs |
| `surface(6..8)` | `#FFFFFF` | `#3A3A3A` · `#414141` · `#484848` | rare stacking |
| `foreground` | `#171717` | `#F5F5F5` | text |
| `mutedForeground` | `#737373` | `#A3A3A3` | secondary text, resting pointer rows |
| `fill` | `#F4F4F5` | `#1E1E1E` | quiet fills: grouped controls, code, file thumbnails, the queued card |
| `fillStrong` | `#E5E5E5` | `#525252` | the switch's off track, the gray badge |
| `fillStrongHover` | `#C7C7C7` | `#626262` | `fillStrong` under the pointer (the off track) |
| `border` | `foreground` 12 % | same | hairlines |
| `borderFaint` | `foreground` 7.2 % | same | separators between rows, the thinking rail |
| `borderStrong` | `foreground` 40 % | same | a hovered, focused, or selected control's outline; the carousel's active dot; the sidebar rail |

`border`, `borderFaint`, and `borderStrong` are stored tokens: `fromSeed` derives them from `foreground`, and `highContrast()` makes them 40 %, 24 %, and 70 %.

A surface opened from another surface sits **level + 2** for popovers and sheets, and **level + 4** for dialogs, capped at 8. Children read the level they sit on, so a popover inside a dialog is level 7.

### 2.2 Washes (separate tokens, never derived from the brand)

| Token | Light | Dark | Use |
|---|---|---|---|
| `hover` | black 4 % | white 6 % | hover fill (pointer only); the settings dialog's sidebar |
| `pressed` | black 7 % | white 10 % | pressed fill on touch, the chat bubble, the slider's range and pill |

**Hover is never colored.** The 4 / 7 % ladder is the whole neutral state vocabulary. A selection has its own hover (`selection.hover`): a hovered selected row never gets the grey wash over an opaque selection.

### 2.3 Roles

| Role | Default | Where it is read |
|---|---|---|
| `primary` | `solid(foreground, background)` | the primary button, the tooltip bubble |
| `secondary` | black 8 % (dark white 25 %) wash, 6.5 % (20 %) hovered, `foreground` | the secondary button, the sheet's close button |
| `brandFill` | the accessible brand fill under white or near-black | the brand button, the solid brand badge |
| `selection` | the `pressed` wash under `foreground` (a `CoilSelection` preset) | the selected row of a sidebar, menu, list, table, or calendar; the tab pill; toggle segments |
| `accent` | `ring` as `fill`; `on` is white or near-black by APCA | the switch's on track |
| `destructive` | red-500 washes at 15 / 25 / 15 % (dark 20 / 30 / 20 %); `on` is the label red (red-700, dark red-400, 4.5 : 1) | the destructive button |
| `error` | `#EF4444` (dark `#FCA5A5`) as an 8 / 12 / 16 % wash; `on` is the red itself, `onMuted` is it at 50 % | field error text, the error border of a field, checkbox, or input, the destructive banner (wash and icon) |
| `info` / `success` / `warning` | the status color at 8 / 12 / 16 %; `on` is the status color held to 3 : 1 against the page | the banner |

### 2.4 Brand

| Token | Light | Dark | Use |
|---|---|---|---|
| `brand` | `#6B97FF` | `#6B97FF` | the seed, as given, always present: drop targets, the InputCopy flash, the today-dot in Calendar, the brand badge's dot |
| `ring` | `#618DF4` | `brand` | brand as a mark: the focus ring and the source of `accent`, at least 3 : 1 on surfaces 1 to 5 |
| `mark` | `foreground` (the brand presets: `ring`) | same | the selected radio's dot, the checkbox tick, and the text cursor |
| `textSelection` | `brand` 30 % | same | selected text, and the InputCopy flash |
| `brandInk` | `#3E65C8` | `#98B8FF` | brand as text: the label of the brand selection presets |
| `brandFill.fill` / `.on` | `#4168CB` / white | `#4168CB` / white | a surface that carries text on the brand |

**Brand as given, brand as a fill.** `brand` is always the color the theme was given, in light, dark, and high contrast. Marks and text that must stay visible use derived tokens instead (`ring`, `brandInk`, below). Text never sits directly on `brand`. A surface that carries text on the brand uses the `brandFill` role, which `CoilColors.fromSeed(brandFill: ...)` derives using a `CoilBrandFill` policy:

- **`accessible`** (the default, and the default themes): the label is white or near-black, whichever reads better on the brand by APCA (white on a mid blue, orange, green, or purple; dark on a yellow or lime). The fill then moves in Oklch, hue and chroma kept, until that label reaches 4.5 : 1, including at the role's hover and pressed tones (0.03 lighter and darker). Coil's blue deepens from `#6B97FF` to `#4168CB`; a yellow keeps its color under a dark label. In dark mode, a brand darker than Oklch lightness 0.5 (navy) is first lifted to 0.5 so it stands off the page.
- **`exact`**: the brand as given, under the APCA-picked label. A mid-tone brand's label falls below 4.5 : 1 by WCAG 2 (about 2.8 : 1 for Coil's blue), so this is a deliberate brand decision, not a default.

**Selection is a preset.** Coil is monochrome by default: the `selection` role is the neutral `pressed` wash under `foreground`. `CoilColors.fromSeed(selection: ...)` takes a `CoilSelection`, which derives the role once:

| Preset | `selection` role |
|---|---|
| `neutral` | the `pressed` wash under `foreground` (the default) |
| `brand` | the brand wash (brand at 14 %, dark 22 %) under `brandInk` |
| `inverse` | the `primary` role: `foreground` as a fill under the page color (white on black in dark) |
| `brandSolid` | the `brandFill` role |

The `mark` token follows the preset: `foreground` under `neutral` and `inverse`, the brand `ring` under `brand` and `brandSolid`. Components read `selection` and `mark` and never ask which preset made it; a selected item's label is `selection.on` and its secondary content `selection.onMuted`. The preset is stored (`selectionStyle`), so `copyWith(brand: ...)` derives it again, as it does `brandFill`. To change one part of an app, use `colors.withSelection(...)` in a nested theme, or override the token itself:

```dart
CoilTheme.override(
  transform: (t) => t.copyWith(
    colors: t.colors.withSelection(CoilSelection.brand),
  ),
  child: const BillingSettings(),
)
```

**A grey brand keeps the neutral selection.** Below Oklch chroma 0.03 (`CoilColors.brandChromaFloor`), a brand reads as grey: graphite and zinc (about 0.014), stone (0.010), and Tailwind's gray (0.027) fall under it; slate (0.046) and muted navies and teals sit over it. A grey wash under grey ink can only lower contrast, so for these brands `brand` and `brandSolid` fall back to the neutral selection. The brand button still fills with `brandFill`, and the switch and focus ring still use `ring`.

**Contrast floors.** Brand text and marks must show clearly on every surface a control sits on: levels 1 to 5 (page, card, popover, sheet, dialog). Levels 6 to 8 are rare stacking, and holding them would wash out the ink everywhere else. Under `accessible`:

- `brandInk` reaches **4.5 : 1** on the brand wash over each of those surfaces and on each bare surface. It moves in Oklch lightness only; a yellow darkens toward amber, not olive (`CoilColorMix.warmShadeHue`). Every `selection.on` reaches 4.5 : 1 on `selection.fill` over surfaces 1 to 5, for every preset.
- `ring` reaches **3 : 1** against those surfaces in both themes, as WCAG 1.4.11 requires of a control's marks. A brand that doesn't meet this floor is moved in Oklch lightness with chroma kept. In light mode it darkens: Coil's blue a little (`#6B97FF` → `#618DF4`), orange a little, and yellow to amber (never olive); green, purple, navy, and graphite already pass. In dark mode it lightens: navy and graphite, and purple slightly; blue, orange, green, and yellow already pass.

`brandInk`, `ring`, and the brand wash follow the brand-fill policy. In dark mode, the wash lifts a deep brand to Oklch lightness 0.5 and leans a yellow toward amber, since a thin brand over a dark page reads as a dark shade of it. Under `exact`, the ink and the ring are `brand`, and the wash is `brand` at 14 % (22 % in dark). High contrast forces the accessible values.

High contrast always uses the accessible fill. `copyWith(brand: ...)` derives `brandFill`, `ring`, `mark`, `accent`, `textSelection`, `brandInk`, and `selection` again unless you pass them too. Components read these tokens and never derive brand colors themselves.

Color mixes in the helpers use **Oklab** (`CoilColorMix.oklab`). For example, primary hover is `foreground` 90 % into `background` and pressed is 80 % (`CoilColorRole.solid`). sRGB lerps look visibly different, so don't use them.

**Recipes that stay recipes.** The elevation recipes (`shadow()`, `insetRing()`, `topHighlight()`, and the lit-control `CoilPlasticity` layers) and the drawer's veil are shaped by a level or an amount, not by a state. They keep their own constants and are not tokens. Fixed badge hues (`CoilBadgeColor.red`, `teal`, ...) are user-chosen colors, not theme tokens; their wash is one `CoilColorRole.wash` call, replaced with `CoilBadgeStyle.fill`.

### 2.5 High contrast

High contrast is driven by `MediaQuery.highContrastOf` and applied last (`CoilThemeData.highContrast()`):

- `border` 12 % → **40 %**, `borderFaint` → 24 %, and `borderStrong` → 70 %, so every hairline and field border is visible;
- `fillStrong` and `fillStrongHover` are mixed 70 % toward `foreground`, which makes the off track visible;
- the accessible brand tokens replace the theme's (`brandFill`, `brandInk`, `ring`, `selection`);
- the focus ring is darkened until it's ≥ 3 : 1 against the background, and it's 2 px wide;
- the checkbox draws a 1.5 px box around the checked tick, so all three states read in a 1-bit screenshot;
- pointer rows rest at `foreground`, not muted.

## 3. Type

**Font:** Coil bundles no font. `CoilThemeData.typography` is a `CoilTypography`: the roles below, as plain `TextStyle`s, for every tier and size step. Read them with `CoilTheme.textOf(context)`.

- **The default** is the platform's UI font: San Francisco on Apple platforms, Roboto on Android.
- **Tuned presets:** `CoilTypography.allo()` (the catalog's look) and `CoilTypography.inter()`. The app bundles the font itself, under the family the preset names. In debug builds, Coil reports a family that the app's font manifest doesn't declare, since Flutter would silently fall back to the platform font.
- **Any other font:** `CoilTypography.from(TextStyle(fontFamily: 'Brand'))` puts the scale on top of a base style. The base carries the family, axes, and features; each role adds its size, line height, and weight.

**Optical size follows the font size.** Every role sets `opsz` to its font size, as CSS `font-optical-sizing: auto` does, unless the base style sets `opsz`. Fonts without the axis ignore it. **Allo is the exception:** its axis runs 9–32 and its headline design tightens faster than Inter's, so `CoilTypography.allo` follows the size up to 14 and rises half as fast above (display 28 uses 21), and adds a little letter spacing (+0.005em at 13, +0.006em at 14–18, tapering to +0.002em at display). Every role then sets within about ±0.5% of Inter's width, which the scale was tuned on.

**Weights are plain `FontWeight`s.** A `FontWeight(550)` sets a variable font's `wght` axis, and `TextStyle.lerp` animates it. `CoilTextTheme.emphasis`, the title's weight, marks titles, selected items, and buttons:

| Weight | Value | Use |
|---|---|---|
| normal | 400 | body, resting labels |
| emphasis | 550 | titles, selected items, buttons |
| bold | 700 | display only |

**Leading** is CSS half-leading (`TextLeadingDistribution.even`). For Allo and Inter, whose vertical metrics are identical, this centers the cap height in the line box exactly, so labels are optically centered with no nudging. A label that looks off-center is a layout bug, and the ink-measurement test catches it.

**Color:** `CoilTheme.textOf` returns the roles in the foreground color. `text.muted`, `text.brand`, and `text.destructive` are the same roles in those colors: `Text('Synced', style: text.muted.caption)`.

### 3.1 Roles

| Role | Pointer | Pointer compact | Touch | Touch compact | Weight | Use |
|---|---|---|---|---|---|---|
| display | 28/34 | 24/30 | 28/34 | 28/34 | bold | page titles (DataTable title) |
| title | 16/22 | 14/20 | **17/22** | 16/22 | semibold | dialog, sheet, and card titles |
| subtitle | 14/20 | 13/18 | 16/22 | 15/20 | normal | chat bubbles, legends, command input |
| body | 13/20 | 12/18 | **16/22** | 14/20 | normal | controls, rows, paragraphs |
| field | 13/20 | 12/18 | **16/22** | 16/20 | normal | editable text (16 is iOS's no-zoom floor) |
| caption | 12/16 | 11/14 | 13/18 | 12/16 | normal | descriptions, group labels, tooltips, badges |
| micro | 11/14 | 11/14 | 11/14 | 11/14 | normal | counters, compact badges, key caps |

- **Why touch body is 16/22:** it keeps the pointer's text-to-height ratio (13 in 36 = 16 in 44 = 0.36), and Inter 16 reads like SF 17.
- Numbers that line up (calendar cells, times, table numbers, counters) use tabular figures: `style.tabular`.
- **Weight changes never reflow.** A label that turns semibold when selected reserves the semibold width with an invisible copy (the "ghost span").
- **Rows truncate with an ellipsis and never wrap**, except where a component says it wraps (Field labels, CheckboxGroup labels, Banner text).

## 4. Spacing and sizing

### 4.1 Tiers and steps

- **Tier** (`CoilTier`) is the size set.
  - It latches by platform: desktop OS → `pointer`, phone or tablet → `touch`.
  - `CoilAdaptiveScope(tier: ...)` or the theme can pin it. `CoilAdaptiveScope(platform: ...)` pins the platform itself for a subtree (a phone preview in a desktop window): the tier latches from it, and every per-platform convention in §9.2 follows it.
  - It never flips live. Whether something hovers or presses is decided by the kind of each pointer event, so a mouse on an iPad still hovers and a finger on a laptop presses.
- **Size step** (`CoilSize`) is `regular` or `compact`. Compact is one step denser, for toolbars, filter bars, sidebars, and tables. `CoilAdaptiveScope(size: ...)` sets it for a subtree.

### 4.2 The ladder (`CoilMetrics`)

| Token | Pointer | Pointer compact | Touch | Touch compact |
|---|---|---|---|---|
| `controlHeight` (min) | 36 | 28 | 44 | 36 |
| `minHitTarget` | 0 | 0 | 44 | 44 |
| vertical pad = (h − line) / 2 | 8 | 5 | 11 | 8 |
| `controlPaddingX` (fields, triggers, tabs) | 12 | 10 | 16 | 12 |
| `itemPaddingX` (rows in a popup) | 8 | 6 | 10 | 6 |
| `popupInset` (popup edge → rows) | 4 | 4 | 6 | 6 |
| `gap` (glyph ↔ label, neighbors) | 8 | 4 | 12 | 8 |
| `iconSize` | 16 | 14 | 20 | 16 |
| `buttonPaddingX` / next to icon | 16 / 12 | 12 / 8 | 20 / 16 | 16 / 12 |
| `buttonGap` | 6 | 4 | 8 | 6 |
| `checkboxSize` / radius / glyph | 16 / 5 / 18 | 14 / 4 / 16 | 20 / 6 / 22 | 18 / 5 / 20 |
| switch track / thumb | 34×20 / 16 | 28×16 / 12 | 44×26 / 22 | 36×22 / 18 |
| `segmentPadding` | 4 | 2 | 4 | 2 |
| `triggerMinWidth` | 160 | 160 | 160 | 160 |

**The alignment rule:** `controlPaddingX = popupInset + itemPaddingX` (12 = 4 + 8, 10 = 4 + 6, 16 = 6 + 10, 12 = 6 + 6). A popover's row text therefore starts exactly where its trigger's text starts.

### 4.3 Layout spacing

| | Pointer | Touch |
|---|---|---|
| Page gutter (phone) | — | 16 |
| Page gutter (desktop content) | 24 | 24 |
| Label → control | 6 | 6 |
| Control → description / error | 4 | 6 |
| Field → field | 12 | 16 |
| Section → section | 24 | 32 |
| Dialog / card padding | 24 / 16 | 20 / 16 |
| Sheet edges | — | flush with the bottom and sides; content clears the safe area |

Spacing values come from {2, 4, 6, 8, 10, 12, 16, 20, 24, 32, 48}. If a value isn't in that set, it needs a reason in the code.

## 5. Shape

**Superellipses only.** Every rounded shape is a `RoundedSuperellipseBorder` / `ClipRSuperellipse` / `drawRSuperellipse`: pills (radius = height / 2), focus rings, and merged runs included. An architecture test fails on `RRect`, `ClipRRect`, `RoundedRectangleBorder`, `StadiumBorder`, and rounded `BoxDecoration`.

**Shape family** (`CoilShape`, theme-wide):

`CoilShape` resolves per tier (`CoilShape.radii(tier)`, `CoilTheme.radiiOf(context)`): touch controls are taller, so their corners grow to keep the same proportions. Pointer values are unchanged.

| | item (controls, rows, fills) | container (popovers, sheets, cards, groups) | focus ring |
|---|---|---|---|
| `rounded` (default), pointer | 8 | 12 | 10 |
| `rounded`, touch | 10 | 16 | 12 |
| `pill`, pointer | height / 2 (rows 20) | 24 | item + 2 |
| `pill`, touch | height / 2 (rows 22) | 28 | item + 2 |
| `sharp` | 1 | 1 | 3 |

Popups cap `pill` at `rounded`: a pill-shaped menu row looks like a button.

**Nesting:** outer radius = inner radius + the inset between them (`CoilRadii.concentric`; `CoilShape.nested` goes the other way).

- **Count the radius that's drawn.** A superellipse draws a radius past half its shorter side as half of it, so under `pill` a 28 px button has 14 px corners, not 20. Pass the inner shape's height (`innerExtent`) and the container follows the pill: a composer 8 px around that button is 14 + 8 = **22**, not 12 (a corner sharper than the button) or 28.
- **The inset is visual.** A compact button on touch is 36 inside a 44 hit box, so it sits 4 farther in than its layout slot.
- **Tall containers keep the concentric corner.** A composer that grows to ten lines keeps its 22: a pill-shaped box stops making sense once it's taller than a row.
- **A corner control takes the nested radius.** A ghost ✕ 8 in from a 12 card corner hovers at 12 − 8 = 4. Where that's more than a round button has (`pill`), the button moves in until its round end shares the corner's center.
- **`sharp` nests square.** A family whose containers are no rounder than its items gets its container radius back: a square button in a near-square frame, never a rounded one.
- Popover = row radius + `popupInset`: 8 + 4 = **12** pointer, 10 + 6 = **16** touch; under `pill` the rows are pills, so 18 + 4 = **22** pointer and 22 + 6 = **28** touch. A sheet's top corners are a superellipse of the glass sheet's 36 (`CoilSheetRoute.glassRadius`, scaled by container / 16 for tighter shapes, so `sharp` is near square).
- The focus ring sits 2 px outside, so it's item + 2.
- A number-stepper button 4 px inside an input has radius item − 4, and so does a button in an input's slot (`CoilInputSlotScope.radiusFor`, which counts the field's corner as drawn: under `pill` a compact button in a 36 field is 18 − 4 = 14, itself a pill).
- Every corner gap is even.

**Merged selection runs** round only their outer corners, at the item radius.

## 6. Elevation and borders

- **Hairline:** 1 px `border` (`foreground` @ 12 %, 40 % in high contrast). The checkbox and radio use 1.5 px.
- **Surface N pairs with shadow N** (`CoilColors.shadow(n)`):
  - Light: a 1 px `shadowColor` ring plus stacked drops (1, 3, 6, 12, 24, 48, 96 px; spread = −offset / 2) at black 6 %. Surfaces are white from level 3.
  - Dark: an outer black ring from level 3 (12 % + 2 % per level) and drops at black 18 %. Inside the shape, `insetRing(n)` draws a white ring at 2 % (levels 1–3), 4 % (4–5), or 6 % (6–8), and `topHighlight(n)` draws a 1 px white line along the top edge at 1 % (level 2), 2 % (3–4), 4 % (5–6), or 6 % (7–8). Don't skip them; they separate dark surfaces.
  - **Blur:** the recipes use CSS blur. A CSS blur of `B` has sigma `B / 2`, so `shadow()` converts it for Flutter's `BoxShadow` (the 1 px drop becomes a hard edge).
- **`CoilSurface`** paints all of this on a superellipse and tells its children their level: `min(ambient + offset, 8)`, with offset 2 for popovers, menus, and sheets and 4 for dialogs. A popover in a dialog is level 7. `shadowLevel` pins the shadow weight while the fill follows the level. `CoilSurface.scope` sets the level without painting, for a widget that paints its own surface, such as a card.
- **Every surface takes its level from the one it sits on.** Never hard-code a level: the numbers below are what each surface gets on the page.
- **Uses:** popover surface 3 / shadow 3; sheet surface 3 / shadow 3 (only its ring and, in dark, the inner ring and top highlight show along its top edge); submenu 5 / 3 (a popover over its menu); card 3 / 3 in light and 2 with a hairline in dark (two steps up in light, one in dark); dialog 5 / 5; tooltip inverted (`foreground` fill, `background` text, no shadow).
- **Scrim:** sheets, dialogs, and drawers that slide over the page use the `scrim` color token, black 20 % (light) / 30 % (dark) (`CoilColors.scrim`). Nothing blurs the page. The phone drawer revealed from behind veils the page instead: in light it lightens it (the top surface, white, at 35 %), so the page recedes into haze; in dark it dims it (black 15 %), since a lighter page there would read as raised (`CoilDrawerLook.behindScrim`).
- **No borders between rows.** Separators exist only as `role=separator` dividers in menus (between groups and before destructive items), Field separators, and table cell rules.

### 6.1 Plasticity

Controls can optionally render subtle top-down lighting through `CoilThemeData.plasticity`, configured with `CoilPlasticity(amount: ...)` from `0` to `1`.

- **One amount, three checkpoints:** `0` (`CoilPlasticity.flat`, the default) paints nothing and leaves component decorations untouched; `0.5` (`CoilPlasticity.subtle`) applies the default tuned lighting; `1` gives a slightly brighter top rim and edge and a slightly stronger sheen, with the same shadows and wells. Values in between interpolate. There are no other presets and no per-ingredient knobs.
- **Light from above.** Each shape has a role (`CoilReliefRole`): `raised` and `filled` controls (buttons, thumbs, the select trigger, an active switch) catch light on the top edge and cast a shadow below; `recessed` wells (checkbox, radio, an off switch) and `field`s are shaded at the top and lit at the bottom. `quiet` buttons (tertiary, ghost) and slider `track`s are never lit. Containers (cards, popovers, dialogs) have no role and are never lit. Shadows paint outside the shape only, so a see-through fill never shows its own.
- **Resolved per role and brightness** into a `CoilRelief` (a gradient edge, top and bottom rims, a sheen, and the drop shadows) with `CoilTheme.reliefOf(context, role)`, and painted by `CoilRelief.decorate` on a superellipse. One setting reads consistently on white, black, gray, red, and blue fills.
- **Saturated fills keep their color** (`CoilRelief.tintedOver`, used by the brand button): the white and black layers become the opaque colors they would blend to, at the same Oklab lightness but in the fill's chroma and hue, so a blue's highlights don't grey and an orange's don't drift toward yellow. Shades of yellow-to-lime hues lean up to 25° toward orange (`CoilColorMix.warmShadeHue`), producing amber instead of olive, and the drop shadow takes the fill's hue.
- **What you press is lit evenly:** the primary (black or white fill), secondary (gray tint), and destructive (red tint) buttons read equally lit in light and dark. Raised controls are at 0.78 and filled ones at 0.8 of the recipe, wells at 0.35, and fields at 0.2.
- **States:** hover brightens the light, a press flattens it and moves the shade to the top edge (the control sinks in), halfway in both cases, and a disabled control is flat.
- **Selection indicators are never lit** (the tabs pill, toggle-group segments, merged selection blocks): they mark the current item rather than acting as pressable controls.
- **Not on raised surfaces.** Controls on a card, popover, menu, dialog, or sheet are flat: `CoilSurface` places a `CoilPlasticityScope(elevated: true)` above the plasticity's `flattenAbove` level (1, the page, by default; 3 also lights controls on a card or a popover opened from the page), and `CoilTheme.of` reads a flat plasticity inside it. A component style's `plasticity`, or `CoilPlasticityScope(elevated: false)`, lights them anyway.

## 7. Motion

### 7.1 Tokens (`CoilMotion`, springs only)

| Token | Default (`CupertinoMotion`) | Moves |
|---|---|---|
| `quick` / `quickExit` | 70 ms / 60 ms, no bounce | hover highlight glide, press collapse, focus-ring travel, chevron rotate, tooltip and chip enter, switch squish, popover open/close on the pointer tier |
| `standard` / `standardExit` | 120 ms / 100 ms, no bounce | indicators that must land: tab pill, switch thumb, radio selected fill, merge/split, popover open/close on the touch tier, collapse heights, month snapping, drawer, slider thumb settle, a floating panel settling after a swipe, list reorder |
| `gentle` / `gentleExit` | 220 ms, no bounce / 180 ms | large surfaces: sheets (`gentle` both ways), dialogs, floating panels (§13.6), full-screen pages, sidebar rail open/close, Banner appear |
| `fade` / `fadeExit` | 120 ms / 90 ms, no bounce | opacity and color: label colors, tints, rings fading, check and dash drawing, scrollbar visibility |

Two durations sit next to the springs:

- `minPressDuration` (90 ms): a quick tap still shows its press.
- `acknowledgeDuration` (300 ms): a picked row stays visible this long before the list closes. Meanwhile the list ignores the pointer and the keys: the highlight stays on the picked row, and nothing else can be picked. The page doesn't wait for it: from the pick, a popover captures nothing outside itself, as if it were already closing. Taps, drags, scrolls, hover, and right-clicks outside reach the page at once (a tap doesn't need a second one), focus goes back to where it was when the popover opened, and Escape and back act on the page (`CoilPopupHandle.release`). A sheet stays modal until it closes.
- `stagger` (60 ms): the delay between siblings that arrive in turn (Reveal). Zero under reduced motion.
- Spinner lap: 1 s. Skeleton grace: 160 ms. Skeleton pulse: 2 s.

Named holds that aren't tokens:

- **Copy result hold (InputCopy, every copy affordance):** 2 s after the last copy.
- **Tooltip timing:** 200 ms delay, 300 ms group skip-delay.

### 7.2 Rules

- **The bigger the thing, the softer the spring.** No component invents a duration.
- **Exits are tighter springs, never curves**, so a reversed transition keeps its velocity. Enter always outlasts exit.
- **Overlays enter with the blur-fade** (`CoilBlurFade`): opacity 0 → 1, blur 1.5 → 0 (`CoilBlurFade.defaultBlur`, a hint of softness rather than a smear), scale 0.96 → 1, plus a 4 px slide from the resolved side (popovers, tooltips). Exits run it in reverse on the exit token.
- **Popovers follow the tier.** Pointer popovers open on `quick` and close on `quickExit`. Touch popovers are bigger and open under a finger, so they use `standard` / `standardExit`. The tier comes from `CoilTheme.tierOf`, not the platform.
- **Scale an image, not the text.** While an overlay scales or slides, its content is drawn at rest size and the result is resampled (a matrix image filter, medium quality). Text drawn under an animated scale is re-rasterized every frame, and Impeller snaps each glyph to the pixel grid on its own, so letters jitter. At rest the content paints directly.
- **Gestures hand off their velocity:**
  - a sheet drag, floating-panel swipe, drawer drag, or switch flick releases into its spring with the fling velocity;
  - a switch decides by the projected position `x + v · 0.1 s`; a floating panel by where friction would coast it (§13.6);
  - sliders don't fling: the value never coasts.
- **Snap on reflow.** A highlight, selected pill, or active background springs when its *target* changes, and snaps when the target only moved because of layout.
- **A component resizes itself on content, and follows its room at once.** When a component's own content or state changes, the component springs to its new size inside itself (`standard` growing, `standardExit` shrinking, content fading on `fade` / `fadeExit`): a label gets longer, a message arrives, a count gains a digit. When the incoming constraints change (a window resize, the text scale, a parent's width) it relayouts on that frame, with no animation, so a dragged window never lags. Two primitives do it:
  - `CoilPresentSlot` is an optional part (an error, a description, a spinner, a trailing icon) with a 0 to 1 presence. Its layout contribution is its extent *plus the gap attached to it*, scaled by the presence, so a gap a `Column`'s `spacing` couldn't animate goes with the part. The content blur-fades on the same presence, stays mounted with its last child while it leaves (out of focus and semantics), and is never stretched.
  - `CoilSizeSwitcher` (Coil's tokens and blur fade over `motor_widgets`' `MotionSizeSwitcher(immediateResize: true)`) cross-fades keyed content and springs a box from its old size to the child's new one, keeping velocity when retargeted; `MotionSize` snaps, dropping any spring, when its constraints (or the text scale) change the child's size.

  Under reduced motion the room and the size jump and the content only fades. `Motion.instant` on the component's track turns either off.
- **Height collapses** (Accordion, groups, ThinkingSteps, Banner rows) animate a 0..1 height factor on `standard`. Opacity leads on `fade`, so content dissolves instead of being sliced. A child resizing inside an open region is instant.
- **No idle tickers.** Nothing animates at rest. The loops are spinners, the Skeleton pulse, and the ThinkingIndicator's word cycle. Reduced motion stops the first two and turns the word cycle into a crossfade.
- **Frame rate is the app's call.** Springs tick every frame by default. Wrap Coil components in a `TickerRateScope` (e.g. `TickerRate.fps(30)`) to run all of Coil's motion at a fixed rate, saving frame work on 120 Hz screens and for low-priority motion. Reduced motion still applies.

### 7.3 Customizing

- Tokens are runtime theme data. Set them app-wide on `CoilThemeData.motion`, per subtree with `CoilTheme.override`, or per instance with a component's `motion` parameter.
- Multi-part components expose typed tracks, such as `CoilSwitchTrack.thumb`, `.squish`, and `.tint`. Their springs belong to the component's style, next to the rest of its look: set them app-wide or per subtree with `CoilThemeData.withComponentStyle(CoilSwitchStyle(motions: {CoilSwitchTrack.thumb: …}))`, per instance with `style`, or per instance directly with `motions: {.thumb: …}`.
- A component's `motions` wins, then its style (its `style` merged over the theme's entry, key by key), then the tokens.
- Components read the motion on every animation, so a change applies to the next animation.

### 7.4 Reduced motion

Reduced motion (`MediaQuery.disableAnimations`) is applied last:

- spatial tokens become `Motion.instant()`;
- `fade` / `fadeExit` stay, so opacity and color still transition (fewer and gentler, not none);
- overlays fade only, with no blur, scale, or slide;
- `stagger` becomes zero, so revealed siblings fade in together;
- icon presences (§11) land at once: a checkbox tick or a select check appears complete, and swapped icons (the copy feedback) trade places without crossing. Coil's copy check still draws itself in on `fade` inside its presence;
- loops (spinners, Skeleton pulse) stop. The ThinkingIndicator keeps its word cycle as a crossfade (§14.4), because the changing word is the content;
- the holds stay.

## 8. Interaction

### 8.1 States per modality

| State | Mouse / trackpad / hovering pen | Touch | Keyboard |
|---|---|---|---|
| **Hover** | `hover` fill, or the gliding highlight in lists; muted → foreground label; icon weight 400 → 533 | never | — |
| **Press** | buttons collapse 1 px per side; rows show no extra fill (the highlight is already there) | `pressed` fill on touch-down. Inside scrollables it waits `kPressTimeout` (100 ms); it clears on up, cancel, scroll start, or a slide past 18 px; it shows for at least 90 ms | Space/Enter: the same pressed look while the key is held |
| **Focus-visible** | no ring after a click | no ring after a tap | 1 px `ring` ring 2 px outside, radius + 2; shows only while the keyboard is the last input (`CoilInputModality`) |
| **Selected** | `selection.fill`, `selection.on`, semibold | same | same |
| **Disabled** | 50 % opacity, no hover, skipped by arrows | 40 % on touch rows | skipped |

Text fields are the exception: they show their focus border (`foreground` @ 40 %) however they were focused.

**No sticky states.** Nothing stays lit where a finger lifted.

**Cursor: the arrow over controls.** That's the desktop convention, so buttons, rows, toggles, and cards show the arrow. `CoilThemeData.controlCursor` changes it for every control (`SystemMouseCursors.click` for the web's pointing hand). Links (breadcrumb crumbs) always point, text shows the I-beam, and a disabled control keeps the cursor beneath it.

**States come from events.** `CoilInteractionDetector` writes hover, press, and focus into its `WidgetStatesController` only from pointer, focus, and input-modality events, never while building. So a widget that listens to the controller can sit above the detector. Disabled is configuration, so the controller never holds it. The visuals combine the controller with `enabled` through `CoilInteractionDetector.statesFor`: a disabled control drops a hover it had, and gets it back if it's enabled again under the same pointer.

**Touch rows rest at full foreground.** The muted → foreground fade means "the pointer is here", which a finger can't express.

### 8.2 The gliding highlight

- **One highlight per list or sidebar** (`CoilHoverHighlight` / `CoilHoverRegion` + `CoilHoverItem`). It glides between rows on `quick` (`quickExit` when leaving) and fades on `fade`. `CoilHoverHighlight` works standalone (creating its own region) and `CoilHoverItem` allocates a unique ID when `index` is omitted, so separate groups and custom sections share one highlight without colliding.
- **Match hover to the click target.** Menus and custom regions use direct hits and a 4 px seam hold. Sidebars and card groups use `nearest: true` to share wider gaps between enabled neighbors. Protect independent controls with `CoilHoverExclude`. Calendar grids light the whole clickable cell but never route a disabled date to a neighbor. Input groups share hover across gaps without routing clicks. See [hover rules](doc/hover.md).
- **It starts fresh after empty space.** When the pointer re-enters a list, the highlight fades in at the row instead of sliding over from where it last was.
- **Keyboard focus moves it too:** arrows move the active item, and the highlight follows (unless a component keeps focus on a ring).
- **On touch it isn't a highlight.** It becomes the press fill in place: it never travels between taps and never stays.

### 8.3 The active item

Lists keep an **active item** separate from focus and hover (like `aria-activedescendant`):

- hover, the arrow keys, and typeahead move it;
- Enter, Space, and the soft keyboard's Search key act on it;
- in search and combobox lists, completed taps move it too.

**Typeahead:** a 1 s buffer, prefix-matched on each item's `searchText`, searching from the active item and skipping disabled rows. Options, actions and submenus default to the visible text of `Text` or `RichText`; give a custom label a `searchText`. A combobox uses that same text in its editor.

### 8.4 Merged selection

- Adjacent selected rows (or segments) share one `selection.fill` block with only its outer corners rounded.
- Selecting the row between two runs **merges** them: the edges converge on the bridging row and the inner corners stay round until the halves meet.
- Deselecting a row inside a run **splits** it: it snaps to the seam, then the halves diverge.
- Both run on `standard`.
- **Used by:** CheckboxGroup, ToggleGroup, multi-select lists, Combobox (multi), the Calendar range band, Sidebar multi-select, and DataTable selection.
- In a popup the block is inset `popupInset`, so it's concentric with the panel.

### 8.5 Press collapse

- A filled button draws its fill 1 px inside its bounds plus a 1 px spread in the same color.
- Pressing collapses the spread, so the fill shrinks exactly 1 px per side at any width, on `quick`.
- There's **no scale**, on any platform.

### 8.6 Haptics (theme field, platform defaults)

| Event | iOS | Android | Desktop |
|---|---|---|---|
| Toggle flips (switch, checkbox), segment change | `selectionClick` | none | none |
| Pick in a sheet | `selectionClick` | none | none |
| Long-press menu opens | `mediumImpact` | `Feedback.forLongPress` | — |
| Sheet snaps to a detent | `lightImpact` | none | — |
| Copy succeeds (InputCopy) | `selectionClick` | `selectionClick` | none |
| Stepped slider moves to another step | `selectionClick` | `selectionClick` | none |

The table is `CoilHaptics.platform`. Set `CoilThemeData.haptics` to remap events, or to `CoilHaptics.none` to turn them off. Components play them with `CoilHaptics.play(context, event)`.

## 9. Adaptivity

### 9.1 Presentation: popover, sheet, or floating panel

The presentation is decided **when an overlay opens**. An open overlay never morphs. First match wins:

1. The component's `presentation` override.
2. `CoilAdaptiveScope(presentation: ...)`.
3. **Touch tier and the window's shorter side < 600 (a phone in either orientation) → the phone rule:**
   - **floating panel** (§13.6, swiped away sideways or down) if the overlay is a combobox or the command menu, or has search: top-anchored, and its height doesn't follow the results, so the field never jumps; or a date/time picker: centered, hugging its calendar;
   - **sheet** if it is multi-select, has submenus nested 2 or more levels deep, or has more than 8 items;
   - otherwise an **anchored touch popover**.
4. Otherwise a popover.

The decision uses the window's size, not the platform: an iPad in a 320-wide split view is a phone, and so is a phone held in landscape, wide but short.

### 9.2 Platform conventions

| | iOS / iPadOS | Android | macOS / Windows / Linux | Web |
|---|---|---|---|---|
| Context menu | long-press 500 ms | long-press 500 ms | right-click, Ctrl-click (macOS), Shift+F10, Menu key | as the input in use; our long-press on touch |
| Tooltips | hover only (trackpad, Pencil); none for touch | long-press on icon-only buttons | hover / focus | hover / focus |
| Scroll | the app's `ScrollBehavior` (physics, overscroll, drag devices); Coil's overlay bar | the app's `ScrollBehavior`; Coil's overlay bar | the app's `ScrollBehavior`; thin Coil bar that widens on hover | the app's `ScrollBehavior` |
| Text selection | system edit menu (`SystemContextMenu`), Cupertino handles | Material handles and toolbar | Coil-styled right-click menu | browser menu |
| Back | edge swipe pops routes | system / predictive back dismisses the top overlay | Esc | Esc / browser back |
| Modifier glyphs | ⌘ ⌥ ⇧ ⌃ | Ctrl Alt Shift | ⌘ on macOS, Ctrl elsewhere | by OS |
| Hit target | 44 | 44 (no 48 px Android hit box: Flutter has no hit slop, and a larger hit area without a larger layout needs a custom hit-test override) | — | per tier |

Coil sets no scroll behavior of its own. Physics, overscroll, and which pointers drag content are whatever the app's ambient `ScrollBehavior` specifies (Flutter's platform defaults unless the app sets one with `ScrollConfiguration`), so a Coil list scrolls like every other list in the app. Where Coil draws its own scrollbar (`CoilScrollbar`, in a scroll area and a menu), it turns off only the ambient behavior's scrollbar, with `copyWith(scrollbars: false)`.

Coil never draws Cupertino or Material chrome. Platform pieces come in only where they're genuinely native: the edit menu, selection handles, and the keyboard. They're used only inside `CoilTextFieldCore`.

**Drawers open by dragging the page, not an edge strip.** On touch, a horizontal drag anywhere on the page opens the sidebar drawer; horizontal scrollables keep their drags and hand over only when a drag starts at their edge. Once a drag moves the drawer, the drawer keeps it both ways, the way a sheet dragged down keeps a drag back up: the scrollable takes over again only when the drawer is back where the drag found it. On a route iOS can swipe back, the start-side drawer leaves that swipe to the route and only closes by drag (the end side still opens). Apps can turn drag-to-open off per scaffold. Page content with its own drags (a map, a canvas, a draggable card) is wrapped in `ExcludeScrollDrag`.

### 9.2.1 Keyboard shortcuts

Coil's keys are Flutter shortcuts: each widget maps keys to an `Intent` in `Shortcuts` and handles it in `Actions`. There is no raw key handling except typeahead, which needs typed characters, and the input-modality tracker, which only listens.

- **Intents an app may want to change are public and replaceable:** `CoilDismissIntent` (Escape closes the focused popover, menu, select list, combobox list, tooltip, or drawer panel) and the slider's `CoilSliderStepIntent` and `CoilSliderLimitIntent`. Coil registers its own action for them with `CoilDefaultAction`; an app's enabled `Actions` entry for the intent anywhere above the widget replaces it, nested popups included. A disabled entry leaves Coil's default in place.
- **Everything else is private** (list movement, table keys, keyboard scrolling): an app changes those by ejecting the component.
- **Flutter's intents only where Coil's action is the nearest one** (`ActivateIntent` on a control and in a list, `NextFocusIntent` for Tab out of a menu). Coil doesn't reuse `DismissIntent`, `ScrollIntent`, or `DirectionalFocusIntent`: text fields, routes, and `WidgetsApp` already have actions for those, and an action lookup starts at the focused widget, so theirs would answer for Coil's keys or shadow them.
- **Modifiers follow the platform:** ⌘ on Apple platforms, Ctrl elsewhere. Character shortcuts use `CharacterActivator`, which follows the keyboard layout. App-wide shortcuts, such as ⌘K for the command menu, belong to the app, in `Shortcuts` at its root or `ShortcutRegistry`.

### 9.3 Every overlay

- Dismiss with Esc, a scrim or outside tap, system back, and drag (a sheet down, a floating panel sideways or down).
- Focus returns to the trigger.
- The payload survives the exit animation.
- `open()` resolves once, with a reason.
- A search field in a floating panel is autofocused with the keyboard up: typing is the primary action, and the panel sits above the keyboard so the keyboard doesn't cover the list. (Overlays without a search field, such as a date picker, don't autofocus a text input.)

## 10. Accessibility floor

Every component ships with all of these. They're required to call it done.

- **Text scaling** up to 2×, checked at 1, 1.5, and 2. Rows and controls grow, and icons scale through `IconThemeData.applyTextScaling`. Gaps and paddings don't scale.
- **High contrast** (§2.5) and **bold text** (`MediaQuery.boldTextOf`: normal → semibold).
- **Contrast:**
  - body text ≥ 4.5 : 1;
  - muted text on its surface ≥ 4.5 : 1 for content, 3 : 1 for placeholders;
  - focus ring ≥ 3 : 1;
  - the switch-off track ≥ 3 : 1 against its surface in high contrast.
- **Hit targets** ≥ 44 on touch, on every platform, Android included. The box that receives taps is the control's layout box (`minHitTarget` pads it out), never a hit-test override. A control inside a row that's already the target shrink-wraps (`CoilTapTargetSize.shrinkWrap`).
- **Semantics:** correct roles (button, checkbox, mixed, switch/toggled, radio in a mutually exclusive group, slider/adjustable, menu/menuItem, tab, textField, header, table/row/cell), names, and states. Rows merge their parts into one node.
- **Live regions:** Banner (polite; assertive for destructive), copy results, command and combobox result counts, Field errors.
- **Keyboard:** everything reachable and operable, with the patterns in §14. Arrow and Enter interception respects IME composition (`value.composing`).
- **RTL:** layouts mirror, and directional glyphs (chevrons, arrows) flip. Progress and slider direction follow `Directionality`.
- **Reduced motion** (§7.4).
- No information lives only in hover or only in a tooltip.

## 11. Iconography

- **Coil bundles no icon set.** Icon slots take any `Widget` and are styled by Flutter's `IconTheme`:
  - `size` = `iconSize` for the tier;
  - `color` = the label's current color;
  - `weight` = 400 at rest, 533 when hovered or active (`CoilIconWeight`, the 1.5 → 2 stroke);
  - `applyTextScaling: true`.
- Variable icon fonts read `weight` directly. Stroke icons scale their stroke by `1.5 · weight / 400`. A set with one static font per stroke picks its font by `weight`; a filled set loses the cue.
- **Glyphs Coil draws** are icons with a role, named for what they mean: `check`, `dash`, `copy`, `failed`, `close`, `alert`, `chevronStart`, `chevronEnd`, `chevronDown`, `chevronUp`, `send`, `stop`, `increment`, and `decrement` (`CoilIconRole`). Each is a field of `CoilIcons`, the theme's role map (`CoilThemeData.icons`), so an app can swap Coil's glyphs for its own icon set app-wide, even where a component has no slot (calendar arrows, the sheet's close button). Precedence: a component's slot (`checkmark`, `indicator`, `dismissIcon`, `separator`, `glyphBuilder`, …), then the theme's entry, then Coil's drawn glyph (`CoilDrawnGlyph`: a 24-unit grid, round caps, the stroke following `weight`; the select trigger's chevron keeps a fixed 2). Icons are plain widgets in the slot's `IconTheme`, never `IconData`, and a custom icon sits where Coil's glyph sat, at the same size and center. [doc/icons.md](doc/icons.md) lists where each role shows and includes complete Lucide and Material Symbols sets.
- **Direction:** Coil's `chevronStart` and `chevronEnd` mirror in RTL. A custom icon mirrors itself (`matchTextDirection: true`).
- **Animated icons:** where Coil animates an icon in, out, or into another (checkbox tick and dash, select and question-row check, the copy feedback), it wraps it in a `CoilIconPresence`: an `Animation<double>` from 0 when absent to 1 when fully visible, clamped (a bounce belongs outside the icon), running on the component's motion tokens and jumping to its end under reduced motion. An icon that reads it (`CoilIconPresence.maybeOf`) animates itself, as Coil's tick does by drawing in; any other gets Coil's fallback (a fade and scale from 80 %), applied when it paints. A swap is two presences crossing. Coil's own glyphs keep their look: the tick and dash draw in, while the copy feedback blur-fades. Morphs between two shapes and a linear-progress contract are out of scope.
- **Not icons:** the spinner (it loops; `loadingIndicator` replaces it), the radio dot, and the thinking steps' dots are drawn and aren't roles.
- **Icons are optional decoration.** Never put meaning only in an icon: icon-only buttons need `semanticLabel`, on the button or, where the component takes it from its icon (a chat message's actions), on the icon. `CoilIcon` takes one, as `Icon` does; without it the icon is left out of semantics.

## 12. Writing

- **Labels are short verbs or nouns in sentence case:** "New file", "Save changes", "Delete project". No Title Case and no trailing punctuation.
- **Buttons say what happens:** "Delete project", not "OK". A destructive confirm repeats the verb from the title.
- **Menus:**
  - verbs for actions, nouns for choices;
  - no ellipsis unless the item opens a dialog that asks for more ("Rename…");
  - destructive items go last, after a separator.
- **Placeholders are examples or hints, never labels.** A field always has a label (`labelHidden` only for an obvious inline search).
- **Errors** say what to do: "Enter an email address like ada@example.com". No "Invalid input".
- **Descriptions** are one sentence, without "This field…".
- **Empty states** say what's missing and offer the next action: "No results for 'xyz'" plus a "Clear search" action.
- **Times and dates** use the locale (`intl`), 12/24 h from `MediaQuery.alwaysUse24HourFormat`. The default text is "2:30 PM" (no leading zero, a no-break space so AM / PM never wraps alone, uppercase) or "14:30"; `CoilCalendarLabels` summary and date callbacks get `use24HourFormat`. Ranges use an en dash ("Nov 13 – 15").
- Keep labels short enough to fit 160 at body size. If a label truncates, the full text must be reachable another way (menu, semantics).

## 13. Shared anatomy

### 13.1 Row (menus, selects, lists, groups)

```
| inset | pad | [leading] gap | label                 | gap [trailing] | pad | inset |
                              | description (caption) |
```

| | Pointer | Pointer compact | Touch | Touch compact |
|---|---|---|---|---|
| Min height, one line | 36 | 28 | 44 | 36 (44 hit) |
| Min height, two lines (label + description) | 52 | 40 | 60 | 52 |
| Leading glyph | 16 | 14 | 20 | 16 |
| Avatar / tile in two-line rows | 24 | 20 | 32 | 24 |
| Trailing slot | check, value (muted), chevron, shortcut caps (pointer only), badge | same | same, no shortcut caps | same |

- Label colors: pointer rows rest at `mutedForeground` and turn `foreground` when lit, selected, or checked. Touch rows rest at `foreground`.
- The trailing check is the text color (`foreground`) in menus, popovers, and sheets, never `brand`.
- **No separators between rows.** A check slot keeps its width when empty.
- A trailing check means single choice. A leading checkbox means a standalone checklist (CheckboxGroup). A merged fill plus a check means multi-select in a menu.

### 13.2 Popup surface

- Surface 3 / shadow 3; radius = container (item + `popupInset`: 12 pointer, 16 touch); inset `popupInset`.
- Width ≥ the trigger's (menus default to 288 pointer, `max(trigger, 220)` touch).
- Max height `min(480, available)` for menus, 300 for pointer selects; touch popovers are uncapped (≤ 8 rows).
- 6 px from the anchor; flips to the side with room; 8 px from window edges.
- Enter with the blur-fade from the resolved side: `quick` / `quickExit` on pointer, `standard` / `standardExit` on touch (§7.2).
- Lists scroll inside a ScrollArea with 32 px edge fades.

### 13.3 Sheet

- Coil's sheet (`CoilSheetRoute`) builds on `stupid_simple_sheet`'s plain route (`StupidSimpleSheetRoute`), which provides drag dismissal, scroll handoff, and keyboard insets: flush with the bottom edge, full width up to 560 (centered in wider windows), and top capped at the top safe area or 5 % of the height, whichever is larger.
- It dims the page with the `scrim` token (20 % light, 30 % dark) and doesn't blur it. A sheet opened from a sheet slides over it with its own scrim while the one below stays put.
- Surface: `CoilSurface` two levels above the opener (3 from the page) with its shadow, in a `RoundedSuperellipseBorder` whose top corners use the glass sheet's 36 radius (§5), clipping the content. Content clears the home indicator and any side insets that reach it.
- It rides on the keyboard so fields inside stay visible above it.
- No grabber: the sheet drags anywhere.
- **Configuration** (`CoilSheetRoute`, passed through `CoilModalRoute`, `CoilModalPage`, `showCoilModal`, and `showCoilDialog` when presenting a sheet; types are re-exported from `coil`):
  - `snappingConfig`: resting stops (defaults to `SheetSnappingConfig.full`, a single fully open stop; a `[0.5, 1.0]` config with `initialSnap` opens at half and settles at either stop, or closes below the first).
  - `dragHandoff`: when scrolling content hands its drag to the sheet (defaults to `gestureStart`; `continuous` also hands off once the same drag reaches the top).
  - `dismissalMode`: how the sheet leaves (defaults to `slide`; `shrink` shrinks it from the top so a pinned footer stays on screen at a lower stop).
  - `draggable` (default `true`) and `backgroundSnapshotMode` (default `never`).
  - Use `StupidSimpleSheetController.maybeOf(context)` to move the sheet from code. Keyboard riding, the theme's scrim, and `gentle` motion stay fixed (only `motion` overrides the spring).
- **Header** (`CoilSheetPanel`): one line holding an optional title and the close button, 44 tall (the touch control height), centered vertically on the top corner's center (36 down for the default shape via `CoilSheetPanel.headerCenterOf`, spanning 14–58). With neither a title nor a close button, there is no header and content starts 12 down (`CoilSheetPanel.topGap`).
- **Close button** (`CoilSheetCloseButton`, the panel's `close` slot, shown by default):
  - **Look:** a round 36 button (touch compact control height) with a 16 ✕ at stroke 2, secondary fill (`secondary.hover` on hover, 1 px press collapse), inside a 44 hit target.
  - **Placement and scaling:** centered on the corner's center (36, 36 for the default shape) so it sits concentric inside the 36 corner, 18 from the top and side edges (`CoilShape.nested(36, 18)`). Tighter corners (`sharp`) keep it 12 from the edges. It scales with text like its glyph (52 at 2×, still 12 from the edges).
  - **Behavior:** pops the route via `Navigator.maybePop` (so `PopScope` can intercept it), is labeled "Close" for screen readers, supports Tab, Enter, and Space, and plays no haptic (consistent with Coil's buttons and platform close buttons).
  - **Customization:** automatically hidden on non-dismissible routes. Pass `close: null` to omit it, or pass a custom `CoilSheetCloseButton(onPressed: ..., semanticLabel: ...)` or any widget to replace it.
- **Per platform** (`CoilSheetHeaderLayout`, `headerLayout` to pin it):
  - **iOS and macOS, `centered`:** the close button sits in the **leading** corner and the title is **centered** on the sheet, matching Apple's HIG (Cancel/Close on the leading edge of a sheet's top bar; round close button in the upper-left corner of iOS 26 sheets). An empty trailing slot balances the button so the title stays centered.
  - **Android and everything else, `start`:** the title is **leading**, aligned with the rows' text (16 in: `popupInset` + `itemPaddingX`), and the close button sits in the **trailing** corner, matching Material side and bottom sheets.
  - Both mirror in RTL.
- **Title:** 17/22 semibold `foreground`, `Semantics(header)`, **one line**: a long title ends in an ellipsis before the button (8 apart, the compact touch gap), never under it.
- **Search sheets** (the command menu, a dropdown with search, a combobox without a sheet title; on a phone they open in the floating panel, §13.6, which lays out the same): no header; the search line takes its place and the close button **ends that line on every platform** (matching iOS search Cancel and Material trailing search actions), so the field keeps full width before it and the button stays concentric with the corner (`CoilSheetCloseSlot`; `CoilSheetPanel.lineTopOf` aligns the field's middle with the corner's center). A combobox with a sheet title keeps the header and places its field underneath.
- **Optional pinned header row** under the header: for push navigation, a back row ("‹ Parent"). A search field is 44 tall, not autofocused on touch, and kept above the keyboard.
- **Content under the header** lines up with the title: a dialog shown as a sheet pads its body and action bar 16 at the sides (the rows' text inset) and 8 under the header line; a settings dialog's title moves into the header beside the close button.
- A scroll-edge hairline (`border`) under the header appears only while content is scrolled beneath it, driven by scroll notifications and fading on `fade` / `fadeExit`. A sheet without a header has no hairline; a search sheet's search line draws its own.
- **Sections:** a caption 13/18 semibold muted label, 16 above and 4 below.
- **Optional action bar** (`CoilSheetPanel.footer`): pinned under the content so it stays put while scrolling and rides on the keyboard with the sheet, at least 16 above the bottom edge including safe area (8 above the home indicator). A hairline over it appears only while content continues beneath it (`fade` / `fadeExit`). Its buttons follow §13.5 (full width, 44, stacked with the primary on top) unless it uses a summary footer (§13.5), as the date picker does. Past 40 % of the window's height (for example, large text in a short window), the footer scrolls independently.
- **Height:** hugs its content: a short list makes a short sheet on the bottom edge; a scroll view or long content grows up to the cap and scrolls inside. Search and command sheets open at the large detent and grow while the keyboard is up.
- **Motion:** `gentle` both ways; a dismissing drag hands its fling velocity to it. The scrim fades with the sheet.
- **Content with its own drags** (a map, a canvas, a draggable card) goes in an `ExcludeScrollDrag` (re-exported by Coil), or the sheet's drag takes over.
- **Scrollables that take their own behavior** (a `PageView`, a `ListWheelScrollView`) use `CoilSheetRoute.scrollBehaviorOf(context)`, so a drag still hands off to the sheet.
- **Dismiss:** drag down, tap the scrim, system back, Esc.
- **Rows** are always touch rows, whatever the tier.

### 13.4 Focus ring

1 px `ring` (2 px in high contrast), 2 px outside the element, radius = element radius + 2, so it's concentric with the element. Every control draws it the same way: single controls, choice cards, groups, rows, menus, tabs, calendar days, and the switch alike. `CoilThemeData.focusRing` (`CoilFocusRingTheme`) sets the width, the gap (`offset`, 2 by default), and a color other than brand; the corner comes from the shape. In lists, **one ring** travels between rows on `quick` and fades on `fade`, drawn with `CoilFocusRingTheme.decorationAround` on the row grown by `extent` (gap + width).

**Room for the ring.** A parent that clips keeps `extent` (3 px, 4 in high contrast) clear around what it holds, or lets the ring paint past its edge: a popup's rows sit `popupInset` (4 / 6) in; the tabs strip and the calendar's pagers clip only their scrolling sides, so the ring shows above and below; the calendar keeps `extent` beside its edge days (`CoilCalendar.edgeInsetOf`); a sheet's pinned footer scrolls inside the gaps around it. Inside clipping parents that can't do that (ScrollArea, table cells, a card's stretched action), the ring is inset by 1 instead.

**Focus within.** A container may mark that the user is working inside it, like CSS `:has(:focus-visible)`. The rule is the ring's: it shows while something inside has focus and the keyboard was the last input. A text field inside counts however it was focused, because text fields always show focus (§8.1); the text field core marks itself with `CoilFocusAlwaysVisible`, which a custom field can use too. A click on a button inside never turns it on. `CoilFocusWithin` reports this and adds no tab stop. A ChoiceCard draws the ring around the whole card, and its control's own ring steps aside. The mark fades on `fade` in and `fadeExit` out.

### 13.5 Action bar

The buttons that end a dialog or a sheet. `CoilActionBar` (primitive) lays them out, and every dialog and sheet uses it. Actions are given Cancel first and the primary last. The gap between buttons is the tier's `gap` (8 pointer, 12 touch) unless the caller passes `spacing`; a dialog passes its style's `actionGap` (8).

- **Pointer tier, tablets, wide windows:** a row at the buttons' own width, trailing-aligned, gap 8, Cancel before the primary. Buttons that don't fit wrap onto another trailing row.
- **Phone** (inside a sheet, a modal shown as one, or any `CoilSheetRoute`, such as a popup's sheet; or on the touch tier in a window under 600, which includes centered confirmations): every button is the full content width and the touch height (44), stacked 8 apart, **primary on top, Cancel at the bottom**. One action is full width too. A button never floats centered at its own width.
- **Always a stack on a phone, never a two-up row.** One shape whatever the labels, locale, and text size: a row would turn into a stack when a label grows, so the same dialog would look different in German or at large text. Every button is a full-width thumb target, and the primary is always in the same place, whatever the count. The order matches both platforms: iOS puts Cancel last in action sheets and stacked alerts, and Material's stacked dialog buttons put the confirming action on top. A destructive primary goes on top like any primary; its color marks it, not its position.
- **Labels** stay on one line and end in an ellipsis when they don't fit (§ Button); the stack gives them the most room.
- **In a sheet** the bar is pinned under the content (§13.3), 16 from the sides (the rows' text inset, where the sheet's title starts) with half the usual 16 gap above it.
- **Summary footer** (a footer whose one action confirms a choice made above it, like the date picker's Done): the **summary** of what the action will confirm sits on the **leading** side and the action on the **trailing** side, at its own width, on every tier, phones included. The summary is body text in `foreground`, tabular, starting at the footer's inset (16 in a sheet, aligned with the sheet's title); before anything is picked it's empty and the action is disabled. They sit `gap × 2` apart (24 touch, 16 pointer), centered on each other. It replaces the full-width stack here because the footer holds two things to read together ("this is what you'll get" and "confirm it"), and a stack would put the summary in a row of its own above a full-width button. The action is still a 44 touch target.
  - **Narrow phones and large text:** the action never gives up width; the row lays it out first, at its label's width, and the summary takes what's left. The summary wraps onto a second line and past that ends in an ellipsis, so at 1.5× or 2× text a "Fri, Nov 22, 2019, 14:30" breaks across two lines beside a full-size Done, never the other way round.
  - **Not a button:** the summary takes no tap and no focus. Screen readers hear it as one label ("Selected: Friday, November 22, 2019"), and Tab goes straight to the action.

### 13.6 Floating panel

A modal popover: `CoilModalPresentation.floating` (`CoilPresentation.floating` for adaptive popups). Phone search lists use it top-anchored (§9.1) so the search field doesn't jump as filtering changes the number of results, unlike a sheet that hugs its content. The phone date/time picker uses it centered (`CoilAdaptivePopup.floatingAnchor`, default `top`), hugging its calendar.

- **Place:** inside the window's margins over the scrim, inset by `margin` (`CoilModalStyle.margin`, 8, matching a popover's window margin) from the sides, from the top safe area, and from the keyboard or home indicator, whichever is higher. Side safe-area insets (a landscape notch) are cleared too. Width is `min(560, window − 16)` (`CoilSheetRoute.maxWidth`), centered.
- **Anchor** (`CoilModalAnchor`):
  - `top`: under the top safe area, hugging its content up to the room down to the keyboard. The keyboard shrinks the room from the bottom and never moves the panel's top. Content decides whether to keep a stable height by filling the room: search lists (command menu, dropdown with search, combobox) do, so filtering moves nothing and an empty or short list sits at the top of a stable panel under the search line; other content hugs.
  - `center`: centered in the room above the keyboard, hugging its content up to that room.
- **Surface and content:**
  - Uses the sheet's elevation (`CoilSurface.popoverOffset`, 2 above the opener) with its shadow, clipped to a superellipse with the sheet's 36 corner on all four corners (§5) so headers, search lines, and `CoilSheetCloseSlot` stay concentric with the corner.
  - Content renders inside a `CoilSheetPanel` with touch rows, matching a sheet: dialogs, stacked action bars, settings dialogs, and search lists read `CoilModalPresentation.usesSheetPanel` / `CoilPresentation.usesSheetPanel` (true for both sheet and floating). Because the route has already cleared safe areas and the keyboard, content sees no duplicate insets.
- **Scrim:** the `scrim` token over the page, as a sheet's; the page isn't blurred.
- **Motion:**
  - **Presence:** the panel blur-fades with scale 0.97 → 1 on `gentle`, out on `gentleExit` (`CoilModalTrack.presence`, shared with centered and drawer modals). The scrim fades with it. Reduced motion drops blur and scale and uses instant spatial springs (§7.4).
  - **Settle:** after a released swipe, the panel springs back to rest on `standard`, or away on `standardExit` (`CoilModalTrack.settle`), starting with the release velocity; tilt and recede are functions of its offset, so they follow either way.
  - Springs resolve from the route's `motions`, then `CoilModalStyle.motions` (the route's `style` merged over the theme's entry), then the tokens (§7.3).
- **Dismiss by swipe** (`dismissDirections`, a `Set<AxisDirection>`, defaulting to `{left, right, down}` — sideways like a held card and down like a sheet; `{}` disables swipe, as does a non-dismissible route), handled through one `ScrollDragDetector` serving both axes. Search lists, adaptive popup floating panels, and the phone date picker all use the default:
  - **Tracking and visual cues:** the panel follows the finger 1:1 toward any dismissing direction. Sideways drags add a subtle tilt (`x / extent · 0.06` rad) around the grab point (or center if unknown); vertical drags don't tilt. Every direction gently recedes (`scale = 1 − 0.04 · d / (2 · threshold)`). The scrim fades linearly with distance (`1 − d / (2 · threshold)`), while the panel stays opaque for the first half of the drag and fades over the second half (`easeIn`), so the scrim leads without making the panel transparent mid-drag. Drags don't apply blur or blur-fade scale.
  - **Rubber band:** dragging toward a non-dismissing direction resists with `d · c / (c + |d|)` (where `c` is 0.3 of the threshold, about 0.15 of the panel's width), without fading or receding, and always springs back on release.
  - **Release and threshold:** on release, a panel dismisses if its friction coasting point (`FrictionMotion`) crosses the threshold in a dismissing direction: quick flicks and slow drags past the midpoint dismiss, while drags flicked back toward rest return. The threshold is half the panel's width horizontally, and `min(height, width) / 2` vertically so tall search panels don't require a half-screen drag. Dismissing panels keep their release velocity on `standardExit` out to the coasting point or clear of the window (whichever is further) while fading out; otherwise they spring back on `standard` (including when `PopScope` vetoes the pop).
  - **Scrollables:** a dismissing direction hands off from a scrollable only when the gesture began at that edge (`ScrollDragHandoff.gestureStart`, matching a sheet): dragging down on a list dismisses only from the top and otherwise scrolls. Non-dismissing directions stay with the scrollable. A panel that a drag out of a scrollable has moved, or one still springing back, is moved back to rest before the scrollable scrolls again. A drag locks to its initial axis, so vertical lists keep scrolling under sideways drags and horizontal scrollables hand over only at their edge.
  - **Keyboard:** downward dismiss works while the keyboard is up; the panel moves and fades, and on dismiss the route pops, focus leaves, and the keyboard closes.
  - **Reduced motion:** the panel still tracks the finger without tilt or recede; settling back is instant, and a dismissing swipe fades out in place.
  - **Text field:** on Android, a horizontal swipe starting on the search text itself goes to Flutter's text selection recognizer; on iOS it dismisses. Swipes starting anywhere else on the panel (rows, the area around the field, empty space below a short list) dismiss on every platform.
- **Dismiss otherwise:** the scrim (an adaptive popup reports it as `outsideTap`), Esc, system back, and the close button (`Navigator.maybePop`).
- **Keyboard and focus:** focus is trapped in the route and returns to the opener on close.
- **Semantics:** a modal route, `scopesRoute` with `explicitChildNodes`, announced as a dialog like the centered one.
- **Don't:** use it for a long form (a sheet scrolls under the keyboard) or for a short confirmation (centered).

### 13.7 Hold to scrub

A hold that turns into a horizontal drag, for a control that should become a slider while held (a stepper that scrubs). It is a composition, not a component: the app decides what the hold turns into and how the layout changes.

- **Parts:** `CoilScrubScope` owns the scrubs below it. `CoilScrubSource` starts one when its child is held still for the platform's long press duration (`holdDuration`), plays the `longPress` haptic, and calls `onScrubStart`. The scope's `CoilScrub` (`CoilScrubScope.of`) reports `active`, `offset` (logical pixels the finger has moved sideways since the hold began, right positive in either reading direction), `kind`, and the source's `tag`.
- **The finger keeps the scrub while the tree changes.** The scope listens to raw pointer events, which follow the hit test of their down, so the source may leave the tree (`onScrubStart` swaps it for a slider) and the scrub goes on. `onScrubEnd` fires when the finger lifts or is cancelled, even if the source is gone. Put the scope above the part that changes.
- **Nothing moves until the finger does.** `offset` is 0 at the start and changes only with the finger, so a layout animating under a still finger (a stepper growing into a full-width slider while a neighbour collapses) moves no value.
- **The hold wins the pointer.** Once it fires, buttons under the finger don't fire and a scroll view around it doesn't scroll. A drag or scroll that starts before the hold fires wins instead. Text being edited inside the source keeps its own long press for selection; `enabled: false` turns a source off for any other case.
- **Driving a slider:** `CoilSlider.scrub` (§14.2 Slider) drives a slider as a relative drag from a scrub.

---

## 14. Components

Every component follows §8 and §10. Each entry gives anatomy, sizes, states, motion, pointer vs touch, keyboard, and semantics, then do/don't. "P / Pc / T / Tc" = pointer, pointer compact, touch, touch compact.

### 14.1 Leaf controls

#### Button

- **Anatomy:** fill → [leading] label [trailing]; icon-only is square.
- **Sizes** (height · padding · gap):

  | | P | Pc | T | Tc |
  |---|---|---|---|---|
  | Labeled | 36 · 16 (12 next to icon) · 6 | 28 · 12/8 · 4 | 44 · 20/16 · 8 | 36 · 16/12 · 6, 44 hit |
  | Icon-only | 36 | 28 | 44 | 36 visual, 44 hit |

  The label is body at the regular weight (400). Semibold is for headings, selected rows, and emphasis.
- **Variants:**

  | Variant | Rest | Hover | Pressed / selected | Label |
  |---|---|---|---|---|
  | primary | `primary.fill` | `primary.hover` (90 % Oklab toward background) | `primary.pressed` (80 %) | `primary.on` |
  | brand | `brandFill.fill` | `brandFill.hover` (0.03 lighter in Oklch, chroma kept) | `brandFill.pressed` (0.03 darker) | `brandFill.on` |
  | secondary | `secondary.fill` | `secondary.hover` | `secondary.pressed` | `secondary.on` |
  | tertiary | clear, hairline | `hover` | `pressed` | foreground |
  | ghost | clear | `hover` | `pressed` | muted → foreground |
  | destructive | `destructive.fill` (15 %, dark 20 %) | `destructive.hover` (25 %, 30 %) | `destructive.pressed` (15 %, 20 %; held selected: the hover wash) | `destructive.on` |

- **States:**
  - `loading`: at full strength, `Semantics(value: 'Loading')`. A spinner replaces the leading widget (or an icon-only button's icon) in place, at the same size. Without a leading widget, the spinner enters as a leading slot: the button grows by the spinner plus `buttonGap` and the label stays visible ("spinner Save").
  - `selected`: held pressed colors and selected semantics, for a menu trigger while its menu shows.
  - Disabled: 50 %.
- **Motion:** fill and label colors on `fade`; press collapse on `quick` (release on `standard`); icon weight on `fade`; leading/loading swap with the blur-fade on `quick`. The width springs on `standard` (`standardExit` shrinking) when the label changes (cross-fading on `fade`) or a leading part, a trailing part, or the loading spinner comes or goes, each with its gap and the padding it changes (`CoilButtonTrack.size`). A change of the room around the button relayouts at once.
- **Keyboard:** Enter or Space activates.
- **Brand:** the primary in the theme's brand color, for the one main action of a branded view (an upgrade, a checkout). Its fill and label are the `brandFill` role (§2.4), so the label holds 4.5 : 1 at rest, hovered, and pressed under the accessible policy. It moves in Oklch rather than toward the background so it never greys or washes out. Lit, it's the `filled` role with every layer recolored in the brand's hue (§6.1). The focus ring stays `ring`; its 2 px gap keeps it apart from the fill.
- **Do:** one primary or brand button per view; destructive actions as `destructive` with a confirm.
- **Don't:** scale on press; ripple; a solid red button; two primaries side by side, or a primary beside a brand button.

#### Badge

- **Anatomy:** [dot 7 (6 compact)] label (micro/caption).
- **Sizes:** P 24 high, padding 10, caption, gap 6. Compact: 20, padding 8, micro, gap 4. **No touch bump.** A badge isn't interactive.
- **Variants:**
  - `solid`: the hue as a 15 % wash, foreground text; gray uses `fillStrong`, and brand is `brandFill` under its label (a 15 % brand wash reads olive for a yellow brand in dark).
  - `dot`: hairline outline, foreground text, colored dot.
  - `ghost`: no outline, no padding, inherits text color. It keeps the badge's height (24, compact 20), so it lines up with the others in a row.
  - Colors: gray (default), brand, and the Tailwind-500 hues (red … rose).
- **Shape** (`shape: CoilBadgeShape`): `item` (the default) takes the theme's item radius, which `CoilShape.pill` already makes full; `pill` is full (half the height) under any shape family.
- **Motion:** a label that changes (a count going 9 → 10) cross-fades while the badge springs to its new width on `standard` (`CoilBadgeTrack.size`); a change of the room around it relayouts at once. When a host adds an entrance (ThinkingSteps sources), scale 0.85 → 1 + fade on `standard`.
- **Semantics:** plain text; the dot is excluded.
- **Do:** status and categories.
- **Don't:** make it tappable; use a Chip-like Button instead.

#### Kbd

- **Anatomy:** one cap per key of a shortcut (`⇧⌘O` → ⇧ ⌘ O; `Ctrl+K` → Ctrl K), 2 apart.
- **Sizes:** 18 square at least (it scales with text), padding 4, 11 type with tabular figures, radius 3. No touch bump; it isn't interactive.
- **Colors:** from the ambient text color: the keys in it, the fill a 15 % wash of it, so the caps follow the text around them and suit any surface, the inverted tooltip bubble included. Where no color is set they take `foreground`, never a muted fallback; muted caps come only from a component that sets muted text around them on purpose (a menu's shortcut column, the command menu footer's hints, a text field's slot in its placeholder color).
- **In a tooltip:** the shortcut slot pins the cap to 16, which fits the caption line, so the bubble stays 24 tall.
- **Semantics:** the keys read as one label.

#### Checkbox

- **Anatomy:** a box (1.5 px border); when checked, a bare tick in `mark` with no box; a dash when null.
- **Sizes:** box 16 / 14 / 20 / 18, radius 5 / 4 / 6 / 5, glyph 18 / 16 / 22 / 20. Hit box 44 on touch. Inside a row, use `CoilCheckboxIndicator`, which has no hit box of its own.
- **States:**
  - unchecked: `border`; hover and press: `borderStrong` (so a finger, which never hovers, sees its press); invalid: `error.onMuted`;
  - checked / indeterminate: border transparent; hover and press bring the `borderStrong` border back;
  - disabled: 50 %.
  - High contrast draws the box around the tick.
- **API:** `value: bool?` + `tristate`. A tap cycles false → true → (null) → false.
- **Motion:** the tick draws on `fade` and retracts on `fadeExit`; check ↔ dash re-keys (old retracts, new draws); border on `fade`. The tick and dash are the theme's `check` and `dash` icons (§11) in a `CoilIconPresence` on the `glyph` track: Coil's draw themselves, while an app's animate themselves or fade and scale. Reduced motion lands them at once.
- **Keyboard:** Space toggles. Enter toggles only inside a choice card (Field).
- **Semantics:** `checked`, `mixed`, `enabled`, label from the Field.
- **Do:** use it for independent on/off in forms, with a visible label.
- **Don't:** use it for a setting that applies immediately (use Switch).

#### Switch

- **Anatomy:** track → thumb, plus an optional label. The whole row is the target.
- **Sizes:** see §4.2. The thumb is inset 2. Hover grows the thumb +2 (pointer only, into a pill). Press widens it +4 and flattens it −4 (+5 / −5 on touch). The labeled row's vertical padding is (row − track) / 2.
- **Colors:**
  - off: `fillStrong`; on: `accent.fill` (the brand, moved only as far as 3 : 1 against the surface needs);
  - hover is `fillStrongHover` (off) or `accent.hover` (on);
  - thumb white with `shadow(2)`;
  - the label is muted when off and foreground when on, on every tier: the label shows the switch's state, which a finger can read too.
- **Motion** (tracks `CoilSwitchTrack.thumb` / `.squish` / `.tint`):
  - thumb on `standard`, squish on `quick`, tint on `fade`;
  - dragging sets the thumb directly and may go past either end, and so may a bouncy spring, stretching the track with rubber-band resistance (`coilRubberBand`: it keeps growing ever more softly toward 0.15 of the travel, with no hard stop);
  - release decides by `x + v · 0.1 s` and animates with the release velocity.
- **Keyboard:** Space or Enter toggles. The focus ring sits 2 px outside the track, as every ring does (§13.4).
- **Semantics:** `toggled`, label.
- **Haptic:** iOS `selectionClick` when the value flips mid-drag.
- **Do:** use it for settings that apply immediately.
- **Don't:** use it in forms that need Submit; don't copy iOS's 51×31.

#### Input

- **Anatomy:** a hairline field → [leading muted icon] text [trailing slot].
- **Sizes:** height = `controlHeight`, padding `controlPaddingX`, field text role.
- **Slots:** placed by measuring them in the same layout pass as the text (`CoilInputSlotPlacement.auto`), so the first frame is right:
  - a slot that fits a line of text (an icon, a "EUR" unit, a spinner, a kbd) sits **inline**: inside the padding, centered on the text;
  - a taller slot (a button) sits **inset**: into the padding, centered, and as far from the side as from the top and bottom, so its corners are concentric with the field's. The field keeps its height while the slot and `slotInset` (4; 2 compact) on each side fit: a 28 compact button in a 36 field, a 36 one in a 44 touch field. In a compact field the compact button takes the height that fits (`CoilInputSlotScope.maxExtent`): 24 in a 28 field, 32 in a 36 touch one, so the field keeps its compact height too. Only a taller slot grows the field, by just enough (a 36 button makes a pointer field 44);
  - a `CoilButton` in a slot defaults to compact and to the nested radius (`CoilInputSlotScope`); an explicit `size` or `style` wins. On touch it drops its own hit padding and the field gives taps in a 44 box around it to the button;
  - `leadingPlacement` / `trailingPlacement` override: `inline` keeps the standard horizontal padding (so a taller button grows the field), while `inset` tucks even a short slot in.
- **States:**
  - rest: `border`, transparent; hover (pointer): `hover` fill;
  - focus: border `foreground` @ 40 %, hover fill removed (shown for any focus);
  - invalid: `destructive` 50 % (focus wins); disabled: 50 %; read-only: no hover.
- **Number variant:** two stepper buttons inset 4 (2 compact) at the trailing edge, 28 / 24 / 36 visual (44 hit on touch), radius item − 4, muted → foreground on hover. Long-press repeats with acceleration (400 ms, then every 80 ms, then 40 ms). Up and Down step.
- **Motion:** border and fill on `fade`.
- **Platform:** `keyboardType`, `textInputAction`, `autofillHints`, and `textCapitalization` per use; autocorrect and suggestions are forced off while obscured; `scrollPadding` clears the keyboard by 16; native selection, magnifier, and edit menu.
- **Enter:** single-line Return is the input action (`onSubmitted`); a Return that commits an IME composition only commits.
- **Keyboard:** native editing; IME-safe.
- **Do:** always pair it with a Field label.
- **Don't:** put a focus ring on fields; use the placeholder as the label.

#### Textarea

- **`CoilInput.multiline`:** the same widget, chrome, and style as Input. It grows from 3 lines to 10, then scrolls. Inline slots sit on the first line; an inset slot (a button) sits in the bottom corner, as far in as it would be in a single-line field.
- **Radius:** the item radius, capped at the `rounded` container radius (12 / 16), so a `pill` shape doesn't make a capsule.
- **Sizes:** min 3 lines and max 10, each plus the vertical pad. The first line aligns with Input text.
- **Motion:** growth is instant; colors on `fade`.
- **Keyboard:** Return inserts a newline. If a chat composer sends on Enter, map it through the field's `shortcuts` so Shift+Enter still inserts a newline and Enter can commit an IME composition without sending.
- **Don't:** animate growth (it jitters while typing).

#### Skeleton

- **Anatomy:** a block in `hover` tint at the item radius (text lines: line-box height × 0.6, full radius).
- **Motion:** after a 160 ms grace period it fades in over `fade`, then pulses opacity 1 → 0.5 → 1 every 2 s. Reduced motion keeps the grace and the fade, and drops the pulse.
- **Switching:** `CoilSkeletonSwitcher(loading: ...)` stacks the skeleton and the content in one cell and cross-fades them (`fade` in, `fadeExit` out), so the space is never empty. Skeletons shown first keep the grace period, so content that lands within it replaces them before they show. Skeletons that replace content on screen show at once. To swap without a fade, set the `swap` track to `Motion.instant()`.
- **Semantics:** excluded. The loading region carries `Semantics(label: 'Loading', liveRegion)`.
- **Do:** match the final layout's line count and widths. Text lines vary between 55 and 82 % of the width.
- **Don't:** shimmer.

### 14.2 Grouped controls

#### Field (FieldSet, Legend, Field, Label, Description, Error, Separator, ChoiceCard)

- **Anatomy:** a label (body; muted when stacked, foreground beside a control), the control, a description (caption muted), and an error (caption `destructive` with a 14 alert icon, live region). These are Widget slots, not discovery.
- **Orientation:**
  - `vertical`: gaps 6 and 4 (touch 6 and 6);
  - `horizontal`: label left, control right, the tier's `gap` apart (8 pointer, 12 touch; 4 and 8 compact);
  - `responsive`: vertical below 448 of group width, horizontal above.
- **Spacing:** fields 12 apart (touch 16). FieldSet legend: subtitle semibold, 4 below.
- **ChoiceCard:** a checkbox, switch, or radio at the start, centered on the title's first line, then the title (body, foreground) and description (caption, muted), in a 1 px `border` container at the container radius. Padding is `controlPaddingX` (12, 10 compact, 16 touch).
  - The whole card is the target. Inside it the control drops its own hit-area padding.
  - Hover (pointer): the `hover` fill, and the control shows its hover look. Touch press: the `pressed` fill.
  - Selected: border `foreground` 40 %.
  - Keyboard focus rings the whole card, 2 px outside like every ring (§13.4). The control leaves out its own ring, told by `CoilFieldScope.framed`.
  - Fill and border on `fade` / `fadeExit`. Pass the control's value as `selected`, as with a list tile.
- **Separator:** 20 high with a hairline, optionally with a centered caption label.
- **Required:** a muted ` *` after the label (excluded from semantics) plus the `isRequired` semantics flag.
- **Horizontal:** label and description share the row 1 : 1 with the control, which sits at the trailing edge.
- **Semantics:** one node per field. Label, description, and error join the control's label, in that order, so they're read with its role and value. The node carries `isRequired` and `validationResult`, and is a live region while an error shows.
- **Label tap:** runs the control's label action (`CoilFieldControl`): text fields focus, toggles toggle.
- **Toggle rows are one target.** In a horizontal field or a setting row, a tap anywhere in the row (padding, gap, description) toggles a checkbox, switch, or radio, as in a native settings list. The control shows hover and press while the row has them, and keeps its own focus ring. Other controls (text fields, selects, sliders, buttons) and rows with several controls respond only on the control; the label still focuses a text field. `CoilFieldRow` does this for any row; a control opts in with `CoilFieldControl.tapArea`.
- **One control per Field.** A group of controls goes in a FieldSet, a container with a header legend.
- **Invalid:** the label turns `destructive`, and the control gets its invalid look.
- **Messages own their gap.** The description and the error are slots (`CoilPresentSlot`) that contribute their height *plus the message gap* above them, scaled by a presence, so a field gets taller by one smooth spring when an error arrives and what follows glides (`CoilFieldTrack.message`: `standard` growing, `standardExit` shrinking; the text blur-fades on `fade` / `fadeExit`). A different message cross-fades and the slot springs to its new height. Everything that shows messages through a field inherits this: inputs, selects, group fields, and setting rows. A resize of the field's width relayouts at once, wrapping included. Reduced motion: the field jumps and the message fades.

#### CheckboxGroup

- **Anatomy:** a column of rows: [checkbox] label. Labels wrap and grow the row.
- **Sizes:** row = §13.1. The checkbox shrink-wraps inside the row.
- **States:**
  - checked rows merge into one `selection.fill` block (§8.4);
  - the pointer highlight glides on top;
  - the label is foreground (it rests muted on pointer when unchecked).
- **Motion:** merge/split on `standard`, highlight `quick`, tick `fade`, ring `quick`.
- **Keyboard:** each row is a tab stop. Up and Down move with wrapping; Home and End jump; Space or Enter toggles.
- **Semantics:** a group with a label; rows are `checked`.
- **Touch:** press fill only. Selection is the merged blocks.
- **Do:** use it for 2–10 related options.
- **Don't:** use it for mutually exclusive options.

#### RadioGroup

- **Anatomy:** rows of [radio] label. The radio is a 16 / 14 / 20 / 18 circle, 1.5 px border, with a dot 8 / 7 / 10 / 9.
- **States:**
  - **one selected fill (`selection.fill`) glides between rows** on `standard`;
  - the selected label is semibold foreground (with a ghost width);
  - the selected radio's border is transparent and its dot is `mark`;
  - hover is the gliding highlight.
- **Motion:** dot in from scale 0.3 + fade on `quick`, out on `fadeExit` (bespoke and short); selected fill `standard`.
- **Keyboard:** roving focus, so the selected row is the tab stop. Arrows move *and* select, with wrapping; Home and End jump.
- **Semantics:** `inMutuallyExclusiveGroup`, `checked`.
- **API:** generic `CoilRadioGroup<T>(value, onChanged, options)`.
- **Other layouts** (radio choice cards): `CoilRadioGroup<T>.custom(value, onChanged, child)` with a `CoilRadio(value: ...)` anywhere in `child`. It is Flutter's `RadioGroup`, so the keyboard model is the rows': the selected radio is the tab stop, arrows select the next enabled radio in reading order with wrapping, and Coil adds Home and End. A radio on its own shows its own ring and hover; in a choice card the card takes both.
- **Don't:** use it for more than 7 options (use Select).

#### ToggleGroup

- **Anatomy:** a horizontal segmented row: a 1 px `border` hairline with `segmentPadding` (4, compact 2) between it and the segments. Selected segments merge into one block (`selection.fill` under `selection.on` labels).
- **Sizes:** segment height `controlHeight`, padding `controlPaddingX` (also next to an icon, unlike a button); the row is `segmentPadding` taller on each side.
- **Segment content:** [icon] label. An option's `icon` leads the label, `buttonGap` before it, in the label's animated color and at `iconSize`; the width springs cover both. An icon-only segment passes its icon as the label, with a `semanticLabel`.
- **Shape:** segments, blocks, and the highlight at the item radius; the row concentric with them, `segmentPadding` out (`CoilRadii.concentric`: 12 pointer, 10 compact, 14 touch).
- **Motion:** merge/split `standard`, highlight `quick`. A segment whose label changes cross-fades it and springs to its new width on `standard` (`CoilToggleGroupTrack.size`); the selection follows.
- **Keyboard:** roving; Left and Right move; Space toggles.
- **Semantics:** toggle buttons with `selected`.
- **Use:** multi-select formatting (Bold / Italic). For single choice use Tabs or a RadioGroup.

#### Slider

- **Widgets:** `CoilSlider` for one value. `CoilRangeSlider` for two: `values: CoilRangeValues(start, end)`, like Flutter's `RangeSlider`.
- **Value API:** `label` is a widget. The value shows through `valueBuilder` (a widget, default a plain number up to two decimals), screen readers get `semanticFormatter`, and the value field uses `editFormatter` / `editParser`.
- **Anatomy:**
  - **Row** (variants `scrubber`, the default, and `pips`): a full-width bordered row, `controlHeight` tall, with the label at the start and the value at the end (tabular, muted). The fill is `pressed` and a handle line sits at the value. `pips` adds a 5 px dot per step, left out where the label or value sits. The range spans the row edge to edge: the fill is empty at min and full at max, and the end pips sit under the handle line. The label takes the free space and ellipsizes; the value keeps its reserved width.
  - **Pill** (variant `pill`): an 18 high pill track with a 1 px `border` and a 16 white knob in a 20 box, between the label and the value; fill `pressed`. `pillPips` adds a 4 px dot per step (`pip` color), growing 1.25× while hovered on `standard`. Dots under the fill fade out over 2 px past its edge; a range hides those between its thumbs.
  - **Narrow pill rows:** when the label, the value, and a 96 px track (`pillMinTrack`) don't fit on one line, the label and value share a line above a full-width track, and the label ellipsizes. Coil decides during layout, from the row's width and the label's and value's natural widths.
  - **Range:** always the pill (`pill` or `pillPips`), with a knob per thumb and the fill between them. On the row, the two handle lines would land in the label and value text. The value text reads `start – end`.
- **Steps:** `divisions` (equal steps) or `steps` (a list of allowed values at any spacing, between `min` and `max`). Never both. Values snap to the nearest step; a value exactly halfway goes to the lower one. Pips sit at each step.
- **Value display** (`valueDisplay`):
  - `text` (default): the value text.
  - `editable`: a click or tap on a value, or Enter on a focused thumb, turns it into a field (the `field` type role, a 1 px `border` underline, as wide as the widest value). It opens with `editFormatter`'s text (the raw number by default) selected and reads it back with `editParser`. Enter or Done applies it, clamped to the range and snapped to a step; leaving the field applies it too. Esc leaves the value unchanged. Text that isn't a number changes nothing. Enter and Esc return focus to the thumb. While the pointer is on the value, the track shows no hover preview.
  - `tooltip`: no value text. A bubble rides each thumb while the slider is hovered, pressed, or focused with the keyboard. With steps, a pressed or dragged thumb's bubble follows the pointer instead (its text is still the snapped value), and on release it springs back onto its thumb on `standard`.
- **Sizes:** `size` changes sizes only: the row is `controlHeight` (36 / 28 pointer, 44 / 42 touch) with `controlPaddingX`. On touch the pill's knob is 22 visual, 44 hit.
- **States:** the label and value turn foreground and semibold (with ghost width) while hovered, pressed, or focused. Pips: `border` dots, the one at each thumb foreground. Disabled 50 %.
- **Focus ring:** after keyboard use only. The row rings the whole row, and the focused thumb's handle line goes full foreground. The pill rings the focused knob.
- **Pointer extras:** hover shows a preview bar (`pressed`) that springs on `quick` from the nearest thumb toward the snapped hover value, plus the value bubble (the touch bubble) with the hover value.
  - The bubble appears on the hover at once, with no sideways travel; only its fade plays.
  - Until the preview reaches it, the bubble follows the hover directly while the preview chases.
  - Once they meet (the preview arrives or crosses it), the bubble rides the preview's spring as the hover moves.
  - With steps, the bubble's position is the pointer's, not the step's: it follows the pointer (gliding on the preview's `quick` once they meet) while its text, the preview, and the value snap from step to step.
- **Touch:** no preview. **A value bubble** (the tooltip look) sits 8 above the track at the press and shows the value under the pointer, snapped. The bubble belongs to the pointer: it sits under the finger, between steps too, while the thumb springs underneath from step to step, and it never travels with the thumb's spring. On release it springs onto the value's position on `standard` while it fades on `fade` / `fadeExit`; a mouse that still hovers keeps it at the pointer as the hover bubble. A press on the track jumps the nearest thumb there on the way down, as native sliders do. It happens when the press shows (at once, or after `kPressTimeout` while a drag could still win, as in Flutter's `Slider`). Dragging then sets the value directly with no fling, and a press that becomes a drag reports one change (one `onChangeStart`, one `onChangeEnd`).
- **Relative drag** (`drag: CoilSliderDrag.relative`, single thumb): a press doesn't jump and a tap changes nothing; the drag moves the value from where it is by the pointer's travel since it went down, the whole track for the whole range. Travel past an end is dropped, so turning back moves the value at once. Each move counts at the track's width at that moment. Keys and screen readers are unchanged.
- **Scrub** (`scrub`): while the given `CoilScrub` (§13.7) is active, the slider drags relatively from the scrubbing finger as if pressed: pressed state, value bubble, step haptics, one `onChangeStart` when the scrub picks it up and one `onChangeEnd` when the finger lifts. A slider built while a scrub is already on picks it up after its first layout, at its current value.
- **Range input:** a tap or drag moves the nearest thumb, by touch and by mouse. On two stacked thumbs, the side of the press picks one, and on them the drag's direction does. The thumbs can't cross but may meet.
- **Motion:** thumbs and fill settle on `standard` after a jump, a key, or a typed value; follow the finger 1:1 while dragging a continuous slider; with steps they spring to each step and retarget as the pointer crosses steps, while the value bubble follows the finger 1:1. Pointer positions are mapped into the track as it is laid out at that moment, so a track that shifts mid-drag (the pill's text turning semibold) doesn't put the thumb or bubble off the pointer. Handle and color on `fade`; pip growth `standard`. `CoilSliderTrack.thumb` moves both thumbs of a range.
- **Keyboard:** arrows ±step (a step list walks the list); PageUp/PageDown and Shift+arrow ±10 %, at least one step; Home and End go to min and max, or to the other thumb in a range. A range is two tab stops.
- **Haptic:** a stepped slider ticks a `step` haptic as a drag or tap moves it to another step, once per move however many steps it crosses. Keys, screen-reader actions, typed values, and the parent's changes stay silent, and so does a continuous slider.
- **Semantics:** `slider` / adjustable, a formatted `value`, and actions only in the directions the thumb can move. A range is a group (the label) with one slider node per thumb, named `startSemanticLabel` and `endSemanticLabel` ("Minimum" and "Maximum" by default). Activating an editable thumb opens its value as a separate text-field node.
- **Bubbles:** every value bubble (hover, press, and tooltip mode) is a `CoilTooltipAnchor.controlled` with the `CoilTooltipBubble` look, faded in and out on `CoilSliderTrack.bubble`. Its anchor is a knob-wide box as tall as the track, at the bubble's fraction, so the bubble sits 8 above the track and follows the thumb in layout. Bubbles live in the overlay and stay out of semantics; the slider's nodes carry the value.

#### Stepper

- **Widget:** `CoilStepper`, controlled (`value`, `onChanged`; null disables). For a stepper that scrubs while held, see §13.7.
- **Steps:** every `step` from `min` (or 0), or the values of `steps` at any spacing (the list a scrubbing slider uses too). Minus and plus go to the previous and next step; from a value between steps (a typed one) they go to the nearest step in that direction, never a whole step away. Each button disables at its end. `CoilStepper.nextValue` exposes the rule.
- **Typing** (`editable`, default true): a tap on the number or Enter on it opens a field with the number selected (`editFormatter`), centered, in the box's text style. Any number is kept, on a step or not, only limited to `min` and `max`; `parser` reads it (default: a number with `.` or `,`). Enter, Done or leaving the field applies; Esc keeps the value; text that isn't a number changes nothing. Minus or plus while typing steps from the typed value. The box's outline turns `borderStrong` while typing, on `fade`, also in the variants that have none at rest.
- **Variants** (`variant`) and their default buttons (`buttonVariant` overrides; any button variant works with any stepper variant):
  - `field` (default): an input's outlined box (`controlHeight`, `item` radius) with compact `ghost` icon buttons inside its edge, concentric with it (inset 4, 2 compact).
  - `attached`: the outlined box with `primary` buttons as its ends, as tall as the box and with its corners, so a filled button covers the outline there.
  - `segmented`: one `fill` box with no outline, `ghost` buttons, and `border` hairlines (half the height) between the segments.
  - `split`: no box; `secondary` buttons with the number between them in `title` type.
  - `buttonBuilder` replaces Coil's buttons with the app's, given a `CoilStepperButton` (direction, `onPressed` null at an end, the icon, the semantic label, and a focus node Tab skips).
- **Number:** tabular figures (kept even when a custom `textStyle` sets other font features) in the emphasis weight (`field` type, `title` for `split`), centered, `valueBuilder` for the shown value and `semanticFormatter` for screen readers, scaled down to fit.
- **Icons:** the `increment` and `decrement` roles (§11): Coil draws a plus and an equally wide minus.
- **Keyboard and focus:** the stepper is one tab stop, the number, like a slider: the buttons skip Tab (React Aria's NumberField does the same) and Up and Down step instead. Enter opens the field. Keyboard focus rings the whole stepper, concentric with its corners (§13.4), as the slider's row rings the row; while typing, the outline shows focus as an input's does.
- **Semantics:** the number is a text field node with the `semanticLabel`, the shown value, and increase/decrease actions that step. The buttons are named "Increase …" / "Decrease …" (`increaseLabel`, `decreaseLabel`).
- **States:** a hovering pointer over the number gives the outlined variants an input's `hover` wash and a field's relief under a plastic theme. Invalid (`invalid`, or a `CoilField` with an error) turns the outline `error.onMuted`, under typing. Disabled 50 %. The outline and fill animate on `fade` (`CoilStepperTrack.border`, `CoilStepperTrack.fill`; override with `motions`).
- **Field:** inside a `CoilField`, a tap on the label opens the number for typing (or focuses it when not `editable`).
- **Style:** `CoilStepperStyle`: `fill` and `border` by state (`focused` while typing, `hovered`, `error`), `textStyle`, cursor and selection colors, `radius`, `height`, `buttonInset`, `divider`, `motions`, `plasticity`. `CoilStepperStyle.fallback` takes the variant.

#### Tabs

- **Anatomy:** a row of tabs: [icon] label. The **selected pill** (`selection.fill`) sits under the selected tab.
- **Sizes:** tab height `controlHeight`, padding `controlPaddingX`, icon gap `gap`.
- **States:** selected is `selection.on` semibold (ghost width) with icon weight 533; others are muted; hover is a neutral pill (`pressed` @ 40 %, `hoverPill`) that grows out of the selected pill (pointer only).
- **`labels: CoilTabLabels`:** `always` or `selected` (unselected tabs show the icon only, and the label width springs). A collapsed tab keeps its text label for screen readers; give other labels a `semanticLabel`.
- **Motion:** selected pill `standard`; hover pill `quick` (glides back into the selected pill on leave); ring `quick`; label width `quick`; scroll into view `standard`.
- **Overflow:** the strip scrolls horizontally with 24 px edge fades, and the selected tab scrolls into view on `standard`.
- **Touch:** no hover pill. Swipe between panels is opt-in. iOS `selectionClick` on change.
- **Keyboard:** roving; arrows move focus, Enter or Space selects (manual activation); Home and End jump. Disabled tabs stay visible but are skipped. If the selection is disabled or absent, Tab enters at the first enabled tab.
- **Semantics:** tab, `selected`.
- **Do:** use it for 2–6 peer views.
- **Don't:** use tabs as navigation between pages of a flow.

#### InputGroup

- **Anatomy:** a column of labeled Inputs sharing one hover scope. The field nearest the pointer gets the `hover` fill; nothing glides. Each Input places its slots as Input does, so a button in one doesn't make it taller than its neighbors.
- **Spacing:** 12 between fields (touch 16). Errors sit under each field.
- **Keyboard:** Tab between fields. A tap anywhere in a field's box focuses its text.
- **Touch:** no hover, only focus states.

#### InputCopy

- **Anatomy:** a read-only row (monospace value, truncated) plus a copy action: `icon` or `button` ("Copy"), on the trailing side or with `align: start`. The action always shows: without an `icon`, it is the theme's `copy` icon (§11), or Coil's drawn copy glyph (two sheets). Label it with a Field: a tap on the label copies.
- **Sizes:** row = `controlHeight`, padding `controlPaddingX`.
- **States:**
  - idle;
  - hover (pointer): the value gets a `brand` 20 % mark and the action turns foreground;
  - after a copy: `copied` (check) or `failed` (× in destructive) for 2 s after the last copy, then idle. Any failure to set the clipboard counts as `failed`, not only a platform error.
  - Copying again while the result shows animates nothing and only restarts the 2 s. Copying while the result leaves turns it around from where it is (no restart, the check stays drawn). This is `CoilCopyController` plus `CoilCopySwitcher`, the one state machine every copy affordance uses.
  - The button label is not reserved: the row springs between the labels' real widths as "Copy" becomes "Copied" and back.
- **Feedback:** **inline on every platform.** The icon swaps to a check (the theme's `check`, or a drawn one; `failed` for an ×) and the button label reads "Copied". On iOS and Android also `selectionClick`. A pointer tooltip ("Copy to clipboard") is optional extra, never the only feedback.
- **Motion:** icon swap: two icon presences crossing (§11), in on `quick`, out on `quickExit`; Coil's glyphs blur-fade at scale 0.8 with them and its check and × also draw in on `fade`, once per appearance; an app's icons animate themselves or fade and scale. The icon stays in place while the button's label cross-fades beside it, start-aligned, on the same `swap` track, and the action springs to the new label's width on `standard` (`CoilInputCopyTrack.size`). Tracks: `CoilInputCopyTrack.fill`, `.mark`, `.action`, `.weight`, `.swap`, `.size`, and `.draw`; the swap and draw run in the shared `CoilCopyGlyph`, keyed there by `CoilCopyTrack.swap` and `.draw`. Reduced motion makes the swap instant; Coil's check still draws in on `fade`.
- **Value font:** Coil bundles no monospace font; the value is the theme's font with tabular figures and a slashed zero. Apps set `CoilInputCopyStyle.valueStyle` for a real mono.
- **Semantics:** a button named "Copy" plus the Field label (or `semanticLabel`); its value is the full text. It announces "Copied" or "Copy failed" when the result appears (not again for a copy that only extends it).
- **Keyboard:** Enter or Space copies.

### 14.3 Menus and overlays

#### Dialog

- **Anatomy:**
  - header: title (title role), description (body muted), gap 6, 16 below;
  - body;
  - footer: the action bar (§13.5): buttons trailing-aligned, gap 8, Cancel before primary; on a phone full width and stacked, primary on top;
  - an optional close button (ghost icon-only, 12 from the top and trailing edges).
- **Sizes:** max width `sm` 400 / `lg` 540 / `xl` 880; width = window − 32 up to the max; padding 24; container radius; surface level + 4.
- **Presentation:**
  - Pointer and tablets: centered.
  - **Phone (touch, < 600):**
    - A dialog becomes a **sheet** (§13.3) **only when it contains a form**: the title becomes the sheet title, beside the sheet's close button (leading on iOS, trailing elsewhere; it calls `onClose` when the dialog has one, else pops), so the sheet never shows two; and the footer becomes the sheet's pinned action bar (§13.3), stacked full width with the primary on top and Cancel below (§13.5). `lg` / `xl` forms open at the large detent.
    - **Short confirmations stay centered** (title + a sentence + buttons), the default for dialogs without a form. Their buttons stack full width too (§13.5).
    - Content in it that needs its own drags (a map, a canvas) goes in an `ExcludeScrollDrag`.
    - A dialog shown as a sheet is **always drag-to-dismiss** (`stupid_simple_sheet`'s drag) unless the dialog is non-dismissible, in which case the drag, scrim tap, and back are all off.
- **Motion:** scrim on `fade`; panel blur-fade with scale 0.97 → 1 on `gentle`, out on `gentleExit`.
- **Keyboard:** focus is trapped and starts on the first field (or the primary for confirmations). Esc closes. Focus returns to the trigger.
- **Semantics:** a modal route, `scopesRoute`, title as the route name.
- **Floating:** a `CoilModalRoute` can also present a dialog as a floating panel (`presentation: floating`, with `anchor` and `dismissDirections`; §13.6). It lays out exactly as in a sheet (header with the title beside the close button, stacked actions, pinned footer).
- **Routes:** `showCoilDialog` pushes a `CoilModalRoute`. Apps that use `Navigator.pages` or a router show the same dialog in a `CoilModalPage`, or return a `CoilModalRoute` from the router's custom route builder. Both paths pick the presentation, scrim, focus, and back the same way: the route decides it when it's created, and the dialog reads it with `CoilModalRoute.presentationOf`.
- **Do:** use it for decisions that block the flow.
- **Don't:** nest dialogs; open a dialog from a sheet on a phone (push inside the sheet instead).

#### Tooltip

- **Anatomy:** an inverted bubble (`foreground` fill, caption text in `background`), padding 8×4 (~24 high), item radius, 8 from the trigger.
- **Pointer:**
  - opens after 200 ms of hover, or immediately on keyboard focus;
  - closes on leave, blur, Esc, or pointer-down;
  - within 300 ms of another closing, it opens without delay;
  - **Magnetic by default:** the bubble opens at the latest hover position, biased toward the trigger's center. It springs continuously along the facing edge on `quick`, never toward or away from the cursor. For an edge of length `L`, take `L / (L + 64)` of the pointer's distance from center: a slight lean on an icon, a long sweep on a wide control. Leaving doesn't tug it back to center.
  - **Follow modes:** `CoilTooltipFollow.trigger` stays centered; `.pointer` tracks exactly, without a spring (the sidebar resize rail). Controlled anchors default to `.trigger`, so slider bubbles stay on their thumbs.
  - **TooltipGroup:** one bubble glides between adjacent triggers, morphing its width and crossfading the label on `fade`. The same `quick` spring handles the handoff and the pull within each button.
- **Placement:** choose the side from the trigger, not the pointer. Flip if needed; if neither side fits, favor the roomier one. Keep the bubble inside the safe area with an 8 px margin throughout travel and resize.
- **Touch:**
  - Android: long-press on icon-only buttons shows it above the finger (8 + 24), held while pressed and faded on release. It never fires the button.
  - iOS: none by default.
  - If the element has a context menu, long-press opens the menu instead.
- **Motion:** blur-fade + a 4 px slide out from the trigger on `quick`, out on `quickExit`. Keyboard and long-press open centered. Reduced motion keeps the fade, without slide, blur, magnetic travel or group glide.
- **Semantics:** the trigger carries `Semantics(tooltip: ...)` alongside its accessible name. The bubble ignores hits and is excluded from semantics. Use `semanticLabel` for custom content or to include the shortcut.
- **Don't:** put required information in a tooltip; tooltip a labeled button.

#### Dropdown (action menu; +sub, +search)

- **Anatomy:** popup (§13.2) → rows (§13.1) with optional leading icon, label, trailing shortcut caps (pointer) or chevron (submenu); group labels (caption muted, padding 8 / 6); separators (1 px, edge to edge, 4 above and below, in `border` at 60 % of its own alpha: foreground at about 7 %); checkable rows (check or radio dot, trailing); destructive rows (`redLabel`, last, after a separator); empty state (muted, centered, padding `popupInset + itemPaddingX`: 12 pointer, 16 touch, on the rows' text edge).
- **Sizes:** rows per §13.1. Default width 288 (pointer), `max(trigger, 220)` (touch). Submenu width 224.
- **States:** the pointer highlight glides; checked rows are semibold with a check; the single-choice selected fill glides on `standard`; disabled rows are skipped.
- **Submenus:**
  - Pointer: open on hover after 100 ms with a safe triangle, or on Right / Enter. Placed 2 px from the parent, with the first row level with the trigger row. Left or Esc closes one level.
  - **Touch: tap to drill.** In a touch popover the submenu *replaces* the parent in place, with a "‹ Parent" back row; the panel height springs and the page slides on `standard`. In a sheet it's the same push.
- **Search** (`DropdownSearch`): a field band one row high at the top with a hairline below. Typing filters by word prefix, and printable keys typed into the list go to the field. Autofocused on every tier; on a phone the keyboard comes up with the panel.
- **Presentation:** §9.1. A menu with search opens on a phone as a **floating panel** (§13.6), top-anchored and swiped away sideways or down, with touch rows and the close button ending the search line. ≤ 8 items, no search, and ≤ 1 submenu level stay anchored on phones.
- **Motion:** popup blur-fade on the tier's popover tokens (§7.2); highlight `quick`; sub push `standard`.
- **Keyboard:** arrows loop and skip disabled rows; Home and End; typeahead; Enter or Space activates; Esc closes one level; Tab closes all. Activating closes the menu after `acknowledgeDuration` for checkable rows (the whole menu, submenus included, ignores input meanwhile, while the page behind already takes it, §7.1), and immediately for actions.
- **Semantics:** menu, menuItem / menuItemCheckbox / menuItemRadio, `expanded` on the trigger.
- **Haptic:** iOS `selectionClick` on a pick in a sheet.
- **Do:** keep it to ≤ 12 items and ≤ 1 submenu level.
- **Don't:** put form inputs inside menus; nest more than 2 levels.

#### Select / MultiSelect

- **Trigger:** like Input (hairline, `controlHeight`, `controlPaddingX`, min width 160) → [icon] value (placeholder muted) → chevron (muted → foreground on hover). Hover is the `hover` fill. While open it holds the `pressed` fill.
- **List:** popup rows; a trailing check; selected `pressed` fill in popovers; check only in sheets; multi-select uses merged blocks plus checks.
- **Presentation:** pointer popover (max height 300); phone ≤ 8 options touch popover; > 8 options or multi → sheet with an optional `sheetTitle`. For a searchable list use Combobox.
- **Motion:** the check draws on `fade`; a pick holds `acknowledgeDuration` (300 ms), ignoring input but handing the page back at once (§7.1), then closes; the selected fill glides `standard`.
- **Keyboard:** the trigger opens on Enter, Space, Up, or Down (the list starts on the first enabled picked row, or the first enabled row). The list has arrows, Home/End, PageUp/PageDown, typeahead, Enter/Space to pick, and Esc/Tab/Shift+Tab to dismiss. Focus returns to the trigger.
- **Semantics:** the trigger is a button with `expanded` and its value. Keyboard focus on a row is separate from `selected`. Select, Combobox and DatePicker take `semanticLabel` and `invalid`, and respect a surrounding field's validation and label taps.
- **Don't:** use it for fewer than 3 options (use a RadioGroup or Tabs) or for actions (use Dropdown).

#### ContextMenu

- **The Dropdown, opened at a point.**
- **Triggers:** right-click; Ctrl-click (macOS); Shift+F10 / Menu key (at the focused element); **long-press 500 ms on touch**.
- **Touch:** the pressed element lifts (scale 1.02 and shadow +1 on `quick`) with a haptic (§8.6). The menu anchors at the touch point as a touch popover (≤ 8 items), else a sheet.
- **Don't:** use the iOS preview-blur; put the only path to an action in a context menu (also offer a visible ⋯ button).

#### Combobox

- **Anatomy:** an input with a chevron, a list of matching options and an empty state. A case-insensitive substring search matches `searchText` or the text label.
- **Multi:** the picks sit **inside** the field as chips before the editable text, which takes the rest of their last row and wraps with them (`ComboboxChipsRun` lays a run of chips out, then gives the text what's left of the last run, or a row of its own when too little is). A chip is 24 / 20 / 28 / 24 high — the row the padding centers in the field's height — padding 8, caption, `muted` fill, item radius (pill → full). Its remove × is an icon's size (`iconSize`) with the hit box growing to the chip's full height (never into the next chip). The field grows in height as chips wrap and springs to it on `quick`; a window resize that rewraps snaps. The chevron stays centered on the first row. Chips first, the field's leading padding equals its vertical one, so the leading chip (and each wrapped row of chips) sits evenly inset all round with a concentric radius (field radius − inset, §5) that never drops below the item radius, while text first, or text on a row of its own, keeps `controlPaddingX`.
- **Pointer:** the list anchors under the input, at least the input's width, max height 300; the input keeps focus, and the list counts as part of it, so pressing a row never takes the input's focus. A click or tap on the input opens the list (a second one leaves it open) and the chevron toggles it; focus alone (Tab) doesn't, as a Select's trigger opens only when pressed or on Enter, Space, or the arrows.
- **Phone:** a **floating panel** (§13.6), top-anchored, swiped away sideways or down: the trigger stays on the page and the panel has the field. The input is on top, focused, with the keyboard up; the panel's height doesn't follow the results. Multi-select picks toggle immediately and leave the panel open.
- **Motion:** the field's height springs as a chip wraps or unwraps (`quick`); the list blur-fades on the tier's popover tokens (§7.2).
- **Keyboard:** typing filters and the active item resets to the first enabled match; Up and Down move the active item; Enter picks it (IME-safe); Esc closes, then restores the picked text; Backspace on an empty input removes the last chip.
- **Semantics:** the phone trigger reports its value and expanded state. In the editor, keyboard focus stays in the text field; the active suggestion is a live region and selected rows retain their `selected` state. Each chip has a named remove action.
- **Do:** use it for long or open-ended option sets.
- **Don't:** autocomplete inline over the user's typing.

#### CommandMenu

- **Anatomy:** a search field (subtitle role, a line 48 high on pointer, 52 on touch, `CoilCommandMenu.searchHeightOf`) over a hairline; groups with caption headings; rows (§13.1) with icon, label, and trailing shortcut caps; an empty state; in the dialog, a footer with key hints.
- **Footer** (`CoilCommandMenuFooter`, the `footer` slot; null for none): a hairline (`border` at 60 %, like the menu's separators), then one line `controlHeight` high (36 pointer, 44 touch) whose text starts on the rows' text edge (`popupInset + itemPaddingX`). Each hint is a caption in `mutedForeground` followed by its key caps (Kbd), `buttonGap` apart (6 / 8); hints sit `gap × 2` apart (16 pointer, 24 touch) on one line, and hints that don't fit are cut at the end. The defaults (`CoilCommandMenuFooter.defaultHints`) are Select ↑ ↓, Run ↵, and Close esc; pass `hints` to localize or replace them. Screen readers skip it. A phone's floating panel has none.
- **Pointer:** a centered dialog panel, `min(560, window − 32)` wide, a fifth of the way down the window (top at 20 % of its height), at most `min(440, 76 %)` tall with the search line and footer (`CoilCommandMenu.maxHeight`, `maxHeightFraction`); the list scrolls inside. Opened with ⌘K / Ctrl+K through `Shortcuts`.
- **Touch phone:** a **floating panel** (§13.6), top-anchored, swiped away sideways or down (`CoilCommandMenu.presentationOf`, with `anchor: top`), with a stable height, so the field stays put as the results change; the search line ends in the close button (`CoilSheetCloseSlot`). The field is focused (the keyboard is the primary input). No shortcut caps, no footer. The soft keyboard's Search key runs the active row. The app must provide a visible entry point, since there's no shortcut.
- **iPad with keyboard:** the dialog, with ⌘ caps and the footer.
- **Inline:** `CoilCommandMenu.inline` puts the same field and list in a bounded space without a panel, footer or route. It doesn't autofocus by default. The host handles `onClose` instead of the menu popping a route. Tab and Shift+Tab move to adjacent controls.
- **Filtering:** by default the whole trimmed query must occur in a row's `searchText` or text label, ignoring case. Groups with no hits hide. Pass `search` to supply rows and headings in your own order, synchronously or asynchronously. Only the latest query can publish results. While waiting, `loading` replaces stale commands; `error` and `empty` distinguish a failure from no matches. Clearing restores `entries`.
- **Motion:** the dialog hugs its results; the highlight glides on `quick`. Keyboard moves bring the active row into view.
- **Keyboard:** Up and Down skip disabled rows and stop at either end. Enter runs the active row unless an IME is composing. Esc, Tab and Shift+Tab dismiss a popup, even with text in the field.
- **Semantics:** a named text field keeps focus over a menu. The keyboard's active row is selected and live; the loading, empty and error states are live regions. An explicit row `semanticLabel` replaces the visible label.

### 14.4 Layout and display

#### Accordion

- **Anatomy:** items, each a trigger row (label + chevron, trailing) and a collapsible panel (body muted, padding `controlPaddingX` sideways, 12 below). In `group` mode the items share one hover highlight and expanded items get a `hover` tint behind trigger and panel.
- **Sizes:** trigger = §13.1 one-line row; default width 288 (`group`) or full.
- **States:** the label is muted (pointer) or foreground (touch) at rest, foreground when open or hovered, and semibold when open. The chevron rotates 0 → 90° (RTL: 0 → −90°) with icon weight 533 when lit.
- **Modes:** `single` (with `collapsible`) and `multiple`.
- **Motion:** chevron on `quick`; panel height factor on `standard` with opacity on `fade` / `fadeExit`; tint on `fade`.
- **Keyboard:** each trigger is a tab stop; Enter or Space toggles; Up and Down move between triggers in a group.
- **Semantics:** button with `expanded`, and the panel is labelled by its trigger.
- **Touch:** press fill only.

#### Card

- **Anatomy:** a container (two levels above what it sits on with that level's shadow in light, one level above with a hairline in dark: 3 and 2 on the page; container radius) → [media] header (title role, description caption muted) → content → footer (actions); an optional dismiss ✕ at the top trailing corner (8 in, its hover fill at the nested radius, 12 − 8 = 4; where that's more than the round button has, as under `pill` on the pointer tier, the button moves in until its round end shares the corner's center), which the header and an inline card's trailing actions keep clear of (its 44 touch hit box included); an optional stretched action (the whole card is a link or button).
- **Variants:** `stacked` (media on top, full-bleed 16:9 image) and `inline` (media leading: a 32 tinted tile or an image 160 square).
- **Padding:** 16 (compact 12). Content and footer 12 below the header.
- **Groups:** one divided block with hairlines between cards, or `separated` (gap 8).
- **States:** a card with an action hovers (pointer) with the gliding highlight across a card grid; pressed `pressed` (touch); keyboard focus draws an inset ring.
- **Dismiss ✕:** pointer shows it on hover or focus-within; **touch always shows it**, 44 hit.
- **Card buttons:** small ghost buttons (28 pointer, 36 / 44 hit touch), caption semibold.
- **Motion:** highlight `quick`; dismiss exit is a blur-fade plus a height collapse on `standard`.
- **Do:** one primary action per card.
- **Don't:** nest cards.

#### Table

- **Anatomy:** a header row (semibold, caption muted on pointer); body rows (cells muted, foreground when the row is lit or selected); hairline cell rules (`border`); an optional empty state that holds N rows of height.
- **Sizes:** cell padding `controlPaddingX` × vertical pad: rows 36 / 28 / 44 / 36.
- **States:** the row highlight glides (pointer); selected rows merge (§8.4); press fill on touch. A header cell that sorts is pressable.
- **Overflow:** scrolls horizontally inside a ScrollArea, with its edge fades where columns are hidden. A fade, not a shadow: it is the same signal every Coil scroll region uses.
- **Motion:** highlight `quick`; selection `standard`.
- **Keyboard:** one Tab stop for the rows; sortable headers and controls in cells take their own stops. Up/Down and Home/End move the active row and keep it visible; Left/Right scroll a wide table; Space selects; Enter opens.
- **Semantics:** table / row / cell roles with column headers. Focus follows the active row. If tapping opens a selectable row, a separate screen-reader action selects or deselects it (`CoilTableLabels`).
- **Don't:** zebra stripes.

#### Banner

- **Anatomy:** [status icon, one title line tall] title (body semibold) + description (body muted) → actions (Buttons, compact) → [dismiss ✕]. An optional tinted variant (status hue 8 % background).
- **Sizes:** padding 16 (compact 12; touch 16 with a 44 ✕ hit); icon 20 / 16 / 20; gap 12.
- **Placement:** `inline` (in flow) or `fixed` (top of the viewport, under the safe area).
- **Motion:**
  - Appear: the row height opens on `standard`; then the banner fades and scales 0.4 → 1 from the top on `gentle`, 80 ms later.
  - Dismiss: reverse on the exit tokens.
  - Touch: swipe horizontally to dismiss (with velocity).
  - Reduced motion: fade only.
  - A description that comes, goes, or changes springs the banner's height on `standard` (`CoilBannerTrack.size`), the text fading on `fade`. The actions move under the text as soon as a description arrives, and back beside it once a leaving one has closed; that step is a change of layout, not a spring.
- **Semantics:** a live region (polite; assertive for destructive); the ✕ is labeled "Dismiss".
- **Keyboard:** when the banner closes with focus inside, focus moves past all its actions to the next control.
- **Don't:** stack more than 2; use it for transient confirmations (use inline feedback).

#### Breadcrumb

- **Anatomy:** a single row of crumbs (body, muted; the current page foreground, not a link). Each crumb ends in a chevron separator (14, muted). "…" opens a menu of the hidden crumbs.
- **Sizes:** crumb height `controlHeight` (28 on pointer compact by default; 44 hit on touch), padding 6.
- **Collapse:** when the row overflows, the middle crumbs collapse into "…". On phones only the first, "…", and the last two show. The full names of truncated crumbs are reachable in the "…" menu, not only in a tooltip.
- **Motion:** the highlight glides across crumbs on `quick` (pointer).
- **Keyboard:** native Tab order; Enter follows or opens.
- **Semantics:** navigation, labeled "Breadcrumb"; the current page has `selected`.

#### ThinkingSteps / ThinkingIndicator

- **ThinkingSteps:**
  - Grid: start at the surrounding text edge. The trigger's hover fill and focus ring extend into the gutter; its ink doesn't move in. With a leading glyph, the trigger and steps share one text-scaled icon square and one `gap` to the label. Center dots and smaller glyphs on that axis, beside the first line. Without a leading glyph the summary starts flush; steps keep their icon column. Mirror in RTL.
  - Anatomy: summary (body, semibold when open) and chevron → steps (panel padding 4 top, 12 bottom; 6 above and below each step). Title (regular body) → detail (muted body, 4 below) → sources (small solid badges, 8 below, gap 6) → image (max 200 wide, 8 below). Width 320, max full.
  - Connector: a 1 px `borderFaint` rail joins consecutive glyphs across the row seam, including single-line steps. Leave 4 around the dot or icon square. The rail follows the row's height as text wraps or content changes; a new connection fades in on `fade`.
  - Motion: disclose on `standard`. Crossfade changed words in place, keeping the summary anchored. Key steps by identity: rows open and close on `gentle`; changed sections resize from the top, taking their gap with them. A reversal continues from the current frame. Outgoing content is inert. Reduced motion keeps fades, not travel.
  - Status (`CoilThinkingStepStatus`): when closed, the active summary shimmers. When open, let the running step carry the cue: an 8 dot in `foreground` breathing between 55 % and 100 % size and opacity every 1.3 s. Done (default) is a 6 dot in `glyphColor`; error is a 6 dot in the error color. A `leading` glyph replaces the dot. Screen readers hear the title, then "In progress" or "Failed". Reduced motion stills the dot and sweep; say what's happening in words ("Searching…").
- **ThinkingIndicator:**
  - Anatomy: [glyph 20 / 18, muted] label (body muted). The width is reserved by the longest word.
  - Motion: the word cycles every 4 s; the incoming word rises 80 % → 0 and fades on `standard`, the outgoing word rises out on `standardExit`. The words are a parameter. Reduced motion: crossfade only, every 4 s.
  - Semantics: a live region (polite), announced once per change at most every 4 s.

#### CarouselDots

- **Anatomy:** a row of 6 dots 12 apart. The current dot is a 24 pill, either solid or filling with progress. Track `foreground` 15 %, fill 40 %.
- **Pointer:** each dot has its own 18 round click target; the highlight glides across dots. For screen readers the row is still one adjustable control.
- **Touch:** the group is **one adjustable control**, 44 high. Tap or drag along it to scrub; swipe the carousel itself to page. Single dots don't get 44 boxes.
- **Motion:** pill width 6 ↔ 24 on `standard`; fill driven by progress. The dots never advance by themselves: autoplay belongs to the carousel that owns them, which stops it under reduced motion.
- **Semantics:** adjustable, "Slide 2 of 5". A single slide announces its position without an adjustable role or a tab stop.

#### ChatMessage

- **Anatomy:** attachments (FileThumbnails 80, gap 6, aligned to the sender's side) → bubble → meta row (time caption muted and actions as icon-only ghost buttons, gap 2).
- **Sizes:** max width 80 %; text is subtitle role; bubble padding 14×8 (compact 12×6; touch 16×10).
- **Variants:**
  - user: a bubble in `pressed`, container radius, aligned to the end;
  - assistant: no bubble, full width, aligned to the start.
- **Meta row:** pointer shows it on hover or focus within the message; **touch always shows it**. Long-press on touch opens a context menu (Copy, Retry…). A Copy action uses the shared copy feedback: its icon is `CoilCopyGlyph.listening(controller: ...)` and it calls `CoilCopyController.copy`, so it shows a copy glyph that cross-fades to a check like InputCopy.
- **Motion:** enter fade + rise 8 + scale 0.96 → 1 on `standard`, from the sender's bottom corner; earlier messages slide to make room on `standard`.
- **Action names:** an action's `label` is its menu row's text and, on pointer, the tooltip of its icon-only button (one tooltip group across the meta row, so the bubble glides between actions). Touch shows no tooltip: the long-press menu already shows the labels. As with IconButton, the icon names the icon-only button for screen readers, so give it a `semanticLabel` (`Icon`, `CoilIcon`) or wrap it in `Semantics(label: ...)`.
- **Semantics:** each message is a container labeled with sender and time. An action's button reads "button, <its icon's `semanticLabel`>"; its menu row is named by its visible label. On pointer, screen readers can activate the buttons without hovering first.

#### Markdown

- **What it is:** `CoilMarkdown` renders GitHub-flavored markdown for reading, such as an assistant's reply: headings, paragraphs, nested and task lists, quotes, rules, fenced code, tables, emphasis, strikethrough, inline code and links. It is built for text that streams in. It lives in `package:coil/markdown.dart`, uses only the foundation, primitives, Button and `package:markdown`, and nothing else in Coil imports `package:markdown`, so it can become its own package.
- **Type and rhythm (`CoilMarkdownStyle`):** sizes and gaps are multiples of the ambient body size. H1 1.25×, H2 1.125×, H3–H6 1×, all `emphasis` weight, H1 with -0.2 tracking. 1.25 body sizes above an H1 or H2 (1.0 above smaller headings), 0.4 below any heading, 0.75 between other blocks, 0.3 between list items, 1.0 around a rule. Markers (bullets, numbers, task boxes) and quote text in `mutedForeground`; rules, quote bars and table lines in `border`; code on `muted` at 0.9× size.
- **Blocks:** a bullet or a tabular number in a 1.5-size gutter; a task item's box (0.875 size, a quarter of it as radius) is outlined in the marker color, filled with the theme's check when done, and is checked or unchecked for screen readers; a quote has a 2 px bar at its start and muted text; a table scrolls sideways, sizes columns to content, follows each column's alignment, and sets its header row in `emphasis`; a code block (item radius) has its language in muted caption, a ghost Copy button (shared copy feedback), and code that scrolls sideways.
- **Streaming (`CoilMarkdownSession`):** blocks that later text can no longer change are parsed and built once and reused; only the tail is parsed again per update. A blank line at the top level, outside code fences and HTML blocks that may hold blank lines, followed by a line at column 0 that can't continue the block before it (after a list, not another item), is a boundary. Link reference and footnote definitions can change earlier text, so a document with any is parsed whole. An edit starts over.
- **Unfinished syntax (`completeMarkdown`):** while `streaming`, a display copy of the last block is repaired: `**`, `~~` and an opening `*` close in the order they opened, before trailing spaces; inline code closes; a link whose URL is arriving closes with `)`. A marker with nothing after it yet is dropped. It writes no closer that might not pair, and leaves an open fence alone.
- **Motion:** a block that arrives after the first build grows its height on `gentle` and fades in on `fade` 80 ms later (`CoilCollapsible`), so text below never jumps. Blocks present at the first build show at once, so a reply loaded from history doesn't animate.
- **Copy:** a code block's Copy is disabled until the block can no longer change.
- **Extension:** `inlineSyntaxes` and `blockSyntaxes` add `package:markdown` syntaxes; `inlineBuilders` and `blockBuilders` draw elements by tag. Math is a syntax that writes `math` elements plus an inline builder; a highlighter is a block builder for `pre`. `onTapLink` makes links tappable; `trailing` ends the last line while streaming.
- **Semantics:** headings are header containers; task boxes are checked or unchecked; Copy reads its `copyCodeLabel`.

#### Reveal

- **What it is:** a screen settling in. `CoilReveal` blur-fades its children in one after another on first build (`CoilBlurFade`). Rebuilds don't replay it, and nothing moves on scroll. A Reveal that's built anew (a new route, a lazy list building it again) plays again, as a fresh subtree should.
- **Presets:**

  | Preset | Step | Motion (in / out) | Look when hidden |
  |---|---|---|---|
  | `product` (default) | `stagger` (60 ms) | `fade` / `fadeExit` | blur 1.5, scale 0.96 |
  | `subtle` | ⅔ `stagger` (40 ms) | `fade` / `fadeExit` | blur 1.5, scale 0.96 |
  | `landing` | 5⁄3 `stagger` (100 ms) | `gentle` / `gentleExit` | blur 1.5, scale 0.94, 12 px below |

  `landing` is for the part of a landing page on screen at load.
- **Steps:** child 1 at once, then one step per child. `CoilRevealSteps.blocks` (a screen's panels) staggers 3 steps and brings the rest in with the 4th; `.items` (a list's rows) staggers 7.
- **Hiding:** `visible: false` hides the children with the same stagger, in the same order, on the exit motion. `true` reveals them again. A flip halfway turns each child around from where it is. Hidden children stay mounted but take no pointer, focus, or semantics.
- **Loading:** `CoilSkeletonSwitcher` swaps a skeleton for the loaded content. Put the loaded content in a `CoilReveal` with `.items`, and its rows arrive one by one.
- **Reduced motion:** `stagger` is zero, and the blur-fade only fades. Every child fades in or out at once, on `fade` / `fadeExit`, `landing` included.
- **Do:** wrap the main column or a list. Keep headers, sidebars, and footers outside, so the frame stays still.
- **Don't:** trigger reveals on scroll.

#### ScrollArea

- **Composition:** it wraps the consumer's own scrollable (a `ListView`, `CustomScrollView`, `SingleChildScrollView`, ...) and never builds one. With no controller given, it provides one through `PrimaryScrollController` on every platform, along its axis, so a child with no controller of its own scrolls with it; given one, the child takes the same. A debug assert names the fix when the child doesn't attach.
- **Physics:** the app's ambient `ScrollBehavior` decides physics, overscroll, and drag devices (§9.2); the area only replaces its scrollbar with Coil's.
- **Edge fades (`CoilScrollEdgeFade`):** each edge fades in as content scrolls away from it, up to 32 (or a length per end, `startExtent` / `endExtent`, for an end with something over it, such as a chat's composer), following the scroll direction (RTL, reversed lists). The amount springs on `fade`. The ramp is eased, not linear, so it has no visible start or end. Over a known solid background the fade is painted in that color on top; elsewhere it masks the content, which costs an offscreen layer.
- **Pointer scrollbar:** 4 wide, widening to 6 on hover; 2 from the edge and 4 from the ends; `foreground` 8 % (12 % hovered, 16 % dragging); radius full. It shows while scrolling or hovered and hides 600 ms later. The hide is `RawScrollbar`'s timed fade over the `fade` token's duration, not a spring: `RawScrollbar` owns that animation and exposes no way to drive it.
- **Touch:** a thin overlay bar in Coil's colors (3 wide) that shows only while scrolling and can't be grabbed. Flutter draws no OS scrollbar, so this stands in for it.
- **Keyboard:** the viewport is focusable when it scrolls; arrows, Page, and Home/End scroll; the focus ring is inset 1.
- **Don't:** nest scroll areas on the same axis.

### 14.5 Shell and composites

#### AppBar

- **Anatomy:** `[navigation] heading [actions]` on the page surface. The compact heading is a `title` over an optional `muted.caption` for context. No shadow, raised strip or extra boxes around the icons.
- **Placement:** use `CoilAppBar` above a scroll view in a `Column`, or `CoilAppBar.sliver` first in a vertical `CustomScrollView`. Both sliver sizes pin the controls and compact heading. Neither form needs a scaffold or shared controller. The bar clears the physical top and side safe areas. Its minimum row is `max(controlHeight, minHitTarget)`, with `popupInset` above and below. A regular touch ghost button sits 4 from the side so the glyph starts on the 16 page gutter.
- **Large title:** set `large: true` on the sliver. The heading and optional subtitle scroll up with the content as one `CoilBlurFade` shrinks them around the same leading corner, then reveals them in the toolbar. Reduced motion removes scale and blur. After a drag or fling ends within the measured collapse range, `CoilScrollSpring` settles the scroll position on `gentle`: open below halfway, closed from halfway on. Only snap if both endpoints are reachable. Wheel and programmatic scrolling keep their own positions. At rest the heading is always readable.
- **Scrolled content:** both sizes let rows pass behind the pinned toolbar. The gradient starts inside its lower half, quickly becomes opaque toward the controls and tapers over 256 logical pixels below the bar. No backdrop blur. With `fadeExtent: 0`, a `border` hairline replaces the gradient only when content scrolls under the toolbar. Set `fadeStartExtent: 0` on a surrounding `CoilScrollArea` to avoid fading the top twice.
- **Fit:** iOS and macOS center the heading on the safe width, shifting only enough to clear the controls by `buttonGap`. Elsewhere it starts after navigation, or on the page gutter without it. `centerTitle` overrides the convention. When the heading won't fit it moves as a unit below the controls. Both lines scale and only ellipsize at the full text width. Layout changes keep actions mounted and focused.
- **Navigation:** a pushed route implies a `chevronStart` Back button, a full-screen dialog a `close` button. Both ask the nearest navigator to `maybePop`; the route owns gestures and system back. An explicit `leading` wins (the catalog uses its sidebar trigger for peer pages). Directional glyphs and slot order mirror in RTL.
- **Actions:** one or two ghost icon buttons with accessible names, further choices in a menu. Controls keep their own press, focus, keyboard and touch behavior; the action group wraps rather than clipping. The title alone is the heading in semantics.

#### Sidebar

- **Anatomy:**
  - a scaffold holding the sidebar and the page (`body`);
  - the panel: header, scrolling content, footer;
  - groups: a caption label (32 row; a toggle with a chevron when collapsible) with 1–3 actions, then menu rows;
  - menu rows, two levels deep (sub-rows indented so their labels line up with the parent's, rows 28);
  - callouts in the footer, one card or a stacked pile;
  - the trigger (a ghost icon button in the page) and the rail (pointer only, an 8 grab strip on the inner edge).
- **Sizes:**
  - width 256, resizable 160–360 by the rail; dragging 56 past the minimum folds it;
  - rows 32 / 28 / 44 / 36, padding 8, icon 16 / 14 / 20 / 16;
  - **one 24 rhythm:** every action, badge, and chevron is a 24 box (16 icon, gap 4), its center 26 from the inner edge, from header to footer; touch hit 44;
  - the phone drawer `min(320, 85 % width)` (`CoilDrawer.maxWidth`, `CoilDrawer.widthFraction`).
- **Variants:** `sidebar` (a flush column with an edge hairline), `floating` (a surface card inset 8), `inset` (flush rows; the page becomes a raised card with an 8 margin that gives way on the sidebar's side as it opens).
- **Side:** `start` or `end`, following the text direction. The rail, the drawer, the peek edge, and the default key follow it.
- **Folding:** `offcanvas` slides the sidebar off the edge and returns its width to the page; `none` is a static column (no rail, shortcut, or drawer), as in the settings dialog. **There is no icon-only rail by design:** icon-only rails make navigation harder to recognize and leave section labels and actions with nowhere to go. Peek brings the full sidebar back on demand instead.
- **Header and footer:** stack parts vertically (each on its own row, actions as menu rows) or horizontally (`CoilSidebarBar`: the primary part, then 1–3 icon actions on the 24 rhythm).
- **Callouts:** a pile of cards, front first, laid out by `CoilCardStack` (also used by QueuedStack):
  - **Folded:** up to 2 cards peek 12 behind the front card, each 5 % smaller, measured from their top edges so cards of any height peek evenly. Only the front card's controls are interactive; tapping a peeking card fans the pile out instead of triggering controls underneath.
  - **Fanned out:** cards stack by their measured heights separated by the tier's `gap`. Inline cards fan out on pointer hover or focus-within (Tab or typing in a field), and on touch when tapped until a tap outside. Banners never fan. Every fanned-out card accepts taps, hover, text input, and focus; Tab walks front to back.
  - **Dismissal and keys:** a dismissed card fades in place while the next card moves forward on `standard` without collapsing height inside the pile. Every card requires its own key (missing keys assert in debug builds) because the pile tracks cards by key. Under reduced motion, a custom `callouts` spring becomes instant.
- **States:** rows are muted → foreground when lit; the active row has the `pressed` fill with semibold (ghost width), its own glide per level; one hover highlight glides across all groups and levels in the sidebar, with disabled rows, separators, and static group labels sharing their space equally between adjacent available rows (collapsible group headers and header actions keep their own hover); disabled 50 %. A collapsible group label raises its contrast on hover and reveals its chevron; a folded group keeps the chevron. On touch the chevron always shows.
- **Row actions:** menu entries (an action, or a submenu such as the overflow ⋯). Pointer shows them as 24 icon buttons on hover, focus, or while their menu is open, and the label claims their width only then; a right-click opens all of them as a context menu. **Touch shows only the last one** (the ⋯, rightmost by convention; a lone action shows as is), 44 hit, and a long-press opens all of them as a context menu with the haptic lift, as DataTable does, so the label keeps its width at large text.
- **Pointer behavior:**
  - `[` (`]` for a sidebar on the right) or ⌘B / Ctrl+B toggles it while focus is inside the scaffold; the innermost scaffold answers; never while typing in a field. With nothing focused (at launch), the outermost scaffold takes focus, so the key works at once. The scaffold is a focus scope, so focus a folding sidebar drops stays inside and the next press still works.
  - Opening and closing run on `gentle` / `gentleExit`. A rail drag sets the width 1:1; a fold or reopen during the drag springs on `standard`, and once it lands the drag tracks 1:1 again. The space taken is the width times how open it is, two separate tracks.
  - Peek: hovering the folded edge (or the folded trigger) 150 ms, or clicking the edge, floats the sidebar out as a card over the page on `standard`. It holds while the pointer is within 8 of the card (a tooltip or menu over it doesn't count as leaving) and lets go 250 ms after it leaves; Escape or a press elsewhere dismisses it. Peeking never pins it open.
- **< 768 (the scaffold's width): a drawer** (`CoilDrawer`) on `standard` / `standardExit` (the `drawer` track's spring both ways when set; instant under reduced motion). The page and each panel slide as their own layers, and keep their state if the reveal changes.
  - **Touch: revealed from behind.** The sidebar sits underneath the page, and the page slides aside by the drawer's width to reveal it:
    - **Sidebar reveal and page veil:** the sidebar fades from 40 % to 100 % opacity and scales from 0.95 to 1 anchored at the page's edge, tracking the finger (`drawerTransition: CoilDrawerTransition`; reduced motion keeps the fade and drops the scale; an optional `CoilDrawerTransition.scale`, default 1, can also shrink the page). The page recedes under a veil — lightened in light mode (white at 35 %) and dimmed in dark mode (black at 15 %) so it always reads as pushed back (`CoilDrawerLook.behindScrim`, `.behindVeilAlpha`, `.behindScrimDark`). Tapping the veiled page closes the drawer.
    - **Edge separation:** centered shadow blurs separate the page from the sidebar along its vertical edge — step 7 at 50 % alpha in light mode and step 8 at 70 % in dark mode (`CoilDrawerLook.edgeShadows`, `.edgeShadowLevelLight`/`Dark`, `.edgeShadowAlphaLight`/`Dark`) — paired with a `border` hairline. All of these fade in with the slide and disappear at rest.
    - **Screen corner radius:** as soon as the page moves, it adopts the device's screen corner radius (read once via `CoilScreenRadius`) and squares up again once fully closed. When the platform can't report a valid radius (a failed or early query, which retries once, an unknown device, or a value over 64 or a quarter of the screen), phones fall back to 40 on iOS and 24 on Android; desktop, web, and square Android screens stay square.
    - **Styling:** configured through `CoilSidebarStyle`'s `drawer…` fields (filled by its `fallback`); the drawer itself takes a single `CoilDrawerLook`.
  - **Pointer (a narrow desktop window): over the page**, a raised panel sliding in from the sidebar's edge with the `scrim` token (20 %, dark 30 %).
  - **Opening by drag (touch):** a horizontal drag anywhere on the page, read with a scroll-aware drag detector: a horizontal scrollable (carousel, page view) scrolls first and hands over only when the drag starts at its edge, so flicking back through a carousel never opens the drawer. Once that drag moves the drawer it keeps it in both directions, so moving back follows the finger instead of jumping to the carousel; only when the page is back at rest (or, for a drag that started open, back fully open) does the scrollable scroll again, in the same gesture. On a route iOS can swipe back, a start-side drawer leaves that swipe to the route. The pointer tier opens only through the trigger or the keys.
  - **Both sides:** nest a start and an end scaffold. A drag opens the side it heads for, and opening one closes the other.
  - It stays a descendant of the scaffold (not a route), so it always shows the app's current state.
  - Dragging follows the finger and releases into the spring with its velocity: a fling decides by direction, a slow release by position (past half opens).
  - It **closes on navigation** (a row pick), on a press on the page or scrim, Escape, and system back.
  - Focus moves into it and returns on close.
- **Persistence:** `CoilSidebarController` holds `open` and `width`. The app saves them and restores them by creating the controller; Coil stores nothing. The drawer and peeks never change `open`.
- **Keyboard:** Tab walks the sidebar as one column (header, scrolling content, footer) regardless of its scroll position. Roving within each menu: Up and Down; Right and Left expand and collapse sub-trees; Enter navigates; the ring travels. Group labels are tab stops that Enter or Space folds. A folded sidebar leaves the focus order.
- **Semantics:** a navigation landmark when the sidebar has a label (each needs its own); the active row is `selected`; collapsible labels are buttons with `expanded`; the rail offers increase, decrease, and tap; the drawer is a named route scope, and while it is open the page is hidden from screen readers except for its dismiss action.

#### SettingsDialog

- **Anatomy:** an `xl` dialog frame, `min(640, window − 64)` tall: a static sidebar of sections (208 wide, the `hover` wash, no hairline) beside a panel with the section's heading, description, and a scrolling body of setting rows.
- **Setting row:** label (body) and an optional description (caption, muted) at the start, the control at the end, 16 vertical padding, hairlines between rows. A toggle row is one tap target, and one semantics node named by the label and description (§ Field).
- **Compact (< 600):** the sidebar hides and a select at the top of the panel picks the section, under the dialog's title.
- **Touch, phone:** it opens as a sheet, like a form dialog: the title moves into the sheet's header beside its one close button, and the section select and rows sit under it at the rows' 16 inset.
- **Keyboard and semantics:** as the dialog and the sidebar; the title names the route; the close button sits in the corner.

#### Calendar

- **Anatomy:**
  - caption: the month title, a button "November 2026 ⌄" (body, semibold, a ghost-style fill on hover and press, the focus ring) at the start, and the ‹ › arrows at the end. The title zooms out to the month view (below), where it names only the year ("2026 ⌃");
  - weekday row (caption muted, locale first day);
  - a 6 × 7 day grid (body, tabular), **always 6 rows** so the height never jumps.
- **Cell sizes:** square, the control height (36 / 28 / 44 / 36), grown by as much as the text scale grows the line box (the padding doesn't scale).
- **Width:** seven cells when it can choose (a popover hugs it). A wider space it's given is filled until the days are 30 % past their natural side (a sheet on any phone, up to 430 wide); past that the calendar centers at that width (a tablet sheet), so **days are always square** and never stretch into wide rectangles. The cell's fill is the natural-size square in the middle of each cell. A narrower space is shared: the rows shrink to stay square (measured inside the focus ring's inset, so the columns and rows match) and the numbers scale down rather than wrap.
- **Alignment:** the title's text starts on the days' leading edge and the › glyph ends on their trailing edge; the title and the arrows are ghost buttons whose padding hangs outside the grid. The days' edge is the calendar's box less its focus-ring room (`CoilCalendar.edgeInsetOf`); whatever sits under a calendar and should line up with it (a footer, a time band) insets that much. In a date picker's sheet that edge is the sheet's 16 text inset, shared by its title and footer; in its popover, the popover's padding.
- **Hit area:** each day takes the tap on its whole cell, with no gaps between days or rows; a tap in the focus ring's inset at either edge of the grid picks the edge day.
- **Day states:**
  - outside the month: muted 60 %;
  - today: semibold with a 4 `brand` dot;
  - selected: `foreground` fill with `background` text;
  - range: a `selection.fill` band per week row (merged-selection block, rounded at the ends) with the endpoints filled;
  - disabled: 40 % and struck through for "booked";
  - hover (pointer): the gliding highlight; in range picking, the highlight *is* the proposed end.
- **Months:** pointer and tablets show 2 side by side when they fit; phones show 1. The days scroll **vertically** and continuously (Motion, below); the grid shows six rows of the weeks, never a month's page.
- **Weeks:**
  - **Chunk ownership:** every week row belongs to exactly one month — the month whose 1st it contains — so each month is a 4- or 5-row chunk running from the week containing its 1st up to (not including) the week containing the next month's 1st. No week is duplicated or left blank; a trailing day that ends mid-week (such as Nov 30) lives in the next month's chunk alongside Dec 1.
  - **Outside-month muting:** days are muted relative to the **month named in the title**, not their chunk's month, so resting on a month looks like a standard calendar grid. After the last month, a half chunk of the following month fills out the six rows when the last month is at the top.
  - **Shared grid behavior:** chunks preserve the gliding hover highlight, selected fill, and focus ring; the keyboard focus ring follows its day into whichever chunk holds it.
- **Title follows the scroll:** the title names the month whose chunk holds the middle of the grid (three rows down), so it changes mid-scroll while the finger is still down (and back, if the scroll returns), not when it settles. The old and new names swap with the blur-fade (`MotionSizeSwitcher` with `CoilBlurFade` on `fade` / `fadeExit`, the width springing on `standard`). Large text in a narrow calendar scales the title down rather than cut off the year. It's announced (live region) as "November 2026".
- **Month view:** tapping the title (or pressing Enter/Space on it) zooms out to a vertical scroll of years, filling the exact weekday-row and day-grid area so the calendar's dimensions stay constant:
  - **Layout and states:** each year renders as **four rows of three months** with no per-year heading (the title shows the year once, e.g., "2026 ⌃", with the chevron pointing up). It opens on the current month's year: the picked day's month uses the selected fill, the current month is semibold, and the keyboard's active month gets an `active` wash when it isn't the picked one. Months outside `firstDate` / `lastDate` are dimmed and non-interactive, and scrolling bounds to their years. Picking a month zooms back to its days.
  - **Scrolling:** behaves like the day grid (Motion, below) with years as chunks, coasting to year boundaries. The arrows (⌃ ⌄, `chevronUp` / `chevronDown`) step by one year ("Previous year" / "Next year"). The title updates mid-scroll with a blur-fade to the year in the middle of the view, moving the keyboard's month into that year; tapping the title or pressing Escape zooms back into that month.
  - **Zoom:** spatial, anchored at the title's corner. Days shrink to 90 % and fade out while months settle from 110 % to 100 % and fade in (reversed when returning), scaling on `standard` / `standardExit` (dropped under reduced motion, keeping `fade` / `fadeExit`). The title springs from "April 2020" to "2020" on `standard` with the year anchored at the end, while the month name blur-fades and slides out past the start edge; the chevron rotates with it. The hidden view ignores pointer, focus, and semantics, and focus transfers when it was inside the calendar.
  - **Keyboard:** one focus stop; arrows move a month (Up/Down a row of three), PageUp/PageDown a year, Enter or Space picks, and Escape returns to the days of the month named in the title without closing a popup. Moving into another year scrolls to it. Horizontal arrows mirror in RTL.
  - **In a sheet:** uses `CoilSheetRoute.scrollBehaviorOf` like the day grid, so a downward drag at `firstDate`'s year dismisses the sheet while drags elsewhere scroll years.
- **No selection chip in the header.** The header holds only the title and the arrows: a chip naming the picked day beside them read like a second title. A date picker names its draft in its footer instead (DatePicker, below).
- **Motion:** the weeks scroll under the finger, vertically, with the platform's momentum, and **land on a month boundary as the end of that same momentum** (the same for the month view's years):
  - a fling coasts on the platform's friction to where it would have stopped, and stops at the month boundary nearest to that: the friction curve re-aimed at the boundary (an exponential decay from the release velocity, `x(t) = x₀ + v/k · (1 − e^(−kt))` with `k = v / distance`), so it leaves the finger at its velocity and stops exactly on the row, without a spring's tail. It never recoils. A decay that would take more than 2.4 s to reach 95 % (`k < 1.25`) or less than 120 ms (`k > 25`) is a spring instead;
  - **springs on `standard`** from the release velocity: a drag let go in the middle of a month (it goes to the nearest boundary, either way), a short fling that lands where it began, a fling whose nearest boundary is behind it, and the decays above;
  - reduced motion keeps the coast (it's the user's momentum) and ends on a stiff critically damped spring instead of `standard`; no flourish;
  - overscroll at the first or last month is the platform's;
  - **mouse wheel:** a notch is far less than a month, so Flutter's own wheel (jump, then settle to the nearest boundary) would spring back. The wheel moves the boundary it's heading for instead: each time it has moved half a row the same way it steps to the next month (or year) in that direction, and springs there on `standard`. Notches in a row, even before the spring settles, add up (three notches, three months), a finer wheel's events add up to a step, and a reversal turns around;
  - the arrows, PageUp/PageDown, and keyboard moves into the next month scroll a month on `standard` and keep the speed of a scroll they interrupt; a jump of more than one month (Shift+PageUp, a month picked in the month view) is a cut. A trackpad scrolls like a finger; a mouse drag doesn't scroll.
  Highlight `quick`; range band `standard`.
- **Haptics:** `toggle` as a time column passes a row; `pick` when a finger picks a day (not on a click, Enter, or Space, as in the select's list). Scrolling months plays none, as in iOS's calendar.
- **Keyboard:** Tab reaches the title, the arrows, then the grid. Arrows move the day; PageUp/PageDown change the month; Shift+PageUp/PageDown change the year (a move out of the month scrolls to it); Home and End go to the week's start and end; Enter selects and submits (`onSubmitted`, which a date picker confirms with); Space only selects.
- **Semantics:** keyboard focus follows the current day or month independently of selection. Grid cells carry full-date labels; previous and next month are semantics actions (the buttons, ⌃ ⌄); the rows scrolled out of view are left out; the title is a button named by `monthLabel`, with the `chooseMonthLabel` hint and an expanded state; in the month view it's named by `yearLabel` ("2026"), with the `showDaysLabel` hint ("Back to the days of November 2026"); month cells carry "Month Year" labels and selected/enabled states.

#### DatePicker

- **Trigger:** like a Select trigger: [calendar icon] label ("Wed Nov 13", "Nov 13 – 15", placeholder muted), plus an optional clear ×. Width is stable: reserved for the widest label in the locale.
- **Sizing:** the popover hugs the calendar's seven cells, not the field's width (`CoilAdaptivePopup.minWidth: 0`); a floating panel's or sheet's calendar fills its width up to days 30 % past their natural side and centers past it (Calendar § Width); the time columns are as wide as the calendar above them. A popover and a portrait panel or sheet scroll when the window is too short, by their edge: the calendar's own vertical drag scrolls its months. A short desktop window keeps the time under the calendar and scrolls.
  - **Landscape phone** (touch tier, wider than tall and under 600 tall, in a floating panel or sheet): lays out side by side without scrolling by default:
    - **Calendar column (leading):** row heights size from the panel's available height (caption, weekday row, and six weeks fill it exactly, smaller than 44 touch cells and never past the calendar's maximum). Columns expand up to their natural width so numbers don't crowd, while each day's fill remains a square of the row height centered in its cell. Days start on the panel's 16 text inset.
    - **Trailing column:** holds the time columns in the middle and the summary footer at the bottom (summary leading, Done trailing, or summary stacked above Done if it would exceed two lines beside it; with no time picker, the footer sits bottom-aligned). The footer ends on the 16 text inset.
    - **Header and close button:** without a title, the close button sits concentric with the column's top corner and the caption row centers vertically on it (no separate header line, saving height); time columns shrink before overlapping the close button. A `sheetTitle` also omits the separate header line, sitting leading on the close button's line (one line, ellipsized) so day cells stay just as large.
    - **Large text fallback:** if text scaling causes the trailing column to outgrow the panel height, the panel body falls back to scrolling.
- **Pointer / tablet:** a popover with Calendar; presets in a 152 column on the leading side (below when narrow); the time is a `CoilTimeField`, typed in segments (below); no list.
- **Phone (touch, the window's shorter side < 600, in either orientation): a centered floating panel (§13.6, `CoilModalAnchor.center`) built for the thumb.** It hugs its content in the middle of the room the window leaves, swiped away sideways or down (which cancels), over the scrim. The calendar's weeks and the time columns scroll without end, so a drag down on them scrolls them; a drag down from the header, the footer, or the gaps dismisses it. A sheet is still available (`presentation: sheet`), with the same content.
  - Caption row (title role; the ▾ opens the month/year grid) → one month, 44 cells, **vertical scrolling** that lands on a month, fixed 6 rows.
  - Presets: a horizontally scrolling chip row (Today, Tomorrow, Next week…).
  - Time: chips ("Start 11:00", "End 12:45"). Tapping one pushes the **time page** inside the sheet on `standard`, with a "‹ Date" back row.
    - The time page is **two snap columns** (hours | minutes in the minute step), flat rows: a line of body text in tabular figures and the tier's gap (28 pointer, 34 touch at 1×, grown with the text scale), **five visible**. The rows fade out toward the top and bottom over two rows (the scroll edge fade). A selection band in `active` with the day cells' radius sits across the center; the center row and the colon are foreground semibold and the others are muted. The columns are a day and a half wide each.
    - The columns snap on `standard` with the fling velocity. No 3D wheel.
    - **12 / 24 h** follow the locale (`MediaQuery.alwaysUse24HourFormatOf`): 00–23, or 1–12 and a short, non-looping **AM / PM** column after the minutes, in the same look and snapping.
    - **Tap a number** above or below the band and it glides into the band on the same `standard` spring (the wheel's rows tick as they pass, as for a drag). A tap that only stops a fling is not a tap on a row.
    - **Tap the picked number, or the band, to type** (the iOS 17 time picker): a hidden number input takes focus and the number pad opens. The digits fill the hour then the minute ("1", "4", "3", "0" is 14:30; on a 12-hour clock AM / PM stays), the columns glide to what's typed, and the focus ring shows on the band while the pad is up. Done on the keyboard, a tap on another row, or a tap outside ends it. A minute typed between steps lands on the nearest one.
    - A duration caption ("1 h 45 min") sits under the end column.
    - **Keyboard** (each column is a tab stop): Up / Down step (as in a list, Down goes to the larger value), Page Up / Page Down step 6 hours or 15 minutes, Home / End go to the first and last value, Left / Right move between the columns (mirrored in RTL). Digits type into the column with a two-digit buffer and a one-second pause ("1" then "4" is 14; a digit that can't start a two-digit number, like "7" for an hour, is whole at once); "a" / "p" set AM / PM.
  - Footer: a summary footer (§13.5) pinned as the panel's footer (`CoilSheetPanel.footer`, 16 from the sides): the draft on the leading side, **Done** (primary, `CoilCalendarLabels.confirm`) at its own width on the trailing side. Clear (ghost) joins Done in range mode, before it.
- **Time field (`CoilTimeField`, pointer and tablets with a keyboard):** a hairline field in the Input's look (control height, padding, border darkening on focus, hover fill; no ring) reading like typed text, "14:30" or "2:30 PM": tabular segments that hug their digits, the colon's own spacing between them and a word space before AM / PM. It keeps the width of the widest time ("23:59", "12:59 PM") with its text on the Input's text inset, so nothing moves as the hour gains a digit. One tab stop; the focused segment gets the `pressed` fill, painted 2 around its text without moving it. In the popover it sits under the calendar on the days' trailing edge, with a muted "Time" label (`CoilCalendarLabels.time`, skipped by screen readers) on the leading edge.
  - Click a segment to select it; Tab comes in at the hour. Left / Right or ":" move between segments (mirrored in RTL). Up / Down step with wrapping and no carry; Page Up / Page Down step 6 hours or 15 minutes; Home / End go to the first and last value; a scroll wheel over the focused segment steps it.
  - Digits type into the segment and move on by themselves: an hour waits for a second digit unless it can't take one ("3"–"9" on a 24-hour clock, "2"–"9" on a 12-hour one), minutes move on after two digits (to AM / PM on a 12-hour clock). Backspace forgets the digits typed so far; a pause of a second does the same. "a" / "p" set AM / PM. Paste takes "1430", "14:30", "2:30 pm", "2:30PM" and ignores anything else.
  - Arrows and Page keys step the minute by `minuteInterval` (from a minute between steps to the next step in that direction); a typed or pasted minute is kept exact.
- **Footer summary:** in the panel (or sheet), the footer's leading side names the **draft** Done will confirm, not the last confirmed value, so the selection stays readable however far the calendar has paged or zoomed, and follows every pick and every turn of a time column. `CoilCalendarLabels.summary` shows it, `summaryLabel` names it for screen readers:
  - date: "Fri, Nov 22, 2019" ("Selected: Friday, November 22, 2019");
  - with time: "Fri, Nov 22, 2019, 14:30";
  - range: "Nov 13 – 15, 2026", "Nov 28 – Dec 3, 2026" across months, "Dec 29, 2026 – Jan 2, 2027" across years;
  - nothing picked: nothing, beside the disabled Done. The field says what to pick; the footer only says what Done would confirm.
  - A popover has **no** footer: it applies each pick at once, so the field under it already shows the selection.
- **Confirming:** a panel or sheet holds what's picked as a draft until Done; a popover applies each pick at once (`onChanged` per pick), so closing it is done and there is nothing to cancel.
  - **Panel or sheet (date, or date and time): Done confirms.** The close button, the scrim, a swipe sideways or down, back, and Escape cancel; reopening starts from the value. It is a modal task, and it already has its close button as the Cancel, so the footer holds the one primary action.
  - **Popover, date only: a tap on a day confirms and closes.** One tap is the whole answer, so a button would only add a step.
  - **Popover with time: each pick applies at once and the popover stays open**; a tap outside, Escape, or Enter closes it with what's picked. The field's label follows every day and every turn of a time column, so it is the summary. No Done, no Cancel.
  - In the panel, Done is disabled until something is picked. Enter anywhere in the popup confirms (on the grid it picks the focused day first); Space only picks; Escape closes (in the month view it returns to the days first). Dismissing a panel or sheet discards its unconfirmed draft, while dismissing a popover keeps whatever picks were already applied.
- **Keyboard:** as Calendar, plus Enter to confirm and Escape to close. Escape in month view returns to days first, including from the header. Esc restores the previous range. Tab skips the hidden number-pad input. Hardware keyboards on iPad get the typed time field.
- **Time semantics:** `CoilCalendarLabels` names the field (`timeLabel`) and each adjustable segment or column (`hourLabel`, `minuteLabel`, `periodLabel`).
- **Semantics:** the snap columns are adjustable and named ("Hour", "Minute", "AM/PM"), with the column's own value ("2", "30", "PM"); VoiceOver swipe up/down steps it. The time field is a group ("Time") of the same adjustable segments, each with increase and decrease actions.

#### QueuedStack

- **What it is:** messages sent while a reply streams, waiting in a pile above the composer. The front card is sent next.
- **Anatomy:** a start gutter (an optional glyph, plus the queued count once cards hide behind the pile) → cards → an end gutter of the same width. Gutters are 40 / 32 / 48 and grow with the text.
- **Card:**
  - **Surface and size:** `fill`, container radius, shadow step 3, min height `controlHeight + 8` (44 / 36 / 52, growing with text).
  - **Content:** the message widget (`child`) renders in the subtitle role in `mutedForeground`, truncated to one line with an ellipsis (screen readers read it through the card's semantics). Up to 3 attachment previews (inset 8, nested radius) and a "+N" count yield space to the text when narrow.
  - **Actions:** compact ghost icon buttons for edit (optional) and remove (×), padded to a 44 hit target on touch. Remove sits 8 in from the trailing, top, and bottom edges, with hover fills using the nested radius (12 − 8 = 4 pointer, 16 − 8 = 8 touch, full pill under `pill`) for concentric corners.
  - **Narrow-width wrapping:** when the message would receive less width than the actions beside it (such as a narrow screen at large text scale), the actions move to a trailing-aligned line below the message and wrap if needed, letting the message keep the full card width.
- **Folded:** 2 cards peek out behind the front one, their top edges 12 px apart whatever the cards' heights, each 5 % smaller (scaled about its top edge); deeper cards fade out. A card longer than its peek is cut off at the pile's bottom edge, behind the front card.
- **Fanned out:** each card sits its measured height plus the `gap` of the stack's size step (8 at pointer regular, 4 compact; `size` wins over the ambient scope, and the drag pitch uses the same gap) above the one in front, so mixed heights space evenly.
- **Pointer:** hover or keyboard focus inside fans it out. A card shows its actions on hover or focus within. Double-click edits. Drag a fanned-out card to reorder.
- **Touch:** a tap fans it out and pins it open. The start gutter becomes a collapse button (chevron down) while two or more messages are queued; when the queue drops to one the button goes and the pin is cleared, so the next message queued finds the pile folded. Actions always show. Drag to reorder.
- **Reach:** fanned out, every card takes taps, hovers, and focus where it shows. Folded, only the front card's controls do; a tap on a card peeking behind it fans the pile out instead of pressing the action under the peek. A peeking card's buttons (drawn at 95 % and 90 %, under the hit target) are left out of semantics too; screen readers get Edit and Remove as actions on the card.
- **Keyboard:** each card is a tab stop, in queue order (front first). Enter or F2 edits, Delete or Backspace removes, Alt+↑ / Alt+↓ move the card back or forward. Removing a focused card moves focus to its replacement, or the previous card if it was last.
- **Motion:**
  - fan out and fold on `standard` / `standardExit`;
  - reorders slide on `standard`, and a dragged card follows the finger, lifted to 1.03 on `quick`;
  - a queued card fades in on `fade` and rises 14 from 0.96 on `standard`; a removed one fades on `fadeExit` and shrinks to 0.9 on `standardExit`;
  - a message queued behind the folded pile makes it recoil 7 px on `gentle`.
- **Semantics:** each card is a container labeled "Queued message 2 of 3" followed by the message's own semantics (its text), with an Edit action and a Remove action whenever the remove button is hidden or unreachable. The gutter reads "3 queued messages".
- **Layout:** pass the transcript as `child`. With a child the stack fills its space, so give it a bounded height (`Expanded` in a `Column`); without one it is as tall as its pile. Either way it needs a bounded width. The stack fills its space, lays the transcript out under the pile, and adds the folded pile's height (from the cards' real layout, plus the 8 gap) to the transcript's bottom `MediaQuery` padding, so a `ListView` keeps its last message clear. Only the pile's own area fans it out on hover.

#### FileThumbnail

- **Anatomy:** a square preview (`dimension`, 56 by default), radius item (or nested), `fill` background.
- **States:** show the placeholder (the upper-case extension by default) while loading, on failure, or without an image. Previews use cover fit; the app supplies the image, including for documents.
- **Removal:** the optional × sits on a small surface inside the top end corner, with a 32 / 44 hit target growing inward and a keyboard focus ring. Hover raises the contrast of the glyph and edge. On small tiles the extension clears the button. Enter or Space removes the file.
- **Semantics:** the file name stays stable as the preview loads. `removeLabel` names the separate button; include the file name in a tray with multiple attachments.

#### DataTable

- **Scope:**
  - a headless controller (sort, search, column filters, visibility, pagination, selection);
  - the grid (Table look, rows 36 / 28 / 44 / 36);
  - a select column (checkboxes always visible);
  - a sortable header menu (Sort ascending/descending, Clear, Hide);
  - row actions (a trailing ⋯ ghost button, 28 / 44 hit) and the same items as a context menu;
  - search (a ghost icon button that springs open to a 224 field on `standard`);
  - pagination (compact buttons, 44 hit on touch);
  - the full row keyboard model;
  - skeleton and empty states.
- **Not included:** typed filter chips, inline editors, column reorder and resize, sub-rows, the selection command bar, layout FLIP.
- **States:** the row highlight glides (pointer); selection merges (§8.4); press fill (touch).
- **Touch:**
  - rows 44, cell padding 16;
  - no resize or move handles;
  - header menus anchored;
  - row actions on long-press plus the visible ⋯;
  - an optional `mobileLayout: cards` below 600 (label : value pairs);
  - selection shows a bottom action bar above the safe area.
- **Keyboard:** arrows move the active row; Space selects; Shift+arrows extend; Enter opens; ⌘A / Ctrl+A selects all; Esc clears the selection; Shift+F10 opens row actions.
- **Semantics:** table roles, the header with sort state, rows `selected`. The footer announces the page and counts selection among matching rows across all pages. When a paging button disables itself, keyboard focus returns to the new rows.
- **Title:** display role, aligned past the select column.

#### AskUserQuestions

- **What it is:** an assistant's questions, one at a time, in a card. A question takes one option (picking it moves on), several options (then Continue), or typed text.
- **Anatomy:** a hairline card (surface 3 light, 2 dark; container radius; max width 520) → "Question 2 of 4" (caption muted) → the question (title role) → option rows, an optional typed "other" row last, or a text field → footer: Back (ghost) at the start; Skip (ghost) and Continue or Finish (primary) at the end. Footer buttons are compact.
- **Geometry:** rows and the footer's buttons are inset `popupInset` from the card edge, like a popover, and the card's corners are concentric with the footer buttons in them: item radius + inset (12 pointer; 20 touch, where a compact button sits 4 farther in its 44 hit box, so the footer is padded 4 at the sides to match; 18 under `pill` on the pointer tier). Text starts at `popupInset + controlPaddingX`, and the step line, the question, and Back's label all align with it.
- **Rows:** §13.1 heights (36 / 28 / 44 / 36), padding `controlPaddingX`. The label is foreground at rest (a question's options are content, not a menu) and semibold with a ghost width when picked. A description follows inline in muted body, or sits under the label in caption (`layout: stacked`).
- **Number keys (pointer only):** each row ends with its number (11/14 micro), or starts with it (`keyPosition: start`). Single choice: a plain number, foreground when picked. Multiple choice: the number in a 20 box (18 compact) with a hairline, filled `foreground` when picked. A lit single-choice row swaps its key for a submit arrow: a `foreground` block 8 larger than the key with a chevron, in on `quick`, out on `quickExit`.
- **States:** the gliding highlight lights rows; picked rows, and the "other" row once it has text, merge into one `selection.fill` block (§8.4); one focus ring travels between rows. The "other" field is quiet at rest; while focused and empty it shows a surface fill and a hairline. A rejected free-text answer shows its message under the field (caption `destructive`, live region) and the field turns invalid.
- **Touch:** no number keys and no submit arrow. Rows are 44, rest at full foreground, and show the press fill under a finger. A picked multiple-choice row shows a trailing check instead of a filled key. A tap never pulls focus, so the keyboard stays down until the user taps a field.
- **Motion** (tracks `CoilAskUserQuestionsTrack.height`, `.step`, `.selection`, `.ring`, `.label`, `.hint`, `.press`, `.buttons`): between questions the card's height springs on `standard` while the old question fades out on `fadeExit` (clipped as the card shrinks) and the new one fades in on `fade`. Footer buttons appear and leave with a fade and scale 0.85 on `quick`, and their neighbors slide. Merge/split on `standard`, highlight and ring on `quick`, label weight and key colors on `fade`.
- **Keyboard:** works while focus is in the card. 1 to 9 pick the row with that number; the number after the options focuses the "other" field. Up and Down move between rows with wrapping and don't pick. Enter or Space picks or toggles the focused row. Ctrl+Enter (⌘+Enter on Apple platforms) continues. Escape or the arrow pointing back returns; the arrow pointing forward skips (both flip in RTL). In a text field, digits and arrows edit text, Enter answers, and Shift+Enter is a newline in a multi-line field (touch: Return is a newline and Continue answers). Up and Down in the one-line "other" field return to the rows. When a question changes and focus was in the card, focus moves to the new question's picked row, its first row, or its field.
- **Semantics:** the step line is a live region, so each new question is announced. The question is a header. A single-choice question is a radio group labelled by the question, with radio rows; a multiple-choice one is a group of checked rows. Each row reads its label and description. Keys and the arrow are excluded.
- **API:** `CoilAskUserQuestions<T>(questions: ..., controller: ..., onCompleted: ..., onSkipped: ...)`. Questions are `CoilQuestion.single`, `.multiple`, and `.freeText`; answers are `CoilAnswer<T>` (values, text, skipped) keyed by question id in a `CoilAskUserQuestionsController`. Every visible text (the question, option labels and descriptions, placeholders, button labels, the step line) is a `Widget` the card styles with `DefaultTextStyle`. Strings remain only for screen readers (`semanticLabel`, `otherSemanticLabel`) and for typed answers.
- **Keys and the "other" field:** number keys are scoped to the card's focus, not the whole document (pass `autofocus` to take focus on open). The "other" field is one line, so the keyboard's action button can submit it.
- **Do:** keep it to a few short questions.
- **Don't:** use it for a form the user fills at their own pace (use Field); put more than 9 options in a question (keys stop at 9).
