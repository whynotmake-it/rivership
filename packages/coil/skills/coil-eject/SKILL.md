---
name: coil-eject
description: Customize, update, and test ejected Flutter Coil components with coil_cli. Use for deciding whether to eject, local copies, renaming, .coil/ejected.yaml, merge conflicts, or expectCoilPattern.
---

# Own only the part that has to change

First check the installed constructor, slots and style. A different button radius fits `CoilButtonStyle`; a different arrangement of the button's internal parts may warrant a copy. Prefer composition or `CoilTheme.override` when possible. A copy means taking responsibility for future merges.

## Eject deliberately

From the app package root, add the dev dependency if missing, then inspect the resolved Coil version and component names (`*` means already ejected):

```sh
flutter pub add dev:coil_cli
dart run coil_cli:eject --list
```

Check the working tree, existing `.coil/ejected.yaml` and destination paths first. The CLI generates the app library; don't overwrite a hand-written `lib/coil.dart`. On first eject, `--library ui` chooses `lib/ui.dart` instead, or `--prefix Acme` gives `AcmeButton` and defaults to `lib/acme.dart`. Library and prefix are fixed thereafter. `--rename CoilButton=PrimaryButton` overrides an individual name. Avoid `--all` for one change and never use `--force` to update: it discards edits.

```sh
dart run coil_cli:eject button
```

1. Use the import printed by the CLI in app code **and tests**. With defaults, use `package:<app>/coil.dart` instead of `package:coil/coil.dart` or `package:coil/button.dart`. The generated library hides the upstream symbols and exports the copies.
2. Edit the copy under `lib/coil/button/`, not the generated library or package cache. Preserve Coil's shared interaction, semantics and motion. Ejected components reference each other's copies; an upstream dialog still builds the upstream button.
3. Keep `.coil/ejected.yaml` and `.coil/base/` under version control with the copies. Don't edit the snapshots. Check direct dependencies for any package imports in the copied sources.

## Take upstream fixes

After resolving a newer Coil, preview with Git on `PATH`. Use the component name in the manifest, not an alias or renamed class. Omit the name to update all copies.

```sh
dart run coil_cli:update button --dry-run
dart run coil_cli:update button
```

Review the preview before applying. This is a three-way merge, not a replacement. Clean files advance their bases. Exit code 1 can mean partial success: inspect conflicts and changed/deleted files. If a manual resolution conflicts again against the retained base, save your work, restore just the conflicted copy to its recorded base, update it cleanly, then reapply your resolution and test. Never discard local edits to force a merge.

If Coil removed an ejected component, such as `input_message`, leave its manifest entry in place. An update without names skips it and keeps exporting the local copy. Remove the obsolete `@docImport` line identified by the CLI from the local entry point, not the merge base. Run `dart analyze` and check the copy against the upgraded shared primitives. Don't explicitly request an upstream update for a component that no longer exists.

## Exercise the local copy

For an app named `app` with the default eject above, run this widget test with `flutter test`. Adapt the import and type to the generated names. Use harmless callbacks: the pattern check interacts with the control.

```dart
import 'package:app/coil.dart';
import 'package:coil_cli/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('invite button keeps keyboard support', (tester) async {
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFFFFFFFF),
        onGenerateRoute: (settings) => PageRouteBuilder<void>(
          settings: settings,
          pageBuilder: (context, _, _) => Center(
            child: CoilButton(
              onPressed: () {},
              child: const Text('Send invite'),
            ),
          ),
        ),
      ),
    );
    await expectCoilPattern(
      tester,
      find.byType(CoilButton),
      CoilPattern.button,
    );
  });
}
```

This checks semantics, focus and activation support, not whether an invite was sent. Test the actual outcome in the app too. For stateful patterns, wire `onChanged` back into the host. Analyze the app and review the edited states with keyboard, pointer, touch and reduced motion.
