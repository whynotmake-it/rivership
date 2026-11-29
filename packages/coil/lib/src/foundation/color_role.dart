/// @docImport 'package:coil/src/foundation/colors.dart';
library;

import 'package:coil/src/foundation/color_mix.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The five colors of one kind of painted surface: its fill at rest, under
/// the pointer, and pressed, and the content that sits on it.
///
/// A role is a token like any other: [CoilColors.primary], `secondary`,
/// `brandFill`, `selection`, `accent`, and the status roles are all roles,
/// and a component reads them without any color math of its own. Override one
/// role to restyle every surface that uses it:
///
/// ```dart
/// CoilTheme.override(
///   transform: (t) => t.copyWith(
///     colors: t.colors.copyWith(
///       selection: CoilColorRole.solid(myPlum, Colors.white),
///     ),
///   ),
///   child: ...,
/// )
/// ```
///
/// The factories do the color math once, here, so a theme (or a user) never
/// has to: [CoilColorRole.solid] for an opaque fill, [CoilColorRole.wash] for
/// a translucent one, [CoilColorRole.accessible] for an opaque fill moved
/// until its content passes a contrast.
@immutable
class CoilColorRole with Diagnosticable {
  /// Creates a role from its five colors.
  const CoilColorRole({
    required this.fill,
    required this.hover,
    required this.pressed,
    required this.on,
    required this.onMuted,
  });

  /// An opaque [fill] under [on]: the hover is [fill] mixed 10 % toward
  /// [on] in Oklab, the pressed fill 20 %, and [onMuted] is [on] blended
  /// over [fill] to [mutedStrength] (an opaque color).
  ///
  /// The primary button is `solid(foreground, background)`: a hovered one is
  /// 90 % foreground into the background, a pressed one 80 %.
  ///
  /// [mutedStrength] is how much of [on] [onMuted] keeps. The default,
  /// 0.6, is about what [CoilColors.mutedForeground] keeps of
  /// [CoilColors.foreground] against the page.
  factory CoilColorRole.solid(
    Color fill,
    Color on, {
    double mutedStrength = 0.6,
  }) => CoilColorRole(
    fill: fill,
    hover: CoilColorMix.oklab(fill, on, 0.9),
    pressed: CoilColorMix.oklab(fill, on, 0.8),
    on: on,
    onMuted: _opaqueMuted(on, fill, mutedStrength),
  );

  /// A translucent fill: [base] at [fillAlpha], at [hoverAlpha] under the
  /// pointer, and at [pressedAlpha] pressed, with [on] as content and
  /// [onMuted] its [mutedAlpha] version.
  ///
  /// The status roles and the destructive button are washes of their hue.
  factory CoilColorRole.wash(
    Color base,
    Color on, {
    double fillAlpha = 0.08,
    double? hoverAlpha,
    double? pressedAlpha,
    double mutedAlpha = 0.5,
  }) {
    Color at(double alpha) => base.withValues(alpha: base.a * alpha);
    return CoilColorRole(
      fill: at(fillAlpha),
      hover: at(hoverAlpha ?? fillAlpha * 1.5),
      pressed: at(pressedAlpha ?? fillAlpha * 2),
      on: on,
      onMuted: on.withValues(alpha: on.a * mutedAlpha),
    );
  }

  /// An opaque [fill] under an [on] label that stays legible: [fill] is
  /// moved in Oklch lightness (hue and chroma kept) until [on] reaches
  /// [contrast] at the hover and the pressed tone too, which are [fill]
  /// [stateShift] lighter and darker.
  ///
  /// [on] defaults to white or near-black, whichever reads better on [fill]
  /// by APCA. A [fill] that already passes is kept. With [contrast] null
  /// nothing moves: [fill] is used as given. [minLightness] first lifts a
  /// fill darker than it (Oklch lightness 0 to 1), for a deep brand that
  /// would sink into a dark page.
  ///
  /// The brand button is this role over the brand.
  factory CoilColorRole.accessible(
    Color fill, {
    Color? on,
    double? contrast = 4.5,
    double stateShift = 0.03,
    double minLightness = 0,
    double mutedStrength = 0.6,
  }) {
    const white = Color(0xFFFFFFFF);
    const ink = Color(0xFF171717);
    Color labelFor(Color color) =>
        CoilColorMix.apcaContrast(ink, color).abs() >=
            CoilColorMix.apcaContrast(white, color).abs()
        ? ink
        : white;
    var (:l, :c, :h) = CoilColorMix.toOklch(fill);
    if (l < minLightness) l = minLightness;
    Color at(double lightness) =>
        CoilColorMix.oklch(lightness, c, h, alpha: fill.a);
    final start = l == CoilColorMix.toOklch(fill).l ? fill : at(l);
    final label = on ?? labelFor(start);
    var tone = start;
    if (contrast != null) {
      // A hair over the floor, so the fill still passes once stored in 8
      // bits.
      bool passes(double lightness) =>
          [
            lightness - stateShift,
            lightness + stateShift,
          ].every(
            (shifted) =>
                CoilColorMix.contrastRatio(label, at(shifted)) >=
                contrast + 0.05,
          );
      if (!passes(l)) {
        // The tone closest to the fill that passes: darker under a light
        // label, lighter under a dark one.
        final lightLabel =
            CoilColorMix.contrastRatio(label, white) <
            CoilColorMix.contrastRatio(label, const Color(0xFF000000));
        var fails = l;
        var ok = lightLabel ? 0.0 : 1.0;
        for (var i = 0; i < 24; i++) {
          final mid = (fails + ok) / 2;
          if (passes(mid)) {
            ok = mid;
          } else {
            fails = mid;
          }
        }
        l = ok;
        tone = at(ok);
      }
    }
    // The states shift the fill as stored, in 8 bits.
    final stored = CoilColorMix.toOklch(tone);
    Color shifted(double by) =>
        CoilColorMix.oklch(stored.l + by, stored.c, stored.h, alpha: fill.a);
    return CoilColorRole(
      fill: tone,
      hover: shifted(stateShift),
      pressed: shifted(-stateShift),
      on: label,
      onMuted: _opaqueMuted(label, tone, mutedStrength),
    );
  }

  /// A mark that carries a label: the checked-control color. [fill] is the
  /// mark itself, the hover and pressed tones are it mixed 8 % and 15 %
  /// toward black in Oklab, and [on] is white or near-black, whichever reads
  /// better on it by APCA.
  factory CoilColorRole.accent(Color fill, {double mutedStrength = 0.6}) {
    const white = Color(0xFFFFFFFF);
    const ink = Color(0xFF171717);
    final label =
        CoilColorMix.apcaContrast(ink, fill).abs() >=
            CoilColorMix.apcaContrast(white, fill).abs()
        ? ink
        : white;
    const black = Color(0xFF000000);
    return CoilColorRole(
      fill: fill,
      hover: CoilColorMix.oklab(fill, black, 0.92),
      pressed: CoilColorMix.oklab(fill, black, 0.85),
      on: label,
      onMuted: _opaqueMuted(label, fill, mutedStrength),
    );
  }

  static Color _opaqueMuted(Color on, Color fill, double strength) {
    final opaque = Color.alphaBlend(on.withValues(alpha: strength), fill);
    return opaque.withValues(alpha: 1);
  }

  /// The resting fill.
  final Color fill;

  /// The fill under the pointer.
  final Color hover;

  /// The fill when pressed, or when held selected.
  final Color pressed;

  /// The label and glyph color on the fill.
  final Color on;

  /// Secondary content on the fill: chevrons, trailing text, captions.
  final Color onMuted;

  /// Returns a copy with the given colors replaced.
  CoilColorRole copyWith({
    Color? fill,
    Color? hover,
    Color? pressed,
    Color? on,
    Color? onMuted,
  }) => CoilColorRole(
    fill: fill ?? this.fill,
    hover: hover ?? this.hover,
    pressed: pressed ?? this.pressed,
    on: on ?? this.on,
    onMuted: onMuted ?? this.onMuted,
  );

  /// Linearly interpolates two roles.
  // A static lerp, like Color.lerp and TextStyle.lerp.
  // ignore: prefer_constructors_over_static_methods
  static CoilColorRole lerp(CoilColorRole a, CoilColorRole b, double t) =>
      CoilColorRole(
        fill: Color.lerp(a.fill, b.fill, t)!,
        hover: Color.lerp(a.hover, b.hover, t)!,
        pressed: Color.lerp(a.pressed, b.pressed, t)!,
        on: Color.lerp(a.on, b.on, t)!,
        onMuted: Color.lerp(a.onMuted, b.onMuted, t)!,
      );

  @override
  bool operator ==(Object other) =>
      other is CoilColorRole &&
      other.fill == fill &&
      other.hover == hover &&
      other.pressed == pressed &&
      other.on == on &&
      other.onMuted == onMuted;

  @override
  int get hashCode => Object.hash(fill, hover, pressed, on, onMuted);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ColorProperty('fill', fill))
      ..add(ColorProperty('hover', hover))
      ..add(ColorProperty('pressed', pressed))
      ..add(ColorProperty('on', on))
      ..add(ColorProperty('onMuted', onMuted));
  }
}
