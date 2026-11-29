import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every color token, by name: the plain tokens and each role's colors.
Map<String, Color> _tokens(CoilColors c) => {
  for (var i = 1; i <= 8; i++) 'surface($i)': c.surface(i),
  'foreground': c.foreground,
  'mutedForeground': c.mutedForeground,
  'border': c.border,
  'borderStrong': c.borderStrong,
  'hover': c.hover,
  'pressed': c.pressed,
  'fill': c.fill,
  'fillStrong': c.fillStrong,
  'fillStrongHover': c.fillStrongHover,
  'ring': c.ring,
  'brand': c.brand,
  'brandInk': c.brandInk,
  'textSelection': c.textSelection,
  'mark': c.mark,
  'shadowColor': c.shadowColor,
  for (final (name, role) in [
    ('primary', c.primary),
    ('secondary', c.secondary),
    ('brandFill', c.brandFill),
    ('selection', c.selection),
    ('accent', c.accent),
    ('destructive', c.destructive),
    ('error', c.error),
    ('info', c.info),
    ('success', c.success),
    ('warning', c.warning),
  ]) ...{
    '$name.fill': role.fill,
    '$name.hover': role.hover,
    '$name.pressed': role.pressed,
    '$name.on': role.on,
    '$name.onMuted': role.onMuted,
  },
};

/// The colors of status roles that are held against the page.
const _statusTokens = [
  'destructive.on',
  'error.on',
  'info.on',
  'success.on',
  'warning.on',
];

double _ratio(Color a, Color b) => CoilColorMix.contrastRatio(a, b);

void main() {
  const defaults = {
    Brightness.light: CoilColors.light,
    Brightness.dark: CoilColors.dark,
  };
  // Warm, green, cool and magenta tints, from a hint to strongly tinted.
  const seeds = [
    (hue: 60.0, chroma: 0.01),
    (hue: 60.0, chroma: 0.04),
    (hue: 145.0, chroma: 0.03),
    (hue: 250.0, chroma: 0.02),
    (hue: 250.0, chroma: 0.06),
    (hue: 330.0, chroma: 0.05),
  ];

  for (final MapEntry(key: brightness, value: expected) in defaults.entries) {
    group(brightness.name, () {
      test('the default seeds reproduce the default palette', () {
        final generated = CoilColors.fromSeed(brightness: brightness);
        final want = _tokens(expected);
        for (final MapEntry(key: name, value: color) in _tokens(
          generated,
        ).entries) {
          final target = want[name]!;
          for (final (got, exp) in [
            (color.r, target.r),
            (color.g, target.g),
            (color.b, target.b),
            (color.a, target.a),
          ]) {
            expect((got - exp).abs(), lessThanOrEqualTo(1 / 255), reason: name);
          }
        }
        expect(generated.brightness, brightness);
      });

      for (final seed in seeds) {
        group('neutral ${seed.hue}° at ${seed.chroma}', () {
          final colors = CoilColors.fromSeed(
            brightness: brightness,
            neutralHue: seed.hue,
            neutralChroma: seed.chroma,
          );

          test('is tinted', () {
            final (l: _, :c, :h) = CoilColorMix.toOklch(colors.fill);
            expect(c, greaterThan(0.005));
            expect(h, closeTo(seed.hue, 2));
          });

          test('every text and status color keeps its contrast floor', () {
            for (var level = 1; level <= 8; level++) {
              expect(
                _ratio(colors.foreground, colors.surface(level)),
                greaterThanOrEqualTo(4.5),
                reason: 'foreground on surface($level)',
              );
            }
            for (var level = 1; level <= 3; level++) {
              expect(
                _ratio(colors.mutedForeground, colors.surface(level)),
                greaterThanOrEqualTo(4.5),
                reason: 'mutedForeground on surface($level)',
              );
            }
            final generated = _tokens(colors);
            final reference = _tokens(expected);
            for (final name in _statusTokens) {
              expect(
                _ratio(generated[name]!, colors.background),
                greaterThanOrEqualTo(
                  // A status hue is held to 3 : 1 as content.
                  math.min(
                    _ratio(reference[name]!, expected.background),
                    name == 'destructive.on' ? 4.5 : 3,
                  ),
                ),
                reason: name,
              );
              expect(
                CoilColorMix.toOklch(generated[name]!).h,
                closeTo(CoilColorMix.toOklch(reference[name]!).h, 2),
                reason: '$name keeps its hue',
              );
            }
          });

          test('keeps the surfaces in the same lightness order', () {
            double lightness(int level) =>
                CoilColorMix.toOklch(colors.surface(level)).l;
            for (var level = 1; level < 8; level++) {
              expect(
                lightness(level + 1),
                greaterThanOrEqualTo(lightness(level) - 1e-9),
                reason: 'surface(${level + 1}) vs surface($level)',
              );
            }
          });

          test('high contrast still layers on top', () {
            final high = colors.highContrast();
            expect(high.border.a, closeTo(0.4, 0.01));
            final theme = CoilThemeData(colors: colors).highContrast();
            expect(
              _ratio(
                theme.focusRing.colorOf(theme.colors),
                theme.colors.background,
              ),
              greaterThanOrEqualTo(3),
            );
            expect(high.surfaces, colors.surfaces);
          });
        });
      }
    });
  }

  test('a brand seed sets the brand and the focus ring', () {
    const teal = Color(0xFF14B8A6);
    final colors = CoilColors.fromSeed(
      brightness: Brightness.light,
      brand: teal,
    );
    expect(colors.brand, teal);
    expect(const CoilFocusRingTheme().colorOf(colors), colors.ring);
  });

  test('oklch maps out-of-gamut colors at the same lightness and hue', () {
    final color = CoilColorMix.oklch(0.97, 0.3, 30);
    final (:l, :c, :h) = CoilColorMix.toOklch(color);
    expect(l, closeTo(0.97, 0.002));
    expect(c, lessThan(0.3));
    expect(h, closeTo(30, 2));
  });
}
