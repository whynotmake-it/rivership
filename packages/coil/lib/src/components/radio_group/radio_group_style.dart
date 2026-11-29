/// @docImport 'package:coil/radio_group.dart';
library;

import 'package:coil/foundation.dart';
import 'package:coil/src/components/radio_group/radio_group.dart'
    show CoilRadioGroupTrack;
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// Overrides for how a [CoilRadioGroup] looks.
///
/// Unset fields come from [CoilRadioGroupStyle.fallback], derived from the
/// theme's tokens. Set a style app-wide or for a subtree with
/// [CoilThemeData.withComponentStyle], or per instance with `style:`.
///
/// [label] is resolved with [WidgetState.selected], [WidgetState.hovered]
/// and [WidgetState.focused]. [border] is resolved with
/// [WidgetState.hovered] and [WidgetState.selected].
class CoilRadioGroupStyle extends CoilComponentStyle<CoilRadioGroupStyle> {
  /// Creates a style.
  const CoilRadioGroupStyle({
    this.selection,
    this.highlight,
    this.label,
    this.textStyle,
    this.radius,
    this.border,
    this.borderWidth,
    this.size,
    this.dot,
    this.dotRatio,
    this.dotScale,
    this.motions,
    this.plasticity,
  });

  /// The defaults from the theme's tokens.
  factory CoilRadioGroupStyle.fallback(
    CoilThemeData theme,
    CoilMetrics metrics,
  ) {
    final c = theme.colors;
    return CoilRadioGroupStyle(
      plasticity: theme.plasticity,
      selection: c.selection.fill,
      highlight: c.hover,
      // Touch rows rest at full strength: "the pointer is here" means nothing
      // to a finger.
      label: metrics.tier == CoilTier.touch
          ? WidgetStateProperty<Color?>.fromMap({
              WidgetState.selected: c.selection.on,
              WidgetState.any: c.foreground,
            })
          : WidgetStateProperty<Color?>.fromMap({
              WidgetState.selected: c.selection.on,
              WidgetState.hovered | WidgetState.focused: c.foreground,
              WidgetState.any: c.mutedForeground,
            }),
      textStyle: theme.typography.resolve(metrics.tier, metrics.size).body,
      radius: theme.shape.radii(metrics.tier).item,
      border: WidgetStateProperty<Color?>.fromMap({
        WidgetState.hovered: c.borderStrong,
        WidgetState.selected: c.border.withValues(alpha: 0),
        WidgetState.any: c.border,
      }),
      borderWidth: 1.5,
      size: metrics.checkboxSize,
      dot: c.accent.fill,
      dotRatio: 0.5,
      dotScale: 0.3,
    );
  }

  /// The fill behind the selected row.
  final Color? selection;

  /// The gliding hover highlight.
  final Color? highlight;

  /// The label color.
  final WidgetStateProperty<Color?>? label;

  /// The label style (color from [label]).
  final TextStyle? textStyle;

  /// The corner radius of the selected fill and the highlight.
  final double? radius;

  /// The circle's outline color.
  final WidgetStateProperty<Color?>? border;

  /// The circle's outline width.
  final double? borderWidth;

  /// The circle's diameter before text scaling.
  final double? size;

  /// The selected dot's color.
  final Color? dot;

  /// The dot's diameter as a fraction of the circle's.
  final double? dotRatio;

  /// The scale the dot grows from when it appears.
  final double? dotScale;

  /// Springs for the radios' animated parts, keyed by [CoilRadioGroupTrack]s:
  /// `{CoilRadioGroupTrack.dot: const Motion.bouncySpring()}`.
  ///
  /// A group's or radio's own `motions:` win over these; these win over the
  /// motion tokens. [merge] combines the maps key by key.
  final Map<CoilRadioGroupTrack<Object>, Motion>? motions;

  /// How lit this component is.
  ///
  /// Defaults to the theme's [CoilThemeData.plasticity]; set it here to light
  /// (or flatten) one component type or instance.
  final CoilPlasticity? plasticity;

  @override
  CoilRadioGroupStyle merge(CoilRadioGroupStyle? other) => other == null
      ? this
      : CoilRadioGroupStyle(
          plasticity: other.plasticity ?? plasticity,
          selection: other.selection ?? selection,
          highlight: other.highlight ?? highlight,
          label: CoilComponentStyle.mergeStates(label, other.label),
          textStyle: textStyle?.merge(other.textStyle) ?? other.textStyle,
          radius: other.radius ?? radius,
          border: CoilComponentStyle.mergeStates(border, other.border),
          borderWidth: other.borderWidth ?? borderWidth,
          size: other.size ?? size,
          dot: other.dot ?? dot,
          dotRatio: other.dotRatio ?? dotRatio,
          dotScale: other.dotScale ?? dotScale,
          motions: other.motions == null
              ? motions
              : {...?motions, ...?other.motions},
        );

  @override
  List<Object?> get props => [
    selection,
    highlight,
    label,
    textStyle,
    radius,
    border,
    borderWidth,
    size,
    dot,
    dotRatio,
    dotScale,
    motions,
    plasticity,
  ];
}
