/// @docImport 'package:coil/stepper.dart';
library;

import 'package:coil/foundation.dart';
import 'package:coil/src/components/stepper/stepper.dart'
    show CoilStepperVariant;
import 'package:flutter/widgets.dart';

/// Style overrides for a [CoilStepper].
///
/// Unset fields fall back to [CoilStepperStyle.fallback]. State-dependent
/// fields resolve against the box's states: [WidgetState.focused] while the
/// value is being typed, [WidgetState.disabled] without `onChanged`.
class CoilStepperStyle extends CoilComponentStyle<CoilStepperStyle> {
  /// Creates a stepper style.
  const CoilStepperStyle({
    this.fill,
    this.border,
    this.textStyle,
    this.cursorColor,
    this.selectionColor,
    this.radius,
    this.height,
    this.buttonInset,
    this.divider,
  });

  /// The defaults from [theme]'s tokens at [metrics]: an input's box, with
  /// the value in semibold tabular figures.
  factory CoilStepperStyle.fallback(
    CoilThemeData theme,
    CoilMetrics metrics, [
    CoilStepperVariant variant = CoilStepperVariant.field,
  ]) {
    final c = theme.colors;
    final type = theme.typography.resolve(metrics.tier, metrics.size);
    const none = Color(0x00000000);
    final focused = c.foreground.withValues(alpha: 0.4);
    return CoilStepperStyle(
      fill: WidgetStatePropertyAll(
        variant == CoilStepperVariant.segmented ? c.accent : none,
      ),
      // Typing always shows where the field is, even without an outline.
      border: WidgetStateProperty<Color?>.fromMap({
        WidgetState.focused: focused,
        WidgetState.any: switch (variant) {
          CoilStepperVariant.field || CoilStepperVariant.attached => c.border,
          CoilStepperVariant.segmented || CoilStepperVariant.split => none,
        },
      }),
      divider: c.foreground.withValues(alpha: 0.12),
      textStyle: (variant == CoilStepperVariant.split ? type.title : type.field)
          .tabular
          .copyWith(color: c.foreground, fontWeight: type.emphasis),
      cursorColor: theme.selectsInBrand ? c.brandMark : c.foreground,
      selectionColor: c.brand.withValues(alpha: 0.3),
      radius: theme.shape.radii(metrics.tier).item,
      height: metrics.controlHeight,
      buttonInset: metrics.size == CoilSize.compact ? 2 : 4,
    );
  }

  /// The box's background.
  final WidgetStateProperty<Color?>? fill;

  /// The box's 1 px outline.
  final WidgetStateProperty<Color?>? border;

  /// The value's style, shown and typed.
  final TextStyle? textStyle;

  /// The cursor while typing.
  final Color? cursorColor;

  /// The selected text's highlight while typing.
  final Color? selectionColor;

  /// The box's corner radius (a superellipse).
  final double? radius;

  /// The box's height.
  final double? height;

  /// The gap between the box's edge and the minus and plus buttons of a
  /// [CoilStepperVariant.field] stepper.
  final double? buttonInset;

  /// The hairlines between a [CoilStepperVariant.segmented] stepper's
  /// segments; null draws none.
  final Color? divider;

  @override
  CoilStepperStyle merge(CoilStepperStyle? other) => other == null
      ? this
      : CoilStepperStyle(
          fill: CoilComponentStyle.mergeStates(fill, other.fill),
          border: CoilComponentStyle.mergeStates(border, other.border),
          textStyle: textStyle?.merge(other.textStyle) ?? other.textStyle,
          cursorColor: other.cursorColor ?? cursorColor,
          selectionColor: other.selectionColor ?? selectionColor,
          radius: other.radius ?? radius,
          height: other.height ?? height,
          buttonInset: other.buttonInset ?? buttonInset,
          divider: other.divider ?? divider,
        );

  @override
  List<Object?> get props => [
    fill,
    border,
    textStyle,
    cursorColor,
    selectionColor,
    radius,
    height,
    buttonInset,
    divider,
  ];
}
