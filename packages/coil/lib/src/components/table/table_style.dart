/// @docImport 'package:coil/table.dart';
library;

import 'package:coil/foundation.dart';
import 'package:coil/src/components/table/table_column.dart'
    show CoilTableTrack;
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// Overrides for how a [CoilTable] looks.
///
/// Unset fields come from [CoilTableStyle.fallback], derived from the theme's
/// tokens. Set a style app-wide or for a subtree with
/// [CoilThemeData.withComponentStyle], or per instance with `style:`.
///
/// By default, pointer rows rest muted and turn foreground when lit or
/// selected; touch rows and high contrast rest at foreground. A hovering
/// pointer's [highlight] glides between rows, a finger pressing a row fills
/// it with [pressedFill] until it lifts, and selected rows merge into one
/// [selection] block.
///
/// [cellLabel] is resolved with [WidgetState.hovered] (the row is lit) and
/// [WidgetState.selected]. [headerLabel] and [headerFill] are resolved with
/// [WidgetState.hovered] and [WidgetState.pressed].
class CoilTableStyle extends CoilComponentStyle<CoilTableStyle> {
  /// Creates a style.
  const CoilTableStyle({
    this.headerStyle,
    this.headerLabel,
    this.headerFill,
    this.cellStyle,
    this.cellLabel,
    this.rule,
    this.highlight,
    this.selection,
    this.pressedFill,
    this.radius,
    this.headerIconSize,
    this.sortIndicatorGap,
    this.ringInset,
    this.motions,
  });

  /// The defaults from the theme's tokens.
  ///
  /// Pointer rows rest muted and turn foreground when lit or selected; touch
  /// rows and [highContrast] ones rest at foreground.
  factory CoilTableStyle.fallback(
    CoilThemeData theme,
    CoilMetrics metrics, {
    bool highContrast = false,
  }) {
    final c = theme.colors;
    final touch = metrics.tier == CoilTier.touch;
    final rest = touch || highContrast ? c.foreground : c.mutedForeground;
    final text = theme.typography.resolve(metrics.tier, metrics.size);
    return CoilTableStyle(
      headerStyle: text.caption.copyWith(fontWeight: text.emphasis).tabular,
      headerLabel: WidgetStateProperty.fromMap({
        WidgetState.hovered | WidgetState.pressed: c.foreground,
        WidgetState.any: touch ? c.foreground : c.mutedForeground,
      }),
      headerFill: WidgetStateProperty.fromMap({
        WidgetState.pressed: c.pressed,
        WidgetState.hovered: c.hover,
        WidgetState.any: c.hover.withValues(alpha: 0),
      }),
      cellStyle: text.body.tabular,
      cellLabel: WidgetStateProperty.fromMap({
        WidgetState.selected: c.selection.on,
        WidgetState.hovered: c.foreground,
        WidgetState.any: rest,
      }),
      rule: c.border,
      highlight: c.hover,
      selection: c.selection.fill,
      pressedFill: c.pressed,
      radius: theme.shape.radii(metrics.tier).item,
      headerIconSize: text.caption.lineHeight,
      sortIndicatorGap: 4,
      ringInset: 1,
    );
  }

  /// The header text style (color from [headerLabel]).
  final TextStyle? headerStyle;

  /// The header label color.
  final WidgetStateProperty<Color?>? headerLabel;

  /// The fill behind a sortable header cell.
  final WidgetStateProperty<Color?>? headerFill;

  /// The body text style (color from [cellLabel]).
  final TextStyle? cellStyle;

  /// The body label color.
  final WidgetStateProperty<Color?>? cellLabel;

  /// The hairline under each row.
  final Color? rule;

  /// The row highlight that glides under a hovering pointer.
  final Color? highlight;

  /// The merged block behind selected rows.
  final Color? selection;

  /// The fill under a finger pressing a row.
  final Color? pressedFill;

  /// The corner radius of the highlight, selection and fills.
  final double? radius;

  /// The size of icons in the header, the sort indicator included.
  ///
  /// It scales with text.
  final double? headerIconSize;

  /// The gap between a header label and its sort indicator.
  final double? sortIndicatorGap;

  /// How far the focus rings sit inside the row or header cell, so the
  /// table's clip doesn't cut them.
  final double? ringInset;

  /// Springs for the table's animated parts, keyed by [CoilTableTrack]s:
  /// `{CoilTableTrack.highlight: const Motion.smoothSpring()}`.
  ///
  /// A table's own `motions:` win over these; these win over the motion tokens.
  /// [merge] combines the maps key by key.
  final Map<CoilTableTrack<Object>, Motion>? motions;

  @override
  CoilTableStyle merge(CoilTableStyle? other) => other == null
      ? this
      : CoilTableStyle(
          headerStyle:
              headerStyle?.merge(other.headerStyle) ?? other.headerStyle,
          headerLabel: CoilComponentStyle.mergeStates(
            headerLabel,
            other.headerLabel,
          ),
          headerFill: CoilComponentStyle.mergeStates(
            headerFill,
            other.headerFill,
          ),
          cellStyle: cellStyle?.merge(other.cellStyle) ?? other.cellStyle,
          cellLabel: CoilComponentStyle.mergeStates(cellLabel, other.cellLabel),
          rule: other.rule ?? rule,
          highlight: other.highlight ?? highlight,
          selection: other.selection ?? selection,
          pressedFill: other.pressedFill ?? pressedFill,
          radius: other.radius ?? radius,
          headerIconSize: other.headerIconSize ?? headerIconSize,
          sortIndicatorGap: other.sortIndicatorGap ?? sortIndicatorGap,
          ringInset: other.ringInset ?? ringInset,
          motions: other.motions == null
              ? motions
              : {...?motions, ...?other.motions},
        );

  @override
  List<Object?> get props => [
    headerStyle,
    headerLabel,
    headerFill,
    cellStyle,
    cellLabel,
    rule,
    highlight,
    selection,
    pressedFill,
    radius,
    headerIconSize,
    sortIndicatorGap,
    ringInset,
    motions,
  ];
}
