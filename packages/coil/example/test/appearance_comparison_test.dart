import 'package:coil/coil.dart';
import 'package:coil_example/src/app.dart';
import 'package:coil_example/src/shell/settings.dart';
import 'package:coil_example/src/widgets/shortcut.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('compare tint and lighting without leaving a hovered row', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1200, 800);
    addTearDown(tester.view.reset);
    final settings = CatalogSettings()
      ..themeMode = CatalogThemeMode.light
      ..preset = CatalogPreset.pop;
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      CoilCatalogApp(settings: settings, devTools: false),
    );
    await tester.pumpAndSettle();
    final row = find.descendant(
      of: find.byType(CoilSidebar),
      matching: find.text('Colors'),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer();
    await mouse.moveTo(tester.getCenter(row));
    await tester.pumpAndSettle();

    final modifier = usesCommandKey(tester.element(row))
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    Future<void> compare(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(modifier);
      await tester.pumpAndSettle();
      expect(CoilHoverItem.isActiveOf(tester.element(row)), isTrue);
    }

    Color hover() => CoilTheme.of(tester.element(row)).colors.hover;
    CoilRelief? light() => CoilTheme.reliefOf(
      tester.element(find.text('Find a component')),
      CoilReliefRole.filled,
    );
    final originalHover = hover();
    final originalLight = light();
    await compare(LogicalKeyboardKey.digit1);
    expect(hover(), isNot(originalHover));
    expect(light(), originalLight);
    await compare(LogicalKeyboardKey.digit2);
    expect(light(), isNot(originalLight));
    await compare(LogicalKeyboardKey.digit1);
    expect(hover(), originalHover);
    expect(light(), isNot(originalLight));
    await compare(LogicalKeyboardKey.digit2);
    expect(light(), originalLight);
    expect(settings.presetModified, isFalse);
  });
}
