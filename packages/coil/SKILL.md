---
name: coil
description: Build Flutter UI with the Coil design system, theme it, and eject components into the app to edit them. Use when code imports package:coil, or when asked to restyle, eject, or update a Coil component.
---

# Using Coil

Coil is a Flutter design system built on Motor springs. Use components as they are and customize them through the theme first. Eject a component only when the theme can't express the change.

The files this skill points to ship with the installed Coil version, under the package root (find it in `.dart_tool/package_config.json`). `DESIGN.md` describes the design language and every component, and the library's dartdoc documents each API.

## Use

```dart
import 'package:coil/coil.dart';

CoilButton(onPressed: save, child: const Text('Save'))
```

- Works under any `WidgetsApp`. No Material or Cupertino app is needed.
- Visible text and icons are `Widget` slots (`child`, `leading`, `label`). Pass `Text`, not `String`.
- Each component's anatomy, sizes, and states are in `DESIGN.md` §14. Its import is `package:coil/<name>.dart`, such as `package:coil/button.dart`.

## Hover and custom lists

When building custom lists, sidebars, navigation bars, menus, toolbars, or grids, **use Coil's gliding hover primitives instead of per-item `MouseRegion` hover fills**:

```dart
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
)
```

- **Standalone by default:** `CoilHoverHighlight` creates its own `CoilHoverRegion` when none is above it, and `CoilHoverItem` allocates a unique ID automatically when `index` is omitted — so items across separate widgets or sections share one gliding highlight with no index bookkeeping. Read the active state via `builder` or `CoilHoverItem.isActiveOf(context)` for targeted rebuilds.
- **Defaults (`nearest: false`, `gapClick: true` everywhere):** following Fluid Functionalism's rule ("what is lit is what a click hits"), every hover region and built-in component (including `CoilSidebar`) defaults to direct hits plus a 4 px seam hold across hairline gaps between adjacent items, and routes pointer clicks in any lit seam or dead space to the lit item's outermost `CoilInteraction` / `CoilHoverItem.onActivate`.
- **Opt in to dead-space splitting with `CoilHoverScope`:** wrap a built-in component (like `CoilSidebar` or `CoilCardGroup`), a subtree, or an entire app in `CoilHoverScope` to enable edge-to-edge splitting across wider gaps, disabled items, and decorative dividers — or to tune `gapClick` / `gapClickMaxDistance` without ejecting:

```dart
CoilHoverScope(
  nearest: true,
  child: CoilSidebar(children: groups),
)
```

  An explicit parameter on `CoilHoverRegion` or `CoilHoverHighlight` always wins over an enclosing `CoilHoverScope`; nested `CoilHoverScope`s merge unset fields and propagate into overlays (`InheritedTheme`).
- **Exclude independent controls:** when `nearest: true` is active, wrap interactive non-item controls inside a region (like a custom toggle or panel body) in `CoilHoverExclude` so hovering them does not light a neighbor (`CoilButton`, `CoilInput`, `CoilSidebarAction`, collapsible `CoilSidebarGroup` headers, and nested `CoilHoverRegion`s already do this). Pass `axis: CoilHoverAxis.x` / `.xy` for strips and grids.
- **Scroll views and custom layers:** put `CoilHoverHighlight` inside scrolled content so it moves with the rows. Wrap explicitly with `CoilHoverRegion` only when you need `CoilHoverRegion.maybeOf`, `activeItem`, `onActiveIndexChanged`, `hold`, or a custom `CoilMotionLayer`. See `doc/hover.md`.

## Theme

Change things here before ejecting. Every layer below wraps a subtree.

- **App-wide:** `CoilTheme(data: CoilThemeData(...), child: app)`. Start from `CoilThemeData.light` or `.dark`.
- **Colors:** Use `CoilColors.fromSeed(...)` with `brightness`, `brand`, `brandFill`, `selection`, `neutralHue`, and `neutralChroma`. Every painted color is a token in `CoilColors`, so any of them can be overridden with `copyWith`; components never compute colors from tokens. The math lives in `fromSeed`, `highContrast()`, `copyWith`, and the `CoilColorRole` factories (`solid`, `wash`, `accessible`, `accent`).
  - A **role** (`CoilColorRole`) bundles `fill`, `hover`, `pressed`, `on`, and `onMuted`: `primary`, `secondary`, `brandFill`, `selection`, `accent`, `destructive`, `error`, `info`, `success`, `warning`. Override one (`colors.copyWith(selection: CoilColorRole.solid(plum, Colors.white))`) to restyle everything that uses it.
  - `brand` stays as given. Text on a brand surface sits on `brandFill.fill` under `brandFill.on` (`CoilBrandFill.accessible` by default; `CoilBrandFill.exact` keeps the raw brand color).
  - Selections are monochrome by default. Pass `selection: CoilSelection.brand`, `.inverse`, or `.brandSolid` to `fromSeed` (or use `colors.withSelection(...)` in a nested `CoilTheme.override`) to mark selected tabs, segments, and rows another way. A grey brand (chroma under 0.03) keeps the neutral selection for `brand` and `brandSolid`.
  - Marks: the focus ring uses `ring` and the active switch `accent`; the radio dot, checkbox tick, and cursor use `mark` (foreground, or the brand ring under a brand selection preset). `ring` shifts the brand's lightness just enough to reach 3 : 1 contrast on page, card, and dialog surfaces in both themes.
- **Shape:** `shape: CoilShape.rounded`, `.pill`, or `.sharp`.
- **Icons:** `icons: CoilIcons(check: Icon(...), close: Icon(...))` swaps Coil's drawn glyphs for an icon set everywhere they appear; unnamed roles keep Coil's glyphs. An icon can animate itself from `CoilIconPresence.maybeOf(context)`. See `doc/icons.md`.
- **Size tier:** `tier: CoilTier.pointer` or `.touch`. By default it follows the platform.
- **Motion:** Set `motion: CoilMotion(...)` on `CoilThemeData` for the tokens. For one track of one component type, set its style's `motions`: `theme.withComponentStyle(CoilSwitchStyle(motions: {CoilSwitchTrack.thumb: ...}))`. Per instance, use the component's `motion` and `motions` parameters.
- **One component type:** `theme.withComponentStyle(CoilButtonStyle(...))`. Per instance, use the `style` parameter.
- **A subtree:** `CoilTheme.override(transform: (t) => t.copyWith(shape: .pill), child: ...)`.

## Eject

Eject copies a component's source into the app so you can change its look or composition. Hover, press, focus, keyboard, and overlay behavior stay in Coil's primitives, so fixes to them still arrive through `pub upgrade`.

The tools live in `coil_cli`, a dev dependency, so the app ships without them:

```sh
flutter pub add dev:coil_cli
```

```sh
dart run coil_cli:eject --list          # every component; * marks ejected ones
dart run coil_cli:eject button dialog   # copy Button and Dialog to lib/coil/
dart run coil_cli:eject --all           # copy every component
dart run coil_cli:eject button --force  # replace the copy, discarding edits
```

Eject writes:

- `lib/coil/button/`: the public library `button.dart` and its sources in `src/`.
- `lib/coil.dart`: the app library. It exports `package:coil/coil.dart` minus the ejected names, plus the copies.
- `.coil/ejected.yaml` and `.coil/base/`: the Coil version, the ejected names, and a pristine copy of each file, which serves as the merge base for updates.

After ejecting:

1. Replace `package:coil/coil.dart` imports with the app library (`package:<app>/coil.dart`). Otherwise the app keeps using Coil's own component.
2. Commit `.coil/`.
3. Edit the copy. It imports only `package:coil/foundation.dart`, `primitives.dart`, and other components' public libraries.

**Ejected components use each other.** An ejected Dialog builds the ejected Button, whether you eject them together or one after the other: a later eject re-points the earlier copies (and their bases) at the new one. A component you didn't eject keeps Coil's version of everything; Coil's own `CoilDialog` still builds Coil's `CoilButton`.

### Your own names

The first eject can name the copies after your app. These settings stay fixed for later ejects and updates.

```sh
dart run coil_cli:eject --all --prefix Acme
dart run coil_cli:eject button --rename CoilButton=PrimaryButton
dart run coil_cli:eject button --library ui   # lib/ui.dart and lib/ui/
```

- `--prefix Acme` replaces `Coil` in every public name the copies declare (`CoilButton` becomes `AcmeButton`, `showCoilDialog` becomes `showAcmeDialog`) and leads their file names (`acme_button.dart`). The app library is `lib/acme.dart`, and it adds aliases for the foundation's types, such as `typedef AcmeTheme = CoilTheme;`.
- `--rename From=To` renames one name, and wins over the prefix.
- `--library` names the app library and the folder the copies go in.

The rename uses the analyzer. It renames declarations, references, and `[Name]` doc links. It never touches strings, private names, members, or parameters, and primitives keep their `Coil` names.

## Update

```sh
dart run coil_cli:update button --dry-run  # what would change, as a diff
dart run coil_cli:update button            # or no name: every ejected component
```

Update needs `git` on PATH. It runs `git merge-file` per file, with the base from `.coil/base/`, Coil's new version, and the app's copy:

- A clean merge applies, and that file's base and version advance.
- A conflict writes `<<<<<<< app` / `>>>>>>> coil <version>` markers into the copy. The base snapshot is preserved, so after resolving conflicts, run update again. The exit code is 1 while files need attention.
- Files Coil added are copied. Files Coil removed are deleted, unless the app edited them.
- Renamed copies merge as cleanly as plain ones: update renames Coil's new version the same way first.

## Test an ejected copy

```dart
import 'package:coil_cli/testing.dart';

await expectCoilPattern(tester, find.byType(CoilButton), CoilPattern.button);
```

`expectCoilPattern` checks semantics, keyboard, and focus for one `CoilPattern`. It checks the copy, so run it after editing. It comes with the `coil_cli` dev dependency, so only tests can import it.
