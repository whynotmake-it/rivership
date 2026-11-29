/// @docImport 'package:coil/button.dart';
library;

import 'package:coil/foundation.dart';
import 'package:coil/src/components/button/button.dart' show CoilButtonTrack;
import 'package:coil/src/components/button/button_variant.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// Overrides for how a [CoilButton] looks.
///
/// Every field is optional; unset fields come from [CoilButtonStyle.fallback],
/// derived from the theme's tokens. Set one app-wide or for a subtree with
/// [CoilThemeData.withComponentStyle], or per button with `style:`.
///
/// Colors are [WidgetStateProperty]s resolved with the button's states:
/// [WidgetState.hovered] (hover-capable pointers only), [WidgetState.pressed],
/// [WidgetState.selected] (held open) and [WidgetState.disabled].
class CoilButtonStyle extends CoilComponentStyle<CoilButtonStyle> {
  /// Creates a button style.
  const CoilButtonStyle({
    this.fill,
    this.foreground,
    this.border,
    this.radius,
    this.textStyle,
    this.iconSize,
    this.minHeight,
    this.motions,
    this.plasticity,
  });

  /// The defaults for [variant] from [theme]'s tokens at [metrics].
  factory CoilButtonStyle.fallback(
    CoilThemeData theme,
    CoilMetrics metrics,
    CoilButtonVariant variant,
  ) {
    final c = theme.colors;
    final clear = c.hover.withValues(alpha: 0);
    final held = WidgetState.selected | WidgetState.pressed;
    // A role's fill at rest, under the pointer, and held.
    WidgetStateProperty<Color?> fills(CoilColorRole role) =>
        WidgetStateProperty<Color?>.fromMap({
          held: role.pressed,
          WidgetState.hovered: role.hover,
          WidgetState.any: role.fill,
        });
    final (fill, foreground) = switch (variant) {
      CoilButtonVariant.primary => (
        fills(c.primary),
        WidgetStatePropertyAll<Color?>(c.primary.on),
      ),
      CoilButtonVariant.brand => (
        fills(c.brandFill),
        WidgetStatePropertyAll<Color?>(c.brandFill.on),
      ),
      CoilButtonVariant.secondary => (
        fills(c.secondary),
        WidgetStatePropertyAll<Color?>(c.secondary.on),
      ),
      CoilButtonVariant.tertiary => (
        WidgetStateProperty<Color?>.fromMap({
          held: c.pressed,
          WidgetState.hovered: c.hover,
          WidgetState.any: clear,
        }),
        WidgetStatePropertyAll<Color?>(c.foreground),
      ),
      CoilButtonVariant.ghost => (
        WidgetStateProperty<Color?>.fromMap({
          held: c.pressed,
          WidgetState.hovered: c.hover,
          WidgetState.any: clear,
        }),
        WidgetStateProperty<Color?>.fromMap({
          held | WidgetState.hovered: c.foreground,
          WidgetState.any: c.mutedForeground,
        }),
      ),
      CoilButtonVariant.destructive => (
        WidgetStateProperty<Color?>.fromMap({
          // Held selected looks as hovered; a press shows the rest wash.
          WidgetState.selected: c.destructive.hover,
          WidgetState.pressed: c.destructive.pressed,
          WidgetState.hovered: c.destructive.hover,
          WidgetState.any: c.destructive.fill,
        }),
        WidgetStatePropertyAll<Color?>(c.destructive.on),
      ),
    };
    return CoilButtonStyle(
      plasticity: theme.plasticity,
      fill: fill,
      foreground: foreground,
      border: variant == CoilButtonVariant.tertiary
          ? c.border
          : const Color(0x00000000),
      radius: theme.shape.radii(metrics.tier).item,
      textStyle: theme.typography.resolve(metrics.tier, metrics.size).body,
      iconSize: metrics.iconSize,
      minHeight: metrics.controlHeight,
    );
  }

  /// The surface color.
  final WidgetStateProperty<Color?>? fill;

  /// The label and icon color.
  final WidgetStateProperty<Color?>? foreground;

  /// The 1 px hairline; fully transparent draws none.
  final Color? border;

  /// The corner radius of the superellipse.
  final double? radius;

  /// The label style (its color comes from [foreground]).
  final TextStyle? textStyle;

  /// The icon slot size, before text scaling.
  final double? iconSize;

  /// The minimum height (the button grows with text).
  final double? minHeight;

  /// Springs for the button's animated parts, keyed by [CoilButtonTrack]s:
  /// `{CoilButtonTrack.collapse: const Motion.bouncySpring()}`.
  ///
  /// A button's own `motions:` win over these; these win over the motion
  /// tokens. [merge] combines the maps key by key.
  final Map<CoilButtonTrack<Object>, Motion>? motions;

  /// How lit this component is.
  ///
  /// Defaults to the theme's [CoilThemeData.plasticity]; set it here to light
  /// (or flatten) one component type or instance.
  final CoilPlasticity? plasticity;

  @override
  CoilButtonStyle merge(CoilButtonStyle? other) => other == null
      ? this
      : CoilButtonStyle(
          plasticity: other.plasticity ?? plasticity,
          fill: CoilComponentStyle.mergeStates(fill, other.fill),
          foreground: CoilComponentStyle.mergeStates(
            foreground,
            other.foreground,
          ),
          border: other.border ?? border,
          radius: other.radius ?? radius,
          textStyle: textStyle?.merge(other.textStyle) ?? other.textStyle,
          iconSize: other.iconSize ?? iconSize,
          minHeight: other.minHeight ?? minHeight,
          motions: other.motions == null
              ? motions
              : {...?motions, ...?other.motions},
        );

  @override
  List<Object?> get props => [
    fill,
    foreground,
    border,
    radius,
    textStyle,
    iconSize,
    minHeight,
    motions,
    plasticity,
  ];
}
