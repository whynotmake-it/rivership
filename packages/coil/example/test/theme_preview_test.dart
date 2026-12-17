import 'package:coil/coil.dart';
import 'package:coil_example/src/app.dart';
import 'package:coil_example/src/shell/preset_chooser.dart';
import 'package:coil_example/src/shell/preview_settings.dart';
import 'package:coil_example/src/shell/settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaptest/snaptest.dart';

void main() {
  testWidgets('changing the theme keeps the player on the same track', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 2
      ..physicalSize = const Size(780, 1688);
    addTearDown(tester.view.reset);
    final settings = CatalogSettings()..tier = CatalogTier.touch;
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      CoilCatalogApp(settings: settings, devTools: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Next track'));
    await tester.pumpAndSettle();
    for (final preset in CatalogPreset.values) {
      settings.themeMode = preset == CatalogPreset.relay
          ? CatalogThemeMode.dark
          : CatalogThemeMode.light;
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('${preset.label} theme'));
      await tester.pumpAndSettle();
      expect(settings.preset, preset);
      expect(find.text('Paper Planes').hitTestable(), findsOneWidget);
      if (const bool.fromEnvironment('SCREENSHOTS')) {
        await snap(name: 'player_${preset.name}');
      }
    }
  });

  testWidgets('compare a dark preview, apply it, then edit and restore it', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final settings = CatalogSettings()
      ..themeMode = CatalogThemeMode.light
      ..tier = CatalogTier.touch;
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      CatalogSettingsScope(
        settings: settings,
        child: WidgetsApp(
          color: CoilColors.light.brand,
          builder: (_, child) => CatalogEnvironment(child: child!),
          onGenerateRoute: (route) => PageRouteBuilder<void>(
            settings: route,
            pageBuilder: (context, _, _) => SingleChildScrollView(
              child: PresetChooser.gallery(
                onCustomize: () => showPreviewSettings(context),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Brightness brightnessOf(String name) =>
        CoilTheme.of(tester.element(find.text(name))).brightness;

    await tester.tap(find.bySemanticsLabel('Preview Relay in dark mode'));
    await tester.pumpAndSettle();
    expect(brightnessOf('Relay'), Brightness.dark);
    expect(brightnessOf('Coil'), Brightness.light);
    expect(settings.themeMode, CatalogThemeMode.light);

    await tester.tap(find.bySemanticsLabel('Apply Relay'));
    await tester.pumpAndSettle();
    expect(settings.themeMode, CatalogThemeMode.dark);
    expect(settings.preset, CatalogPreset.relay);
    expect(settings.presetModified, isFalse);
    await tester.tap(find.bySemanticsLabel('Edit Relay'));
    await tester.pumpAndSettle();
    settings.brand = CatalogBrand.navy;
    await tester.pumpAndSettle();
    expect(settings.presetModified, isTrue);
    final relay = find.descendant(
      of: find.byType(CoilChoiceCard),
      matching: find.text('Relay'),
    );
    await tester.ensureVisible(relay);
    await tester.tap(relay);
    await tester.pumpAndSettle();
    expect(settings.brand, CatalogPreset.relay.brand);
    expect(settings.presetModified, isFalse);
    expect(settings.themeMode, CatalogThemeMode.dark);
  });
}
