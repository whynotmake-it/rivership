# Coil

A Flutter design system built on [Motor](https://pub.dev/packages/motor) springs. Use Coil under a `WidgetsApp` or alongside an existing Material or Cupertino interface.

![Coil component bento: buttons, controls, tabs, forms, chat, and feedback](./doc/coil_hero_bento.png)

- **Pointer and touch:** Tooltips follow the cursor with a pull toward the center of the control. Phone app bars move long headings below their actions rather than shrinking the buttons.
- **Interruptible motion:** Move between tabs or reverse a switch mid-flight. The spring carries its velocity into the new movement.
- **Consistent look, native feel:** One visual language across platforms, while respecting platform conventions for menus, scrolling, text selection, haptics, and back gestures.
- **Themeable and ejectable:** Customize colors, shapes, typography, motion, and icons from one theme — or copy any component into your app to edit it directly.

[Open the interactive catalog](https://whynotmake-it.github.io/rivership/#/coil) to try every component in your browser.

Requires Flutter 3.47 or later. Coil's API may change before 1.0.

## Installation

```sh
flutter pub add coil
```

## Quick start

```dart
import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';

void main() => runApp(
  WidgetsApp(
    color: const Color(0xFF6B97FF),
    builder: (context, _) => CoilTheme(
      data: CoilThemeData.light,
      child: Center(
        child: CoilButton(
          onPressed: () {},
          child: const Text('Save'),
        ),
      ),
    ),
  ),
);
```

- `CoilTheme` is optional; without it, components follow the platform brightness automatically.
- Text and icons are passed as `Widget` slots (`child`, `leading`, `label`), so pass `Text('Save')` rather than a bare `String`.
- `package:coil/coil.dart` exports everything. To keep imports narrower, use `package:coil/foundation.dart`, `package:coil/primitives.dart`, or a single component library such as `package:coil/button.dart`.

## Components

![Coil interactive components in motion: tabs, switch, checkbox, slider, and accordion](./doc/coil_interactions_bento.gif)

| Category | Components |
|---|---|
| Controls | `CoilButton`, `CoilBadge`, `CoilKbd`, `CoilCheckbox`, `CoilSwitch`, `CoilSlider`, `CoilRangeSlider`, `CoilStepper`, `CoilInput` (and `.multiline`), `CoilInputGroup`, `CoilInputCopy`, `CoilSkeleton` |
| Forms | `CoilField` (with `CoilFieldSet`, `CoilFieldGroup`, `CoilFieldSeparator`), `CoilCheckboxGroup`, `CoilRadioGroup`, `CoilToggleGroup`, `CoilTabs`, `CoilSelect`, `CoilMultiSelect`, `CoilCombobox`, `CoilCalendar`, `CoilDatePicker` |
| Menus & overlays | `CoilDialog`, `CoilSettingsDialog`, `CoilTooltip`, `CoilDropdown`, `CoilContextMenu`, `CoilCommandMenu` |
| Layout & display | `CoilAppBar`, `CoilAccordion`, `CoilCard`, `CoilTable`, `CoilDataTable`, `CoilBanner`, `CoilBreadcrumb`, `CoilScrollArea`, `CoilCarouselDots`, `CoilFileThumbnail`, `CoilReveal`, `CoilSidebarScaffold` (with `CoilSidebar`) |
| Chat | `CoilChatMessage`, `CoilQueuedStack`, `CoilThinkingSteps`, `CoilThinkingIndicator`, `CoilAskUserQuestions` |

Migrating from `CoilInputMessage`? Use `CoilInput.multiline` with a trailing `CoilButton`, or start from the [folding composer recipe](example/lib/src/pages/components/composer_recipe.dart) for a custom layout. Your app decides when to send, stop, or queue a message. If you already ejected `input_message`, [keep your local copy](../coil_cli/README.md#ejecting-and-updating-components).

The underlying building blocks — `CoilHoverHighlight`, `CoilHoverRegion`, `CoilHoverScope`, `CoilHoverItem`, `CoilHoverExclude`, `CoilInteraction`, `CoilFocusRing`, `CoilPopover`, `CoilSheetRoute`, `CoilTextFieldCore`, and friends — are public in `package:coil/primitives.dart` (and re-exported from `package:coil/coil.dart`) so you can build custom components with the same behavior. Browse every component live in [`example/`](example) or [online](https://whynotmake-it.github.io/rivership/#/coil).

## Theming

![The same music player in Coil, Relay, Folio and Pop](./doc/coil_theming_bento.png)

Switch themes on the catalog home page without resetting the player. Open **Colors** to compare Coil, Relay, Folio and Pop side by side. Each is a [recipe](example/lib/src/shell/settings.dart) for the same components, not a separate widget library. Preview one in light or dark, apply it, then edit its typography, spacing, shape, lighting or springs in Preview settings.

Start with `CoilThemeData` before overriding individual widgets:

```dart
CoilTheme(
  data: CoilThemeData(
    shape: CoilShape.pill,
    typography: CoilTypography.inter(),
  ),
  child: app,
)
```

- **Colors:** `CoilColors.fromSeed(brightness: Brightness.light, brand: myColor)` generates a complete palette from a brand color.
- **Shape:** `CoilShape.rounded`, `.pill`, or `.sharp` (every rounded corner is a superellipse).
- **Motion:** `CoilMotion` holds the spring tokens, customizable app-wide, per subtree with `CoilTheme.override`, or per component.
- **Input tier:** `CoilTier` switches between pointer and touch sizing (follows the platform by default).
- **Per-component styles:** Call `withComponentStyle(CoilButtonStyle(...))` to restyle one component type everywhere.

### Frame rate

Coil's springs tick every display frame by default. Wrap your app or a subtree in `TickerRateScope` (re-exported alongside `TickerRate` from `package:coil/coil.dart`) to cap springs to a fixed rate — helpful for saving work on 120 Hz screens or low-priority surfaces. Reduced motion still applies.

```dart
TickerRateScope(
  rate: TickerRate.fps(30),
  child: CoilTheme(
    data: CoilThemeData(shape: CoilShape.pill),
    child: app,
  ),
)
```

## Fonts

Coil doesn't bundle any font files so your app never ships unused assets. By default it uses the platform's system UI font. Two presets are tuned for popular variable fonts:

- `CoilTypography.allo()` for [Allo](https://allo.joshpuckett.me) by Josh Puckett (including its roundness axis and stylistic sets).
- `CoilTypography.inter()` for [Inter](https://rsms.me/inter/) by Rasmus Andersson.

Both fonts are licensed under the SIL Open Font License 1.1. Add the font file and its license to your app, register it in `pubspec.yaml`, and pass the preset to `CoilThemeData`:

```yaml
flutter:
  fonts:
    - family: Allo
      fonts:
        - asset: fonts/AlloVariable.ttf
```

```dart
CoilThemeData(typography: CoilTypography.allo(roundness: 70))
```

In debug builds, Coil warns if a preset's font isn't bundled in the app. To apply Coil's type scale to any other font, use `CoilTypography.from(const TextStyle(fontFamily: 'Brand'))`. See [`example/`](example) for a complete setup bundling both fonts.

## Icons

Coil doesn't bundle an icon pack. Icon slots accept any `Widget` and inherit Flutter's `IconTheme`. The small set of built-in glyphs (check, dash, copy, close, alert, chevrons, send, stop) can be replaced in one place via `CoilThemeData.icons`. See [`doc/icons.md`](doc/icons.md) for ready-to-use mappings for Lucide and Material Symbols.

## Command search

Use `showCoilCommandMenu` for a modal or `CoilCommandMenu.inline` inside a bounded panel. Bind shortcuts in your app, not in the library. Text labels are searchable automatically; set `searchText` for keywords or a custom label.

For your own ranking or remote results, pass `search: (query) => ...`. Return a `List<CoilMenuEntry>` or a future of one, including group headings. Coil keeps that order, ignores stale responses and goes back to `entries` when cleared. Your app owns debouncing and cancellation. See the [inline project search](example/lib/src/pages/components/command_menu_page.dart).

## Accessibility

Give icon buttons an accessible name, pair inputs with `CoilField`, and supply a `semanticLabel` for custom labels. In a tab strip, Tab enters once, arrows move focus and Enter selects. On touch, use the touch tier rather than reducing hit areas to make controls fit.

Use Preview settings to try 2× text, high contrast, RTL and reduced motion. Check the finished flow with a keyboard and a screen reader too: the semantics of custom widgets, navigation and focus return depend on how the app composes them.

## Ejecting components

If you want full control over a component's visuals, copy it into your app with [`coil_cli`](../coil_cli) as a dev dependency:

```sh
flutter pub add dev:coil_cli
dart run coil_cli:eject --list
dart run coil_cli:eject button
dart run coil_cli:update button   # Later: three-way merge of upstream Coil changes
```

Use the printed import for the generated `lib/coil.dart` instead of `package:coil/coil.dart`. Declare the direct dependencies reported by the CLI and commit `.coil/` alongside the copies. Ejected components reference each other's local copies, but they still depend on Coil's shared primitives and theme. Ejection is not a way to remove the package dependency.

You can also rename copies on the first eject — for example, `dart run coil_cli:eject --all --prefix Acme` renames `CoilButton` to `AcmeButton`, and `coil_cli:update` applies the same rename before merging future updates.

## Agent skills

From an app that depends on Coil, run `dart run skills@ get -p coil` and choose the skills for your agent: `coil-ui`, `coil-critique`, `coil-motion`, or `coil-eject`. [The skill guide](SKILL.md) includes sample requests and manual setup.

## Documentation

- [`DESIGN.md`](DESIGN.md) — Coil's design specification: color, typography, spacing, shape, motion, interaction rules, and component anatomy.
- [`doc/hover.md`](doc/hover.md) — Gliding hover primitives (`CoilHoverHighlight`, `CoilHoverItem`, `CoilHoverRegion`, `CoilHoverScope`, `CoilHoverExclude`), dead-space reduction, and multi-section sharing.
- [`doc/icons.md`](doc/icons.md) — Icon role map, Lucide and Material Symbols setups, and animated icons.

## Limitations

- Without Material or Cupertino localizations registered in the app, text selection toolbar labels default to English in every locale.
- A modal pushed with `CoilModalRoute` is a standard `Navigator` route and doesn't rebuild when its caller rebuilds; use `CoilModalPage` in `Navigator.pages` when you need reactive updates.

## Credits

Coil is inspired by **[Fluid Functionalism](https://www.fluidfunctionalism.com)** by Micka Touillaud (MIT) — particularly its spacing rhythm, typography, color restraint, travelling hover highlight, and merged selections. Coil is an independent system; the original license is included in [`LICENSE.fluid-functionalism`](LICENSE.fluid-functionalism).
