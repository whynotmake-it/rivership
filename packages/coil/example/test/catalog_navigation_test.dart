import 'package:auto_route/auto_route.dart';
import 'package:coil/coil.dart';
import 'package:coil_example/src/app.dart';
import 'package:coil_example/src/pages/home_page.dart';
import 'package:coil_example/src/registry.dart';
import 'package:coil_example/src/shell/navigation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('search, then Shift+Tab back into a long sidebar and navigate', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1200, 720);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const CoilCatalogApp(devTools: false));
    await tester.pumpAndSettle();
    final home = tester.element(find.byType(HomePage));
    final router = AutoRouter.of(home);
    final modifier = switch (CoilTheme.platformOf(home)) {
      TargetPlatform.macOS || TargetPlatform.iOS => LogicalKeyboardKey.metaLeft,
      _ => LogicalKeyboardKey.controlLeft,
    };

    await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(modifier);
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('Button');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(currentCatalogEntry(router)?.slug, 'button');

    // From the page's first control, go back one stop. Rows below the
    // fold must still be part of the sidebar and scroll into view.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    final lastGroup = catalogEntries.where(
      (entry) => entry.group == CatalogGroup.values.last,
    );
    final focused = FocusManager.instance.primaryFocus!.context;
    expect(
      find
          .descendant(
            of: find.byElementPredicate((e) => e == focused),
            matching: find.text(lastGroup.first.title),
          )
          .hitTestable(),
      findsOneWidget,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(currentCatalogEntry(router), lastGroup.last);
  });
}
