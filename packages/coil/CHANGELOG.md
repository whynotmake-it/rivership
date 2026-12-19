## 0.1.0-dev.8

 - Update a dependency to the latest release.

## 0.1.0-dev.7

> Note: This release has breaking changes.

 - **PERF**(coil): reuse button content and animate spacer widths directly.
 - **FIX**(coil): respect native scroll intent and keep resting app bar titles legible.
 - **FIX**(coil_cli): retain removed ejections and reject conflicting exports before writes.
 - **FIX**(coil): cancel stale queue drains and isolate composer edits from the toolbar.
 - **FIX**(coil): respect thinking step motion settings and size removable previews for touch.
 - **FIX**(coil): preserve command results on rebuild and synchronize combobox queries.
 - **FIX**(coil): leave disabled controls inert when sharing hover across gaps.
 - **FIX**(coil): opt into window lifecycle observation only where chrome uses it.
 - **FIX**(coil): wrap question option labels instead of cutting them off (#478).
 - **FEAT**(coil): add adaptive app bars and intrinsic folding rows.
 - **FEAT**(coil): add magnetic tooltips and refine thinking step transitions.
 - **FEAT**(coil): refine keyboard traversal, semantics and pointer targeting.
 - **FEAT**(coil): add inline command search and expose window activation.
 - **DOCS**(coil): link composer and ejected-copy migration paths.
 - **DOCS**(coil): show current catalog controls across all four themes.
 - **DOCS**(coil): update interaction guidance and split agent skills by workflow.
 - **BREAKING** **FEAT**(coil): replace InputMessage with composer recipes and refresh the catalog.

## 0.1.0-dev.6

 - Update a dependency to the latest release.

## 0.1.0-dev.5

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**(scroll_drag_detector): bring a handed-off drag back to rest without configuration (#465).

## 0.1.0-dev.4

 - **FEAT**(coil): glide sidebar selection across groups and add Hover catalog page (#455).
 - **FEAT**(coil): report drawer open changes from CoilSidebarScaffold (#458).

## 0.1.0-dev.3

> Note: This release has breaking changes.

 - **PERF**(coil): skip CoilCollapsible for settled blocks in CoilMarkdown (#449).
 - **FIX**(coil): make CoilStepper one tab stop with a whole-control focus ring (#443).
 - **FEAT**(coil): reduce hover dead space, share sidebar hover, and streamline hover primitives (#454).
 - **FEAT**(coil): lazy MarkdownSegment parsing and SliverCoilMarkdown (#450).
 - **FEAT**(coil): scrub on a sideways drag, at the scope's width (#444).
 - **FEAT**(coil): add CoilStepper, relative slider drag and hold-to-scrub (#442).
 - **BREAKING** **FEAT**(coil): every painted color is an overridable token (#441).

## 0.1.0-dev.2

 - **DEPS**: Update `turns` to `^0.1.0-dev.2`.

## 0.1.0-dev.1

 - **FEAT**: Add `CoilMarkdown` (`package:coil/markdown.dart`) for streaming GitHub-flavored markdown, backed by [`turns`](https://pub.dev/packages/turns) (`MarkdownSession` and `completeMarkdown`), with extensible syntaxes and per-tag builders (#425, #432).
 - **FEAT**: Add `CoilThinkingStep.status` (`done`, `running`, `error`), `CoilShimmer` and `CoilPulse` fixed-rate primitives, rolling thinking-step header transitions, polished connectors, and touch context-menu actions on `CoilChatMessage` (#425, #430).
 - **FEAT**: Add independent `startExtent` / `endExtent` on `CoilScrollEdgeFade` and `fadeStartExtent` / `fadeEndExtent` on `CoilScrollAreaStyle` (#426).
 - **FEAT**: Add `autofocus` and `holdHeight` options to `CoilCommandMenu` / `showCoilCommandMenu`, and `autofocus` to `CoilMenuSearch` (#427).
 - **DEPS**: Update `fixed_ticker` to `^0.2.1`, `motor` to `^2.0.0-dev.1`, `motor_widgets` to `^0.1.0-dev.1`, `stupid_simple_sheet` to `^1.0.0-dev.9`, and `turns` to `^0.1.0-dev.1`.

## 0.1.0-dev.0

First preview of Coil — a Flutter design system built on [Motor](https://pub.dev/packages/motor) 2.0. Works under any `WidgetsApp` with no Material or Cupertino app shell. Requires Flutter 3.47 or later.

- **Components (39):**
  - **Controls:** `CoilButton` (including `brand`, `primary`, `secondary`, `destructive`, and icon-named buttons), `CoilBadge`, `CoilKbd`, `CoilCheckbox`, `CoilSwitch`, `CoilSlider`, `CoilRangeSlider`, `CoilInput` (single-line & `.multiline`), `CoilInputGroup`, `CoilInputCopy`, `CoilSkeleton`.
  - **Forms:** `CoilField`, `CoilFieldSet`, `CoilFieldGroup`, `CoilFieldSeparator`, `CoilCheckboxGroup`, `CoilRadioGroup`, `CoilToggleGroup`, `CoilTabs`, `CoilSelect`, `CoilMultiSelect`, `CoilCombobox`, `CoilCalendar`, `CoilDatePicker`.
  - **Menus & overlays:** `CoilDialog`, `CoilSettingsDialog`, `CoilTooltip`, `CoilDropdown`, `CoilContextMenu`, `CoilCommandMenu`.
  - **Layout & display:** `CoilAccordion`, `CoilCard`, `CoilTable`, `CoilDataTable`, `CoilBanner`, `CoilBreadcrumb`, `CoilScrollArea`, `CoilCarouselDots`, `CoilFileThumbnail`, `CoilReveal`, `CoilSidebarScaffold` & `CoilSidebar`.
  - **Chat:** `CoilChatMessage`, `CoilInputMessage`, `CoilQueuedStack`, `CoilThinkingSteps`, `CoilThinkingIndicator`, `CoilAskUserQuestions`.
- **Theming & motion:** `CoilTheme` / `CoilThemeData` with `CoilColors.fromSeed` (accessible or exact `brandFill` policy and opt-in `brandSelection`), superellipse `CoilShape` presets (`.rounded`, `.pill`, `.sharp`), `CoilTypography` presets for Allo and Inter, `CoilMotion` spring tokens, `TickerRateScope` fixed frame-rate support, `CoilTier` pointer/touch sizing, and `CoilThemeData.icons` role overrides.
- **Primitives & ejection:** Public building blocks in `package:coil/primitives.dart` (`CoilInteraction`, `CoilFocusRing`, `CoilPopover`, `CoilSheetRoute`, `CoilTextFieldCore`, and more), and component ejection/three-way updates via [`coil_cli`](https://pub.dev/packages/coil_cli).
- **Accessibility:** Semantics, keyboard navigation safe during IME composition, keyboard-only focus rings, 2× text scaling, high contrast, bold text, RTL, reduced motion, and 44 px touch targets.
