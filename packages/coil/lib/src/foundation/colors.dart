/// @docImport 'package:coil/src/foundation/theme.dart';
/// @docImport 'package:coil/src/primitives/drawer.dart';
/// @docImport 'package:coil/src/primitives/surface.dart';
/// @docImport 'package:flutter/widgets.dart';
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:coil/src/foundation/color_mix.dart';
import 'package:coil/src/foundation/color_role.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// How [CoilColors.fromSeed] turns the brand into [CoilColors.brandFill],
/// the fill of surfaces that carry text on the brand (the brand button, the
/// brand badge).
enum CoilBrandFill {
  /// The brand, deepened or lightened in Oklch (hue and chroma kept) until
  /// its label reaches 4.5 : 1, Coil's floor for text, also at the button's
  /// slightly lighter hover and darker pressed tones.
  ///
  /// A brand that already passes is kept. The default.
  accessible,

  /// The brand exactly as given, under whichever label (white or
  /// near-black) reads better by APCA.
  ///
  /// On a mid-tone brand, such as Coil's own blue or an orange, the label
  /// falls below 4.5 : 1.
  exact,
}

/// How the current item is marked: the [CoilColors.selection] role that
/// [CoilColors.fromSeed] and [CoilColors.withSelection] derive.
///
/// The selected tab's pill, the selected toggle segments, the selected row of
/// a sidebar, menu, or list, and the selected calendar day read the
/// `selection` role; none of them knows which preset made it. Hover hovers
/// the selection role's own `hover`, never the grey wash.
enum CoilSelection {
  /// The neutral wash under the foreground ([CoilColors.pressed] and
  /// [CoilColors.foreground]). The default.
  neutral,

  /// A translucent brand wash under brand ink ([CoilColors.brandInk]).
  ///
  /// Falls back to [neutral] for a grey brand (below
  /// [CoilColors.brandChromaFloor]), where a grey wash under grey ink could
  /// only lower contrast.
  brand,

  /// The primary button's colors: the foreground as a fill, the page under
  /// it as the label (white on black in dark).
  inverse,

  /// The accessible brand fill ([CoilColors.brandFill]) under its label.
  ///
  /// Falls back to [neutral] for a grey brand.
  brandSolid,
}

/// Coil's color tokens.
///
/// Every color Coil paints is a token here, so every one can be overridden:
/// [CoilColors.light] and [CoilColors.dark] are the defaults, [copyWith]
/// changes any token, and a component never computes a color of its own
/// from them. The math (Oklch lightness, contrast floors, washes, state
/// tones) lives in the constructors and helpers that build the tokens:
/// [CoilColors.fromSeed], [highContrast], [withSelection], and the
/// [CoilColorRole] factories.
///
/// Plain tokens are single colors: the [surfaces] ladder, text
/// ([foreground], [mutedForeground]), the hairlines ([border],
/// [borderFaint], [borderStrong]), the neutral washes ([hover], [pressed]),
/// the quiet fills ([fill], [fillStrong], [fillStrongHover]), the brand
/// ([brand], [brandInk], [ring], [mark], [textSelection]), and the depth
/// ([shadowColor], [scrim]). A [CoilColorRole] bundles the five colors of one
/// kind of painted surface: [primary], [secondary], [brandFill], [selection],
/// [accent], and the status roles ([destructive], [error], [info], [success],
/// [warning]).
@immutable
class CoilColors with Diagnosticable {
  /// Creates a color set.
  ///
  /// Prefer [CoilColors.light] or [CoilColors.dark] with [copyWith], or
  /// [CoilColors.fromSeed].
  const CoilColors({
    required this.brightness,
    required this.surfaces,
    required this.foreground,
    required this.mutedForeground,
    required this.border,
    required this.borderFaint,
    required this.borderStrong,
    required this.hover,
    required this.pressed,
    required this.fill,
    required this.fillStrong,
    required this.fillStrongHover,
    required this.ring,
    required this.brand,
    required this.brandInk,
    required this.textSelection,
    required this.mark,
    required this.shadowColor,
    required this.scrim,
    required this.primary,
    required this.secondary,
    required this.brandFill,
    required this.selection,
    required this.accent,
    required this.destructive,
    required this.error,
    required this.info,
    required this.success,
    required this.warning,
    this.brandFillPolicy = CoilBrandFill.accessible,
    this.selectionStyle = CoilSelection.neutral,
  });

  /// A full palette from a [brand] color and a neutral tone, for
  /// [brightness].
  ///
  /// The neutral tone tints every grey: surfaces, text, fills, and borders
  /// take [neutralHue] (an Oklch hue in degrees: about 60 is warm, 250 is
  /// cool) at [neutralChroma] (Oklch chroma: 0 is pure grey, 0.01 a hint,
  /// 0.03 clearly tinted). Each token keeps the lightness and opacity it has
  /// in [CoilColors.light] or [CoilColors.dark], so the palette keeps its
  /// contrast and surface order. Where a color can't hold the chroma (white,
  /// black, the lightest surfaces), it gets as much as fits.
  ///
  /// Text and status colors keep the contrast they have against the default
  /// background: if the tint lowers it, they get lighter or darker, never a
  /// different hue.
  ///
  /// [brand] is used as given (the default is Coil's blue), in light, dark,
  /// and high contrast alike: it stays [CoilColors.brand], and the focus
  /// ring, the checked controls ([accent]), and text selection
  /// follow it (the theme's high contrast darkens only the focus ring, to
  /// 3 : 1). Surfaces that carry text on the brand use [brandFill], derived
  /// from it by [brandFill] ([CoilBrandFill.accessible] by default). In
  /// dark, the accessible fill of a deep brand, such as navy, is first
  /// lifted to Oklch lightness 0.5 so it stands off the page.
  ///
  /// [selection] picks how the current item is marked (see
  /// [CoilSelection]); it is the neutral wash by default.
  ///
  /// With the defaults this is [CoilColors.light] or [CoilColors.dark].
  ///
  /// ```dart
  /// CoilThemeData(
  ///   colors: CoilColors.fromSeed(
  ///     brightness: Brightness.light,
  ///     brand: const Color(0xFF14B8A6),
  ///     neutralHue: 60,
  ///     neutralChroma: 0.01,
  ///     selection: CoilSelection.brand,
  ///   ),
  /// )
  /// ```
  factory CoilColors.fromSeed({
    required Brightness brightness,
    Color? brand,
    CoilBrandFill brandFill = CoilBrandFill.accessible,
    CoilSelection selection = CoilSelection.neutral,
    double neutralHue = 0,
    double neutralChroma = 0,
  }) {
    // The recipe: every token's lightness and alpha, read from the default
    // palette for this brightness.
    final base = brightness == Brightness.dark ? dark : light;
    Color neutral(Color token) => CoilColorMix.oklch(
      CoilColorMix.toOklch(token).l,
      neutralChroma,
      neutralHue,
      alpha: token.a,
    );
    final surfaces = [for (final surface in base.surfaces) neutral(surface)];
    final background = surfaces[0];
    // Keeps the contrast [token] has against the default background.
    Color legible(Color token, Color generated) =>
        CoilColorMix.ensureContrastByLightness(
          generated,
          background,
          CoilColorMix.contrastRatio(token, base.background),
        );
    Color text(Color token) => legible(token, neutral(token));
    Color status(Color token) => legible(token, token);
    final foreground = text(base.foreground);
    final mutedForeground = text(base.mutedForeground);
    final dark_ = brightness == Brightness.dark;

    // The status roles: a wash of the status color, the color held to 3 : 1
    // against the page as content.
    CoilColorRole statusRole(CoilColorRole role) {
      final hue = status(role.fill.withValues(alpha: 1));
      return CoilColorRole.wash(
        hue,
        CoilColorMix.ensureContrastByLightness(hue, background, 3.05),
        fillAlpha: _statusAlphas.fill,
        hoverAlpha: _statusAlphas.hover,
        pressedAlpha: _statusAlphas.pressed,
      );
    }

    // The destructive button: washes of red-500 under the label red
    // (4.5 : 1); `onMuted` is the label at 50 %.
    final washes = dark_ ? _destructiveDarkAlphas : _destructiveLightAlphas;
    final destructive = CoilColorRole.wash(
      status(base.destructive.fill.withValues(alpha: 1)),
      status(base.destructive.on),
      fillAlpha: washes.fill,
      hoverAlpha: washes.hover,
      pressedAlpha: washes.pressed,
    );
    // The error status (field error text and border, the destructive
    // banner): a status role like [info].
    final error = statusRole(base.error);
    final secondary = CoilColorRole(
      fill: neutral(base.secondary.fill),
      hover: neutral(base.secondary.hover),
      pressed: neutral(base.secondary.pressed),
      on: foreground,
      onMuted: mutedForeground,
    );
    return _assemble(
      brightness: brightness,
      surfaces: surfaces,
      foreground: foreground,
      mutedForeground: mutedForeground,
      borderAlpha: _borderAlpha,
      borderFaintAlpha: _borderFaintAlpha,
      borderStrongAlpha: _borderStrongAlpha,
      hover: neutral(base.hover),
      pressed: neutral(base.pressed),
      fill: neutral(base.fill),
      fillStrong: neutral(base.fillStrong),
      fillStrongHover: neutral(base.fillStrongHover),
      shadowColor: neutral(base.shadowColor),
      scrim: base.scrim,
      secondary: secondary,
      destructive: destructive,
      error: error,
      info: statusRole(base.info),
      success: statusRole(base.success),
      warning: statusRole(base.warning),
      brand: brand ?? base.brand,
      policy: brandFill,
      selectionStyle: selection,
    );
  }

  /// Builds a palette from its plain tokens and derives everything that
  /// follows from them: the stored hairlines, the brand tokens, [primary],
  /// and [selection].
  // A private builder shared by fromSeed.
  // ignore: prefer_constructors_over_static_methods
  static CoilColors _assemble({
    required Brightness brightness,
    required List<Color> surfaces,
    required Color foreground,
    required Color mutedForeground,
    required double borderAlpha,
    required double borderFaintAlpha,
    required double borderStrongAlpha,
    required Color hover,
    required Color pressed,
    required Color fill,
    required Color fillStrong,
    required Color fillStrongHover,
    required Color shadowColor,
    required Color scrim,
    required CoilColorRole secondary,
    required CoilColorRole destructive,
    required CoilColorRole error,
    required CoilColorRole info,
    required CoilColorRole success,
    required CoilColorRole warning,
    required Color brand,
    required CoilBrandFill policy,
    required CoilSelection selectionStyle,
  }) {
    final background = surfaces[0];
    final strength = _mutedStrength(foreground, mutedForeground, background);
    final primary = CoilColorRole.solid(
      foreground,
      background,
      mutedStrength: strength,
    );
    final tokens = _brandTokens(brand, surfaces, brightness, policy, strength);
    return CoilColors(
      brightness: brightness,
      surfaces: surfaces,
      foreground: foreground,
      mutedForeground: mutedForeground,
      border: foreground.withValues(alpha: borderAlpha),
      borderFaint: foreground.withValues(alpha: borderFaintAlpha),
      borderStrong: foreground.withValues(alpha: borderStrongAlpha),
      hover: hover,
      pressed: pressed,
      fill: fill,
      fillStrong: fillStrong,
      fillStrongHover: fillStrongHover,
      ring: tokens.ring,
      brand: brand,
      brandInk: tokens.ink,
      textSelection: tokens.textSelection,
      mark: _markFor(selectionStyle, foreground, tokens.ring, brand),
      shadowColor: shadowColor,
      scrim: scrim,
      primary: primary,
      secondary: secondary,
      brandFill: tokens.fill,
      selection: _selectionFor(
        selectionStyle,
        foreground: foreground,
        mutedForeground: mutedForeground,
        hover: hover,
        pressed: pressed,
        primary: primary,
        brandFill: tokens.fill,
        brandInk: tokens.ink,
        brandWash: tokens.wash,
        brand: brand,
      ),
      accent: tokens.accent,
      destructive: destructive,
      error: error,
      info: info,
      success: success,
      warning: warning,
      brandFillPolicy: policy,
      selectionStyle: selectionStyle,
    );
  }

  /// How strongly [mutedForeground] reads against [background] compared with
  /// [foreground], in Oklab lightness: 1 is the foreground, 0 the page.
  static double _mutedStrength(
    Color foreground,
    Color mutedForeground,
    Color background,
  ) {
    final f = CoilColorMix.toOklch(foreground).l;
    final m = CoilColorMix.toOklch(mutedForeground).l;
    final b = CoilColorMix.toOklch(background).l;
    if ((f - b).abs() < 1e-6) return 0.6;
    return ((m - b) / (f - b)).clamp(0.0, 1.0);
  }

  /// The mark color for a selection preset: the brand mark under the brand
  /// presets (a chromatic brand), [foreground] otherwise.
  static Color _markFor(
    CoilSelection style,
    Color foreground,
    Color ring,
    Color brand,
  ) {
    final chromatic = CoilColorMix.toOklch(brand).c >= brandChromaFloor;
    return switch (style) {
      CoilSelection.brand || CoilSelection.brandSolid when chromatic => ring,
      _ => foreground,
    };
  }

  static CoilColorRole _selectionFor(
    CoilSelection style, {
    required Color foreground,
    required Color mutedForeground,
    required Color hover,
    required Color pressed,
    required CoilColorRole primary,
    required CoilColorRole brandFill,
    required Color brandInk,
    required Color brandWash,
    required Color brand,
  }) {
    final chromatic = CoilColorMix.toOklch(brand).c >= brandChromaFloor;
    // A translucent role's hover is a wash the hover highlight paints over
    // its fill, so it adds to the selection instead of replacing it.
    final neutral = CoilColorRole(
      fill: pressed,
      hover: hover,
      pressed: pressed,
      on: foreground,
      onMuted: mutedForeground,
    );
    return switch (style) {
      CoilSelection.neutral => neutral,
      CoilSelection.inverse => primary,
      CoilSelection.brand when chromatic => CoilColorRole(
        fill: brandWash,
        hover: brandWash.withValues(alpha: 0.08),
        pressed: brandWash.withValues(alpha: 0.14),
        on: brandInk,
        onMuted: brandInk.withValues(alpha: 0.7),
      ),
      CoilSelection.brandSolid when chromatic => brandFill,
      CoilSelection.brand || CoilSelection.brandSolid => neutral,
    };
  }

  /// The brand-derived tokens for [brand] over [surfaces].
  static ({
    CoilColorRole fill,
    Color ink,
    Color wash,
    Color ring,
    CoilColorRole accent,
    Color textSelection,
  })
  _brandTokens(
    Color brand,
    List<Color> surfaces,
    Brightness brightness,
    CoilBrandFill policy,
    double mutedStrength,
  ) {
    final accents = brandAccents(brand, surfaces, brightness, policy);
    final ring = brandMarkFor(brand, surfaces, brightness, policy);
    return (
      fill: CoilColorRole.accessible(
        brand,
        contrast: policy == CoilBrandFill.accessible ? 4.5 : null,
        minLightness:
            policy == CoilBrandFill.accessible && brightness == Brightness.dark
            ? 0.5
            : 0,
        mutedStrength: mutedStrength,
      ),
      ink: accents.ink,
      wash: accents.wash,
      ring: ring,
      accent: CoilColorRole.accent(ring, mutedStrength: mutedStrength),
      textSelection: brand.withValues(alpha: 0.3),
    );
  }

  /// The hairline opacity over [foreground]: 12 %, 40 % in high contrast.
  static const _borderAlpha = 0.12;
  static const _borderFaintAlpha = 0.072;
  static const _borderStrongAlpha = 0.4;

  /// Status washes: 8 % at rest, 12 % under the pointer, 16 % pressed.
  static const _statusAlphas = (fill: 0.08, hover: 0.12, pressed: 0.16);

  /// The destructive button's wash: 15 % at rest and pressed, 25 % under the
  /// pointer (and held selected) in light; 20 % and 30 % in dark.
  static const _destructiveLightAlphas = (
    fill: 0.15,
    hover: 0.25,
    pressed: 0.15,
  );
  static const _destructiveDarkAlphas = (
    fill: 0.20,
    hover: 0.30,
    pressed: 0.20,
  );

  /// The light theme (`light-dark()` first arguments).
  static const light = CoilColors(
    brightness: Brightness.light,
    surfaces: [
      Color(0xFFFAFAFA),
      Color(0xFFFCFCFC),
      Color(0xFFFFFFFF),
      Color(0xFFFFFFFF),
      Color(0xFFFFFFFF),
      Color(0xFFFFFFFF),
      Color(0xFFFFFFFF),
      Color(0xFFFFFFFF),
    ],
    foreground: Color(0xFF171717),
    mutedForeground: Color(0xFF737373),
    border: Color(0x1F171717), // foreground at 12 %
    borderFaint: Color(0x12171717), // foreground at 7.2 %
    borderStrong: Color(0x66171717), // foreground at 40 %
    hover: Color(0x0A000000), // rgb(0 0 0 / 0.04)
    pressed: Color(0x12000000), // rgb(0 0 0 / 0.07)
    fill: Color(0xFFF4F4F5),
    fillStrong: Color(0xFFE5E5E5),
    fillStrongHover: Color(0xFFC7C7C7), // fillStrong, 10 % toward black
    ring: Color(0xFF618DF4), // brand, deepened to 3 : 1
    brand: Color(0xFF6B97FF),
    brandInk: Color(0xFF3E65C8), // brand, darkened to 4.5 : 1 on its wash
    textSelection: Color(0x4D6B97FF), // brand at 30 %
    mark: Color(0xFF171717),
    shadowColor: Color(0x0F000000), // rgb(0 0 0 / 0.06)
    scrim: Color.from(alpha: 0.2, red: 0, green: 0, blue: 0),
    primary: CoilColorRole(
      fill: Color(0xFF171717),
      hover: Color(0xFF292929),
      pressed: Color(0xFF3D3D3D),
      on: Color(0xFFFAFAFA),
      onMuted: Color(0xFF949494),
    ),
    secondary: CoilColorRole(
      fill: Color(0x14000000), // rgb(0 0 0 / 0.08)
      hover: Color(0x11000000), // rgb(0 0 0 / 0.065)
      pressed: Color(0x14000000),
      on: Color(0xFF171717),
      onMuted: Color(0xFF737373),
    ),
    brandFill: CoilColorRole(
      fill: Color(0xFF4168CB),
      hover: Color(0xFF4971D6),
      pressed: Color(0xFF385FC1),
      on: Color(0xFFFFFFFF),
      onMuted: Color(0xFFA9BBE8),
    ),
    selection: CoilColorRole(
      fill: Color(0x12000000),
      hover: Color(0x0A000000),
      pressed: Color(0x12000000),
      on: Color(0xFF171717),
      onMuted: Color(0xFF737373),
    ),
    accent: CoilColorRole(
      fill: Color(0xFF618DF4),
      hover: Color(0xFF567DDA),
      pressed: Color(0xFF4D70C4),
      on: Color(0xFFFFFFFF),
      onMuted: Color(0xFFB8CCFA),
    ),
    destructive: CoilColorRole(
      fill: Color(0x26FB2C36), // tailwind v4 red-500 at 15 %
      hover: Color(0x40FB2C36),
      pressed: Color(0x26FB2C36),
      on: Color(0xFFC10007), // tailwind v4 red-700
      onMuted: Color(0x80C10007),
    ),
    error: CoilColorRole(
      fill: Color(0x14EF4444),
      hover: Color(0x1FEF4444),
      pressed: Color(0x29EF4444),
      on: Color(0xFFEF4444),
      onMuted: Color(0x80EF4444),
    ),
    info: CoilColorRole(
      fill: Color(0x143B82F6),
      hover: Color(0x1F3B82F6),
      pressed: Color(0x293B82F6),
      on: Color(0xFF3B82F6),
      onMuted: Color(0x803B82F6),
    ),
    success: CoilColorRole(
      fill: Color(0x1422C55E),
      hover: Color(0x1F22C55E),
      pressed: Color(0x2922C55E),
      on: Color(0xFF00A74A), // success, held to 3 : 1
      onMuted: Color(0x8000A74A),
    ),
    warning: CoilColorRole(
      fill: Color(0x14F59E0B),
      hover: Color(0x1FF59E0B),
      pressed: Color(0x29F59E0B),
      on: Color(0xFFC98000), // warning, held to 3 : 1
      onMuted: Color(0x80C98000),
    ),
  );

  /// The dark theme (`light-dark()` second arguments).
  static const dark = CoilColors(
    brightness: Brightness.dark,
    surfaces: [
      Color(0xFF171717),
      Color(0xFF1E1E1E),
      Color(0xFF252525),
      Color(0xFF2C2C2C),
      Color(0xFF333333),
      Color(0xFF3A3A3A),
      Color(0xFF414141),
      Color(0xFF484848),
    ],
    foreground: Color(0xFFF5F5F5),
    mutedForeground: Color(0xFFA3A3A3),
    border: Color(0x1FF5F5F5), // foreground at 12 %
    borderFaint: Color(0x12F5F5F5), // foreground at 7.2 %
    borderStrong: Color(0x66F5F5F5), // foreground at 40 %
    hover: Color(0x0FFFFFFF), // rgb(255 255 255 / 0.06)
    pressed: Color(0x1AFFFFFF), // rgb(255 255 255 / 0.1)
    fill: Color(0xFF1E1E1E),
    fillStrong: Color(0xFF525252),
    fillStrongHover: Color(0xFF626262), // fillStrong, 10 % toward white
    ring: Color(0xFF6B97FF), // brand
    brand: Color(0xFF6B97FF),
    brandInk: Color(0xFF98B8FF), // brand, lightened to 4.5 : 1 on its wash
    textSelection: Color(0x4D6B97FF), // brand at 30 %
    mark: Color(0xFFF5F5F5),
    shadowColor: Color(0x0F000000),
    scrim: Color.from(alpha: 0.3, red: 0, green: 0, blue: 0),
    primary: CoilColorRole(
      fill: Color(0xFFF5F5F5),
      hover: Color(0xFFDCDCDC),
      pressed: Color(0xFFC3C3C3),
      on: Color(0xFF171717),
      onMuted: Color(0xFF616161),
    ),
    secondary: CoilColorRole(
      fill: Color(0x40FFFFFF), // rgb(255 255 255 / 0.25)
      hover: Color(0x33FFFFFF), // rgb(255 255 255 / 0.2)
      pressed: Color(0x40FFFFFF),
      on: Color(0xFFF5F5F5),
      onMuted: Color(0xFFA3A3A3),
    ),
    brandFill: CoilColorRole(
      fill: Color(0xFF4168CB),
      hover: Color(0xFF4971D6),
      pressed: Color(0xFF385FC1),
      on: Color(0xFFFFFFFF),
      onMuted: Color(0xFFC0CDEE),
    ),
    selection: CoilColorRole(
      fill: Color(0x1AFFFFFF),
      hover: Color(0x0FFFFFFF),
      pressed: Color(0x1AFFFFFF),
      on: Color(0xFFF5F5F5),
      onMuted: Color(0xFFA3A3A3),
    ),
    accent: CoilColorRole(
      fill: Color(0xFF6B97FF),
      hover: Color(0xFF5F87E4),
      pressed: Color(0xFF5579CE),
      on: Color(0xFFFFFFFF),
      onMuted: Color(0xFFCEDCFF),
    ),
    destructive: CoilColorRole(
      fill: Color(0x33FB2C36), // tailwind v4 red-500 at 20 %
      hover: Color(0x4DFB2C36),
      pressed: Color(0x33FB2C36),
      on: Color(0xFFFF6467), // tailwind v4 red-400
      onMuted: Color(0x80FF6467),
    ),
    error: CoilColorRole(
      fill: Color(0x14FCA5A5),
      hover: Color(0x1FFCA5A5),
      pressed: Color(0x29FCA5A5),
      on: Color(0xFFFCA5A5),
      onMuted: Color(0x80FCA5A5),
    ),
    info: CoilColorRole(
      fill: Color(0x1493C5FD),
      hover: Color(0x1F93C5FD),
      pressed: Color(0x2993C5FD),
      on: Color(0xFF93C5FD),
      onMuted: Color(0x8093C5FD),
    ),
    success: CoilColorRole(
      fill: Color(0x1486EFAC),
      hover: Color(0x1F86EFAC),
      pressed: Color(0x2986EFAC),
      on: Color(0xFF86EFAC),
      onMuted: Color(0x8086EFAC),
    ),
    warning: CoilColorRole(
      fill: Color(0x14FCD34D),
      hover: Color(0x1FFCD34D),
      pressed: Color(0x29FCD34D),
      on: Color(0xFFFCD34D),
      onMuted: Color(0x80FCD34D),
    ),
  );

  /// Whether this is the light or the dark side.
  final Brightness brightness;

  /// The 8-level surface ladder (`--surface-1` .. `--surface-8`).
  final List<Color> surfaces;

  /// `--background`, the page floor (`--surface-1`).
  Color get background => surfaces[0];

  /// `--foreground`: primary text.
  final Color foreground;

  /// `--muted-foreground`: secondary text, placeholders, idle labels.
  final Color mutedForeground;

  /// `--border`: the hairline, [foreground] at 12 % (40 % in high contrast).
  ///
  /// Stored, so it overrides like any token; [CoilColors.fromSeed] and
  /// [CoilColors.highContrast] derive it.
  final Color border;

  /// The faint hairline between the rows of a list or a menu, and the rail
  /// that joins steps: [foreground] at 7.2 % (24 % in high contrast).
  final Color borderFaint;

  /// The hairline of a control that is hovered, focused, or selected:
  /// [foreground] at 40 % (70 % in high contrast).
  final Color borderStrong;

  /// `--hover`: the translucent wash under the pointer on a ghost control or
  /// a row.
  final Color hover;

  /// `--active`: the translucent wash of a pressed ghost control or row, and
  /// the neutral selection.
  final Color pressed;

  /// `--muted`: the quiet fill behind grouped controls.
  final Color fill;

  /// A stronger fill than [fill]: the switch's off track, the neutral badge,
  /// a thin bar's rail. Not the brand color; see [accent] for that.
  final Color fillStrong;

  /// [fillStrong] under the pointer.
  final Color fillStrongHover;

  /// The focus ring.
  ///
  /// Under [CoilBrandFill.accessible] it reaches 3 : 1 against the surfaces
  /// controls sit on (levels 1 to 5: the page, cards, popovers, sheets, and
  /// dialogs), as WCAG asks of a control's marks: a brand that doesn't is
  /// moved in Oklch lightness, chroma kept, darker in light (Coil's blue a
  /// little, a yellow to amber) and lighter in dark (navy, graphite). A
  /// brand that already shows is [brand] itself; so is
  /// [CoilBrandFill.exact].
  final Color ring;

  /// The one brand color, exactly as the theme gives it. Always present.
  ///
  /// Text never sits on it: see [brandFill] for a surface that carries
  /// text, [brandInk] for brand-colored text, and [ring] for marks.
  final Color brand;

  /// [brand] as text on the page and on [selection] when it is the brand
  /// wash.
  ///
  /// Under [CoilBrandFill.accessible] it's lightened or darkened in Oklch
  /// until it reaches 4.5 : 1 on the brand wash over every surface a control
  /// sits on (levels 1 to 5) and on each bare surface, and a yellow darkens
  /// toward amber rather than olive; under [CoilBrandFill.exact] it's
  /// [brand].
  final Color brandInk;

  /// The highlight behind selected text: [brand] at 30 %.
  final Color textSelection;

  /// The color of checked marks and the caret: the selected radio's dot, the
  /// checkbox's tick, and the text cursor.
  ///
  /// [foreground] under the neutral and inverse [selection] presets; the 3 : 1
  /// brand mark ([ring]) under [CoilSelection.brand] and
  /// [CoilSelection.brandSolid] (a grey brand falls back to [foreground]).
  /// The switch's on track is [accent], whatever the preset.
  final Color mark;

  /// `--shadow-color`.
  final Color shadowColor;

  /// The scrim behind Coil's modal surfaces: sheets, centered and drawer
  /// dialogs, and a [CoilDrawer] sliding over the page.
  ///
  /// Black at 20 % in light and 30 % in dark, where black dims less. Nothing
  /// blurs the page behind it.
  final Color scrim;

  /// The primary button: [foreground] as a fill under the page color as the
  /// label, hover and pressed mixed toward the label.
  ///
  /// Built by [CoilColorRole.solid].
  final CoilColorRole primary;

  /// The secondary button: a see-through wash under [foreground].
  final CoilColorRole secondary;

  /// A surface that carries text on the brand: the brand button and the
  /// brand badge.
  ///
  /// [CoilColors.fromSeed] derives it from [brand] by a [CoilBrandFill]
  /// policy ([CoilColorRole.accessible] under the default); it can be a
  /// little deeper than [brand]. High contrast always uses the accessible
  /// fill.
  final CoilColorRole brandFill;

  /// The current item: the selected row of a sidebar, menu, list, or
  /// calendar, the selected tab's pill, and the selected toggle segments.
  ///
  /// [CoilColors.fromSeed] derives it from a [CoilSelection] preset. Hovering a
  /// selected item uses [CoilColorRole.hover], never [hover].
  final CoilColorRole selection;

  /// The checked-control color, like CSS `accent-color`: the switch's on
  /// track, the radio's dot, the checkbox's tick, the slider's range.
  ///
  /// [CoilColorRole.fill] is [ring]; [CoilColorRole.on] is white or
  /// near-black by APCA.
  final CoilColorRole accent;

  /// The destructive button: [CoilColorRole.on] is the red label (4.5 : 1),
  /// and [CoilColorRole.fill], `hover`, and `pressed` its red washes. Error
  /// text and borders are [error].
  final CoilColorRole destructive;

  /// An error status, like [info]: [CoilColorRole.on] is the red of field
  /// error text and the destructive banner's icon, [CoilColorRole.fill] the
  /// banner's wash, and [CoilColorRole.onMuted] the error border of a field,
  /// checkbox, or input.
  final CoilColorRole error;

  /// An informational status: a wash, with [CoilColorRole.on] the hue held
  /// to 3 : 1 against the page.
  final CoilColorRole info;

  /// A success status; see [info].
  final CoilColorRole success;

  /// A warning status; see [info].
  final CoilColorRole warning;

  /// How [brandFill], [brandInk], [ring], [accent], [textSelection] and
  /// [selection] derive from [brand]: what [CoilColors.fromSeed] was given,
  /// and what [copyWith] uses when it derives them again for a new brand.
  final CoilBrandFill brandFillPolicy;

  /// The preset [selection] was derived from: what [CoilColors.fromSeed] was
  /// given, and what [copyWith] uses when it derives it again.
  final CoilSelection selectionStyle;

  /// Linearly interpolates two color sets, for animated theme changes.
  // A static lerp, like Color.lerp and TextStyle.lerp.
  // ignore: prefer_constructors_over_static_methods
  static CoilColors lerp(CoilColors a, CoilColors b, double t) {
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    CoilColorRole r(CoilColorRole x, CoilColorRole y) =>
        CoilColorRole.lerp(x, y, t);
    return CoilColors(
      brightness: t < 0.5 ? a.brightness : b.brightness,
      surfaces: [
        for (var i = 0; i < 8; i++) c(a.surfaces[i], b.surfaces[i]),
      ],
      foreground: c(a.foreground, b.foreground),
      mutedForeground: c(a.mutedForeground, b.mutedForeground),
      border: c(a.border, b.border),
      borderFaint: c(a.borderFaint, b.borderFaint),
      borderStrong: c(a.borderStrong, b.borderStrong),
      hover: c(a.hover, b.hover),
      pressed: c(a.pressed, b.pressed),
      fill: c(a.fill, b.fill),
      fillStrong: c(a.fillStrong, b.fillStrong),
      fillStrongHover: c(a.fillStrongHover, b.fillStrongHover),
      ring: c(a.ring, b.ring),
      brand: c(a.brand, b.brand),
      brandInk: c(a.brandInk, b.brandInk),
      textSelection: c(a.textSelection, b.textSelection),
      mark: c(a.mark, b.mark),
      shadowColor: c(a.shadowColor, b.shadowColor),
      scrim: c(a.scrim, b.scrim),
      primary: r(a.primary, b.primary),
      secondary: r(a.secondary, b.secondary),
      brandFill: r(a.brandFill, b.brandFill),
      selection: r(a.selection, b.selection),
      accent: r(a.accent, b.accent),
      destructive: r(a.destructive, b.destructive),
      error: r(a.error, b.error),
      info: r(a.info, b.info),
      success: r(a.success, b.success),
      warning: r(a.warning, b.warning),
      brandFillPolicy: t < 0.5 ? a.brandFillPolicy : b.brandFillPolicy,
      selectionStyle: t < 0.5 ? a.selectionStyle : b.selectionStyle,
    );
  }

  /// Returns a copy with the given tokens replaced.
  ///
  /// Tokens derived from others are derived again, unless you pass them too:
  /// change the brand with `copyWith(brand: …)` and [ring], [mark],
  /// [textSelection], [brandInk], [brandFill], [accent], and [selection]
  /// follow it (by [brandFillPolicy], the one given here or this palette's);
  /// change [foreground] and [border], [borderStrong] and [primary] follow;
  /// change [selectionStyle] and [selection] is derived again. A role you
  /// change is used as given.
  CoilColors copyWith({
    Brightness? brightness,
    List<Color>? surfaces,
    Color? foreground,
    Color? mutedForeground,
    Color? border,
    Color? borderFaint,
    Color? borderStrong,
    Color? hover,
    Color? pressed,
    Color? fill,
    Color? fillStrong,
    Color? fillStrongHover,
    Color? ring,
    Color? brand,
    Color? brandInk,
    Color? textSelection,
    Color? mark,
    Color? shadowColor,
    Color? scrim,
    CoilColorRole? primary,
    CoilColorRole? secondary,
    CoilColorRole? brandFill,
    CoilColorRole? selection,
    CoilColorRole? accent,
    CoilColorRole? destructive,
    CoilColorRole? error,
    CoilColorRole? info,
    CoilColorRole? success,
    CoilColorRole? warning,
    CoilBrandFill? brandFillPolicy,
    CoilSelection? selectionStyle,
  }) {
    final newBrightness = brightness ?? this.brightness;
    final newBrand = brand ?? this.brand;
    final newPolicy = brandFillPolicy ?? this.brandFillPolicy;
    final newStyle = selectionStyle ?? this.selectionStyle;
    final newSurfaces = surfaces ?? this.surfaces;
    final newForeground = foreground ?? this.foreground;
    final newMuted = mutedForeground ?? this.mutedForeground;
    // A new brand, side or policy gets its own brand tokens unless they're
    // given.
    final rebrand =
        newBrand != this.brand ||
        newBrightness != this.brightness ||
        newPolicy != this.brandFillPolicy;
    final strength = _mutedStrength(newForeground, newMuted, newSurfaces[0]);
    final tokens = rebrand
        ? _brandTokens(
            newBrand,
            newSurfaces,
            newBrightness,
            newPolicy,
            strength,
          )
        : null;
    final newRing = ring ?? tokens?.ring ?? this.ring;
    final newPrimary =
        primary ??
        (foreground != null || surfaces != null
            ? CoilColorRole.solid(
                newForeground,
                newSurfaces[0],
                mutedStrength: strength,
              )
            : this.primary);
    final newBrandFill = brandFill ?? tokens?.fill ?? this.brandFill;
    final newInk = brandInk ?? tokens?.ink ?? this.brandInk;
    final newPressed = pressed ?? this.pressed;
    final restyle =
        rebrand ||
        newStyle != this.selectionStyle ||
        foreground != null ||
        mutedForeground != null ||
        pressed != null ||
        hover != null ||
        primary != null ||
        brandFill != null ||
        brandInk != null;
    final wash = tokens?.wash ?? _brandWash(newBrand, newSurfaces, this);
    return CoilColors(
      brightness: newBrightness,
      surfaces: newSurfaces,
      foreground: newForeground,
      mutedForeground: newMuted,
      border:
          border ??
          (foreground != null
              ? newForeground.withValues(alpha: this.border.a)
              : this.border),
      borderFaint:
          borderFaint ??
          (foreground != null
              ? newForeground.withValues(alpha: this.borderFaint.a)
              : this.borderFaint),
      borderStrong:
          borderStrong ??
          (foreground != null
              ? newForeground.withValues(alpha: this.borderStrong.a)
              : this.borderStrong),
      hover: hover ?? this.hover,
      pressed: newPressed,
      fill: fill ?? this.fill,
      fillStrong: fillStrong ?? this.fillStrong,
      fillStrongHover: fillStrongHover ?? this.fillStrongHover,
      ring: newRing,
      brand: newBrand,
      brandInk: newInk,
      textSelection:
          textSelection ??
          (rebrand ? tokens!.textSelection : this.textSelection),
      mark:
          mark ??
          (restyle || ring != null
              ? _markFor(newStyle, newForeground, newRing, newBrand)
              : this.mark),
      shadowColor: shadowColor ?? this.shadowColor,
      scrim: scrim ?? this.scrim,
      primary: newPrimary,
      secondary: secondary ?? this.secondary,
      brandFill: newBrandFill,
      selection:
          selection ??
          (restyle
              ? _selectionFor(
                  newStyle,
                  foreground: newForeground,
                  mutedForeground: newMuted,
                  hover: hover ?? this.hover,
                  pressed: newPressed,
                  primary: newPrimary,
                  brandFill: newBrandFill,
                  brandInk: newInk,
                  brandWash: wash,
                  brand: newBrand,
                )
              : this.selection),
      accent:
          accent ??
          (rebrand || ring != null
              ? tokens?.accent ?? _accentOf(newRing, strength)
              : this.accent),
      destructive: destructive ?? this.destructive,
      error: error ?? this.error,
      info: info ?? this.info,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      brandFillPolicy: newPolicy,
      selectionStyle: newStyle,
    );
  }

  static CoilColorRole _accentOf(Color ring, double strength) =>
      CoilColorRole.accent(ring, mutedStrength: strength);

  /// The brand wash of [brand] over [surfaces] in [colors]' brightness and
  /// policy.
  static Color _brandWash(
    Color brand,
    List<Color> surfaces,
    CoilColors colors,
  ) => brandAccents(
    brand,
    surfaces,
    colors.brightness,
    colors.brandFillPolicy,
  ).wash;

  /// These colors with [style] marking the current item: [selection] is
  /// derived again by [CoilColors.fromSeed]'s recipe.
  ///
  /// For one subtree, in a nested theme:
  ///
  /// ```dart
  /// CoilTheme.override(
  ///   transform: (t) => t.copyWith(
  ///     colors: t.colors.withSelection(CoilSelection.brand),
  ///   ),
  ///   child: ...,
  /// )
  /// ```
  CoilColors withSelection(CoilSelection style) =>
      copyWith(selectionStyle: style);

  /// The surface at [level] (1–8, clamped): `--surface-N`.
  ///
  /// Popups sit one or two levels above what opened them.
  Color surface(int level) => surfaces[level.clamp(1, 8) - 1];

  /// `--shadow-N`, as box shadows.
  ///
  /// The dark recipe's inset ring and top highlight can't be box shadows;
  /// [insetRing] and [topHighlight] return them to paint inside the shape
  /// (see [CoilSurface]).
  ///
  /// Blur is converted from CSS: a CSS blur of `B` has a Gaussian sigma of
  /// `B / 2`, while a [BoxShadow]'s is `0.57735 × blurRadius + 0.5`.
  List<BoxShadow> shadow(int level) {
    final n = level.clamp(1, 8);
    BoxShadow drop(int i, Color color) => BoxShadow(
      color: color,
      offset: Offset(0, _drop(i)),
      blurRadius: _blurRadius(_drop(i)),
      spreadRadius: -_drop(i) / 2,
    );
    if (brightness == Brightness.light) {
      return [
        BoxShadow(color: shadowColor, spreadRadius: 1),
        for (var i = 1; i < n; i++) drop(i, shadowColor),
      ];
    }
    const dropColor = Color(0x2E000000); // --dm-drop, rgba(0,0,0,0.18)
    return [
      if (n >= 3)
        BoxShadow(
          color: Color.fromRGBO(0, 0, 0, 0.12 + 0.02 * (n - 3)),
          spreadRadius: 1,
        ),
      for (var i = 1; i < n; i++) drop(i, dropColor),
    ];
  }

  /// The [BoxShadow.blurRadius] whose sigma equals that of a CSS blur of
  /// [cssBlur]: `(B / 2 - 0.5) / 0.57735`, never below 0.
  ///
  /// The 1 px drop (sigma 0.5) comes out as a hard edge, since a [BoxShadow]
  /// with no blur radius has no sigma.
  static double _blurRadius(double cssBlur) =>
      math.max(0, (cssBlur / 2 - 0.5) / 0.57735);

  /// The inner hairline of `--shadow-N`, as the side of a shape border:
  /// light draws it outside (in [shadow]) and returns [BorderSide.none],
  /// dark draws an inset white ring.
  BorderSide insetRing(int level) {
    if (brightness == Brightness.light) return BorderSide.none;
    final n = level.clamp(1, 8);
    final alpha = n <= 3 ? 0.02 : (n <= 5 ? 0.04 : 0.06);
    return BorderSide(color: Color.fromRGBO(255, 255, 255, alpha));
  }

  /// The dark recipe's `inset 0 1px 0 0` highlight along the top edge, or
  /// null in light mode and on the page (level 1).
  Color? topHighlight(int level) {
    final n = level.clamp(1, 8);
    if (brightness == Brightness.light || n == 1) return null;
    final alpha = n == 2 ? 0.01 : (n <= 4 ? 0.02 : (n <= 6 ? 0.04 : 0.06));
    return Color.fromRGBO(255, 255, 255, alpha);
  }

  static double _drop(int i) =>
      const [1.0, 3.0, 6.0, 12.0, 24.0, 48.0, 96.0][i - 1];

  /// The brand ink and the brand wash behind it for [brand] over [surfaces]
  /// in [brightness] under [policy], as [CoilColors.fromSeed] derives them
  /// ([CoilColors.brandInk], and the wash of [CoilSelection.brand]).
  ///
  /// [CoilBrandFill.exact] keeps the brand as it is: the ink is [brand] and
  /// the wash is [brand] at 14 % (22 % in dark). [CoilBrandFill.accessible]
  /// lifts a deep brand's dark wash to Oklch lightness 0.5 and leans a
  /// yellow's toward amber, and moves the ink in Oklch lightness until it
  /// reaches 4.5 : 1 on the wash over every surface a control sits on
  /// (levels 1 to 5: a selected tab on the page, a card, a popover, a sheet,
  /// or a dialog) and on each bare surface.
  static ({Color ink, Color wash}) brandAccents(
    Color brand,
    List<Color> surfaces,
    Brightness brightness,
    CoilBrandFill policy,
  ) {
    final dark = brightness == Brightness.dark;
    final alpha = dark ? 0.22 : 0.14;
    if (policy == CoilBrandFill.exact) {
      return (ink: brand, wash: brand.withValues(alpha: alpha));
    }
    final (:l, :c, :h) = CoilColorMix.toOklch(brand);
    // Over a dark page a thin brand reads as a dark shade of it: lift a
    // deep one and lean a yellow warm, as a shade would.
    final washBase = dark
        ? CoilColorMix.oklch(
            math.max(l, 0.5),
            c,
            CoilColorMix.warmShadeHue(h, 0.3),
          )
        : brand;
    final wash = washBase.withValues(alpha: alpha);
    final grounds = [
      for (final surface in surfaces.take(_controlLevels)) ...[
        surface,
        Color.alphaBlend(wash, surface),
      ],
    ];
    final ink = _toContrast(
      brand,
      grounds,
      4.5,
      lighter: dark,
      hueAt: (lightness) => CoilColorMix.warmShadeHue(h, l - lightness),
    );
    return (ink: ink, wash: wash);
  }

  /// Below this Oklch chroma a brand reads as grey: graphite (zinc, about
  /// 0.014), stone (0.010), and Tailwind's gray (0.027) are under it; slate
  /// (0.046) and muted navies and teals are over it.
  ///
  /// See [brandIsChromatic].
  static const brandChromaFloor = 0.03;

  /// Whether [brand] has enough color to mark a selection: its Oklch chroma
  /// is at least [brandChromaFloor].
  ///
  /// A grey brand (graphite) can't, so [CoilSelection.brand] falls back to
  /// the neutral selection for it; the brand button, the switch, and the focus
  /// ring still use it.
  bool get brandIsChromatic =>
      CoilColorMix.toOklch(brand).c >= brandChromaFloor;

  /// The surface levels brand ink and marks must show on: the page (1) to
  /// a dialog (5).
  ///
  /// Levels 6 to 8 are rare stacking (a popover in a dialog), and holding them
  /// would wash the ink out on every page.
  static const _controlLevels = 5;

  /// [CoilColors.ring] for [brand] over [surfaces] in [brightness] under
  /// [policy], as [CoilColors.fromSeed] derives it.
  ///
  /// [CoilBrandFill.accessible] moves a brand that doesn't reach 3 : 1
  /// against levels 1 to 5 in Oklch lightness, chroma kept, until it does:
  /// darker in light (a yellow toward amber, not olive), lighter in dark.
  /// A brand that already shows is [brand]; so is [CoilBrandFill.exact].
  static Color brandMarkFor(
    Color brand,
    List<Color> surfaces,
    Brightness brightness,
    CoilBrandFill policy,
  ) {
    if (policy == CoilBrandFill.exact) return brand;
    final (:l, c: _, :h) = CoilColorMix.toOklch(brand);
    return _toContrast(
      brand,
      surfaces.take(_controlLevels).toList(),
      3,
      lighter: brightness == Brightness.dark,
      hueAt: (lightness) => CoilColorMix.warmShadeHue(h, l - lightness),
    );
  }

  /// [color] if it reaches [ratio] against every one of [grounds];
  /// otherwise the color closest to it, at its chroma and [hueAt] its
  /// lightness, made [lighter] (or darker) in Oklch until it does.
  static Color _toContrast(
    Color color,
    List<Color> grounds,
    double ratio, {
    required bool lighter,
    required double Function(double lightness) hueAt,
  }) {
    // A hair over [ratio], so the result still passes in 8 bits.
    bool passes(Color candidate) => grounds.every(
      (ground) => CoilColorMix.contrastRatio(candidate, ground) >= ratio + 0.05,
    );
    if (passes(color)) return color;
    final (:l, :c, h: _) = CoilColorMix.toOklch(color);
    Color at(double lightness) =>
        CoilColorMix.oklch(lightness, c, hueAt(lightness), alpha: color.a);
    var fails = l;
    var ok = lighter ? 1.0 : 0.0;
    for (var i = 0; i < 24; i++) {
      final mid = (fails + ok) / 2;
      if (passes(at(mid))) {
        ok = mid;
      } else {
        fails = mid;
      }
    }
    return at(ok);
  }

  /// These colors resolved for high contrast ([MediaQuery.highContrastOf]):
  /// borders at foreground 40 %, the strong border at 70 %, and a stronger
  /// off-state track ([fillStrong] and [fillStrongHover] pushed toward the
  /// foreground).
  ///
  /// The theme's high contrast also strengthens the focus ring.
  ///
  /// [brandFill], [brandInk], [ring], [mark], [accent], [textSelection],
  /// and [selection] take the [CoilBrandFill.accessible] values, whatever
  /// the theme chose, and [brandFillPolicy] says so; [brand] itself is kept.
  CoilColors highContrast() {
    final strength = _mutedStrength(foreground, mutedForeground, background);
    final tokens = _brandTokens(
      brand,
      surfaces,
      brightness,
      CoilBrandFill.accessible,
      strength,
    );
    return copyWith(
      fillStrong: CoilColorMix.oklab(fillStrong, foreground, 0.7),
      fillStrongHover: CoilColorMix.oklab(fillStrongHover, foreground, 0.7),
      border: foreground.withValues(alpha: 0.4),
      borderFaint: foreground.withValues(alpha: 0.24),
      borderStrong: foreground.withValues(alpha: 0.7),
      brandFill: tokens.fill,
      brandInk: tokens.ink,
      ring: tokens.ring,
      mark: _markFor(selectionStyle, foreground, tokens.ring, brand),
      accent: tokens.accent,
      textSelection: tokens.textSelection,
      brandFillPolicy: CoilBrandFill.accessible,
      selection: _selectionFor(
        selectionStyle,
        foreground: foreground,
        mutedForeground: mutedForeground,
        hover: hover,
        pressed: pressed,
        primary: primary,
        brandFill: tokens.fill,
        brandInk: tokens.ink,
        brandWash: tokens.wash,
        brand: brand,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CoilColors &&
      other.brightness == brightness &&
      listEquals(other.surfaces, surfaces) &&
      other.foreground == foreground &&
      other.mutedForeground == mutedForeground &&
      other.border == border &&
      other.borderFaint == borderFaint &&
      other.borderStrong == borderStrong &&
      other.hover == hover &&
      other.pressed == pressed &&
      other.fill == fill &&
      other.fillStrong == fillStrong &&
      other.fillStrongHover == fillStrongHover &&
      other.ring == ring &&
      other.brand == brand &&
      other.brandInk == brandInk &&
      other.textSelection == textSelection &&
      other.mark == mark &&
      other.shadowColor == shadowColor &&
      other.scrim == scrim &&
      other.primary == primary &&
      other.secondary == secondary &&
      other.brandFill == brandFill &&
      other.selection == selection &&
      other.accent == accent &&
      other.destructive == destructive &&
      other.error == error &&
      other.info == info &&
      other.success == success &&
      other.warning == warning &&
      other.brandFillPolicy == brandFillPolicy &&
      other.selectionStyle == selectionStyle;

  @override
  int get hashCode => Object.hashAll([
    brightness,
    ...surfaces,
    foreground,
    mutedForeground,
    border,
    borderFaint,
    borderStrong,
    hover,
    pressed,
    fill,
    fillStrong,
    fillStrongHover,
    ring,
    brand,
    brandInk,
    textSelection,
    mark,
    shadowColor,
    scrim,
    primary,
    secondary,
    brandFill,
    selection,
    accent,
    destructive,
    error,
    info,
    success,
    warning,
    brandFillPolicy,
    selectionStyle,
  ]);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(EnumProperty('brightness', brightness))
      ..add(ColorProperty('foreground', foreground))
      ..add(ColorProperty('background', background))
      ..add(ColorProperty('border', border))
      ..add(ColorProperty('brand', brand))
      ..add(ColorProperty('brandInk', brandInk))
      ..add(ColorProperty('ring', ring))
      ..add(DiagnosticsProperty<CoilColorRole>('primary', primary))
      ..add(DiagnosticsProperty<CoilColorRole>('selection', selection))
      ..add(DiagnosticsProperty<CoilColorRole>('accent', accent))
      ..add(DiagnosticsProperty<CoilColorRole>('brandFill', brandFill))
      ..add(
        EnumProperty(
          'brandFillPolicy',
          brandFillPolicy,
          defaultValue: CoilBrandFill.accessible,
        ),
      )
      ..add(
        EnumProperty(
          'selectionStyle',
          selectionStyle,
          defaultValue: CoilSelection.neutral,
        ),
      );
  }
}
