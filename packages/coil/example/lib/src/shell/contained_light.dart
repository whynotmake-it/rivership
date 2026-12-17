import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';

/// Both sides of the catalog's lighting comparison. Keep the choice in the
/// theme's value equality so toggling it repaints even at the same amount.
class CatalogPlasticity extends CoilPlasticity {
  const CatalogPlasticity({
    required super.amount,
    required this.containedLight,
    super.flattenAbove,
  });

  final bool containedLight;

  @override
  CatalogPlasticity copyWith({double? amount, int? flattenAbove}) =>
      CatalogPlasticity(
        amount: amount ?? this.amount,
        flattenAbove: flattenAbove ?? this.flattenAbove,
        containedLight: containedLight,
      );

  @override
  CoilRelief? resolve(
    CoilReliefRole role,
    Brightness brightness, {
    double hover = 0,
    double press = 0,
    bool enabled = true,
  }) {
    final light = super.resolve(
      role,
      brightness,
      hover: hover,
      press: press,
      enabled: enabled,
    );
    if (!containedLight ||
        light == null ||
        (role != .raised && role != .filled)) {
      return light;
    }

    // Keep a full pixel of contour outside the catchlight. This moves the
    // rim farther along its existing fade, so leave its strength alone.
    // On light surfaces borrow the shaded edge, never white against white.
    Color soften(Color color, double factor) =>
        color.withValues(alpha: color.a * factor);
    final top = brightness == Brightness.light
        ? light.edgeBottom
        : light.edgeTop;
    return light.copyWith(
      edgeWidth: 1,
      edgeTop: soften(top, role == .raised ? 0.4 : 0.25),
      // Twice the stroke width, half the ink at the foot.
      edgeBottom: soften(light.edgeBottom, 0.5),
      sheenTop: soften(light.sheenTop, 0.75),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CatalogPlasticity &&
      other.containedLight == containedLight &&
      super == other;

  @override
  int get hashCode => Object.hash(super.hashCode, containedLight);
}
