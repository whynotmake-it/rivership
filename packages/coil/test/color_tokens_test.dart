import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/paint_probe.dart';
import 'src/select_harness.dart';

/// Brands from grey to saturated, light to deep: the ones where a selection
/// preset has to fall back or work for.
const _seeds = {
  'default': null,
  'graphite': Color(0xFF3F3F46),
  'yellow': Color(0xFFFACC15),
  'teal': Color(0xFF14B8A6),
  'navy': Color(0xFF1E3A8A),
  'purple': Color(0xFF8B5CF6),
};

/// Warm and cool tinted neutrals as well as pure grey.
const _neutrals = [(hue: 0.0, chroma: 0.0), (hue: 60.0, chroma: 0.012)];

Color _over(Color wash, Color ground) => Color.alphaBlend(wash, ground);

void main() {
  group('every selection preset keeps its label legible', () {
    for (final brightness in Brightness.values) {
      for (final style in CoilSelection.values) {
        test('${brightness.name} ${style.name}', () {
          for (final MapEntry(key: name, value: brand) in _seeds.entries) {
            for (final neutral in _neutrals) {
              final colors = CoilColors.fromSeed(
                brightness: brightness,
                brand: brand,
                neutralHue: neutral.hue,
                neutralChroma: neutral.chroma,
                selection: style,
              );
              // The same recipe, applied afterwards for one subtree.
              expect(
                colors.withSelection(style).selection,
                colors.selection,
                reason: '$name withSelection',
              );
              for (var level = 1; level <= 5; level++) {
                final ground = _over(
                  colors.selection.fill,
                  colors.surface(level),
                );
                expect(
                  CoilColorMix.contrastRatio(colors.selection.on, ground),
                  greaterThanOrEqualTo(4.5),
                  reason:
                      '$name ${neutral.hue}°: ${style.name} label on '
                      'surface($level)',
                );
              }
            }
          }
        });
      }
    }
  });

  testWidgets('overriding one token restyles what uses it, and nothing else', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(600, 200);
    addTearDown(tester.view.reset);
    const plum = Color(0xFF7E22CE);
    const colors = CoilColors.light;
    final overridden = colors.copyWith(
      selection: CoilColorRole.solid(plum, const Color(0xFFFFFFFF)),
    );

    Widget menu(String key) => SizedBox(
      key: ValueKey(key),
      width: 240,
      child: const CoilSidebarMenu(
        items: [
          CoilSidebarItem(label: Text('Inbox'), selected: true),
          CoilSidebarItem(label: Text('Drafts')),
        ],
      ),
    );

    await tester.pumpWidget(
      testApp(
        home: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            menu('default'),
            CoilTheme.override(
              transform: (t) => t.copyWith(colors: overridden),
              child: menu('overridden'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<Color> row(String menuKey, String label) {
      final menuBox = tester.getRect(find.byKey(ValueKey(menuKey)));
      final labelBox = tester.getRect(
        find.descendant(
          of: find.byKey(ValueKey(menuKey)),
          matching: find.text(label),
        ),
      );
      // Inside the row, to the right of its label.
      return colorAt(
        tester,
        find.byKey(appBoundary),
        Offset(menuBox.right - 24, labelBox.center.dy),
      );
    }

    final page = colors.background;
    final selected = _over(colors.selection.fill, page);
    expect(
      isNear(await row('overridden', 'Inbox'), plum),
      isTrue,
      reason: 'the overridden selection paints',
    );
    expect(
      isNear(await row('default', 'Inbox'), selected),
      isTrue,
      reason: 'a sibling outside the override keeps the default selection',
    );
    expect(
      isNear(await row('overridden', 'Drafts'), page),
      isTrue,
      reason: 'an unselected row in the override is untouched',
    );
  });
}
