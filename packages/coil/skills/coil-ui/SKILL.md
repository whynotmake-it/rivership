---
name: coil-ui
description: Build or restyle Flutter screens with package:coil. Use for Coil forms, settings, lists, custom hover, adaptive layouts, design tokens, branding, and component styles.
---

# Build with Coil

Start with the task, not the widget. Find the nearest screen in the app. Keep its navigation, state, localization and theme. Name what a person should notice first, what they can do next and how they recover if it fails.

Check the app's resolved `coil` package (`rootUri` in the app or workspace's `.dart_tool/package_config.json`, relative to that file). Follow `lib/coil.dart` exports to the constructor and compare `example/lib/src/pages/components/`. Read `DESIGN.md` §14 for behavior, not as a list of available APIs. Import public libraries, never `src/`. If `.coil/ejected.yaml` exists, use the app library it names.

## Compose the states together

An invite needs one address and one decision. Put the correction beside the address, not in a distant banner. Give Send the strongest fill; Cancel should be easy to find, not equally loud.

```dart
import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';

Widget inviteForm({
  required ValueChanged<String> onEmailChanged,
  required VoidCallback send,
  required VoidCallback cancel,
  required bool sending,
  String? emailError,
}) => CoilFieldGroup(
  children: [
    CoilField(
      label: const Text('Email address'),
      error: emailError == null ? null : Text(emailError),
      child: CoilInput(
        keyboardType: TextInputType.emailAddress,
        placeholder: const Text('ada@example.com'),
        onChanged: onEmailChanged,
        readOnly: sending,
      ),
    ),
    CoilActionBar(
      actions: [
        CoilButton(
          variant: CoilButtonVariant.ghost,
          onPressed: sending ? null : cancel,
          child: const Text('Cancel'),
        ),
        CoilButton(
          onPressed: send,
          loading: sending,
          child: Text(sending ? 'Sending…' : 'Send invite'),
        ),
      ],
    ),
  ],
);
```

Use this in a width-constrained dialog or sheet. The parent owns validation, submission and success. Keep the address after failure; say “Enter an address like ada@example.com”, not “Invalid input”. A `CoilField` associates the label and error with one control. `loading` blocks repeat presses. `CoilActionBar` takes Cancel first and reverses the order when stacked.

## Make the smallest change that fits

- **Hierarchy:** Group related controls with spacing before adding a card or divider. Use `CoilTheme.textOf(context)` roles (`body`, `muted.caption`) rather than shrinking secondary copy. Let rows grow. Use `CoilAdaptiveScope(size: CoilSize.compact, child: toolbar)` for density, not a forced pointer tier on phones.
- **Phone navigation:** Place `CoilAppBar(title: Text(title), actions: [...])` above an `Expanded` scroll view. It owns the top safe area, makes room for long headings, and implies Back on pushed routes. Supply `leading` for peer navigation, and name each icon button. Keep gestures and route decisions in the app.
- **Search:** Use `CoilCombobox` for choosing a value, `showCoilCommandMenu` for commands, and `CoilCommandMenu.inline` for a bounded panel without a route. Text labels are searchable; add `searchText` for custom labels. If the app owns ranking, pass `search` to the command menu and return the rows in order. Don't install a global shortcut inside a reusable component.
- **Chat:** Build the composer in the app with `CoilInput.multiline` and `CoilButton`, or `CoilTextFieldCore` for a custom layout. If Enter sends, use the field's `shortcuts` so it won't send while an IME is composing. Keep draft and queue behavior in the app.
- **Theme:** Coil works under a `WidgetsApp`; without `CoilTheme`, brightness follows the platform. For a new palette, use `CoilColors.fromSeed(brightness: brightness, brand: brand)` in `CoilThemeData`. A primary button is neutral; choose `CoilButtonVariant.brand` for a branded action. Use `brandFill.fill` with `brandFill.on`, not white over the raw seed.
- **Scope:** Prefer slots and variants, then an instance `style`, then `theme.withComponentStyle(...)` for a repeated rule. Derive a subtree with `CoilTheme.override`, e.g. `transform: (t) => t.copyWith(colors: t.colors.withSelection(CoilSelection.brand))`. Keep the rest of the theme. See the package's `doc/icons.md` for replacing glyphs. Eject only for structural changes that composition can't express.
- **Custom rows:** Use one `CoilHoverHighlight` inside the scrolled content and a `CoilHoverItem` per row. Keep persistent selection distinct from the moving highlight. Pair `CoilInteraction` with semantics and `CoilFocusRing` for a custom action. Don't repaint independent `MouseRegion` fills. Opt into `CoilHoverScope(nearest: true, ...)` only if clicking a gap should activate a neighbor; protect independent controls with `CoilHoverExclude`. See `doc/hover.md`.

## Prove the flow

Run the app's analyzer and focused widget tests. For the invite, try a bad address, correct it by keyboard, submit twice while pending and confirm one request. Check the announced label/error, then inspect narrow touch and wide pointer layouts with long text at 2×, RTL, light and dark. Report what you actually exercised and what remains unchecked.
