/// @docImport 'package:coil/select.dart';
library;

import 'package:coil/foundation.dart';
import 'package:flutter/widgets.dart';

/// Overrides for how a [CoilSelect] looks.
///
/// Unset fields come from [CoilSelectStyle.fallback], derived from the theme's
/// tokens. Set a style app-wide or for a subtree with
/// [CoilThemeData.withComponentStyle], or per instance with `style:`.
///
/// Trigger colors are resolved with [WidgetState.hovered],
/// [WidgetState.pressed], [WidgetState.selected] (open) and
/// [WidgetState.error] (invalid).
class CoilSelectStyle extends CoilComponentStyle<CoilSelectStyle> {
  /// Creates a style.
  const CoilSelectStyle({
    this.triggerFill,
    this.triggerBorder,
    this.indicator,
    this.textStyle,
    this.placeholder,
    this.radius,
    this.surface,
    this.selectedFill,
    this.highlight,
    this.rowLabel,
    this.plasticity,
  });

  /// The defaults from the theme's tokens.
  factory CoilSelectStyle.fallback(
    CoilThemeData theme,
    CoilMetrics metrics, {
    bool invalid = false,
  }) {
    final c = theme.colors;
    return CoilSelectStyle(
      plasticity: theme.plasticity,
      triggerFill: WidgetStateProperty<Color?>.fromMap({
        WidgetState.pressed: c.pressed,
        WidgetState.selected: c.hover.withValues(alpha: 0),
        WidgetState.hovered: c.hover,
        WidgetState.any: c.hover.withValues(alpha: 0),
      }),
      triggerBorder: invalid ? c.error.onMuted : c.border,
      indicator: WidgetStateProperty<Color?>.fromMap({
        WidgetState.selected: c.mutedForeground,
        WidgetState.hovered: c.foreground,
        WidgetState.any: c.mutedForeground,
      }),
      textStyle: theme.typography
          .resolve(metrics.tier, metrics.size)
          .body
          .copyWith(color: c.foreground),
      placeholder: c.mutedForeground,
      radius: theme.shape.radii(metrics.tier).item,
      selectedFill: c.selection.fill,
      highlight: c.hover,
      rowLabel: WidgetStateProperty<Color?>.fromMap({
        WidgetState.selected: c.selection.on,
        WidgetState.hovered | WidgetState.focused: c.foreground,
        WidgetState.any: c.mutedForeground,
      }),
    );
  }

  /// The trigger's background.
  final WidgetStateProperty<Color?>? triggerFill;

  /// The trigger's hairline. An explicit color also overrides the default
  /// error border.
  final Color? triggerBorder;

  /// The chevron and leading icon color.
  final WidgetStateProperty<Color?>? indicator;

  /// The trigger and row text style.
  final TextStyle? textStyle;

  /// The placeholder color.
  final Color? placeholder;

  /// The trigger and row corner radius; popups add their inset.
  final double? radius;

  /// The popover's fill.
  ///
  /// Null follows the surface level the popover opens on.
  final Color? surface;

  /// The fill behind the picked row (and merged blocks).
  final Color? selectedFill;

  /// The gliding highlight behind the active row.
  final Color? highlight;

  /// Row label color, resolved with [WidgetState.selected] (picked),
  /// [WidgetState.hovered] (the active row) and [WidgetState.focused]
  /// (rows at full emphasis on touch).
  final WidgetStateProperty<Color?>? rowLabel;

  /// How lit this component is.
  ///
  /// Defaults to the theme's [CoilThemeData.plasticity]; set it here to light
  /// (or flatten) one component type or instance.
  final CoilPlasticity? plasticity;

  @override
  CoilSelectStyle merge(CoilSelectStyle? other) => other == null
      ? this
      : CoilSelectStyle(
          plasticity: other.plasticity ?? plasticity,
          triggerFill: CoilComponentStyle.mergeStates(
            triggerFill,
            other.triggerFill,
          ),
          triggerBorder: other.triggerBorder ?? triggerBorder,
          indicator: CoilComponentStyle.mergeStates(indicator, other.indicator),
          textStyle: textStyle?.merge(other.textStyle) ?? other.textStyle,
          placeholder: other.placeholder ?? placeholder,
          radius: other.radius ?? radius,
          surface: other.surface ?? surface,
          selectedFill: other.selectedFill ?? selectedFill,
          highlight: other.highlight ?? highlight,
          rowLabel: CoilComponentStyle.mergeStates(rowLabel, other.rowLabel),
        );

  @override
  List<Object?> get props => [
    triggerFill,
    triggerBorder,
    indicator,
    textStyle,
    placeholder,
    radius,
    surface,
    selectedFill,
    highlight,
    rowLabel,
    plasticity,
  ];
}
