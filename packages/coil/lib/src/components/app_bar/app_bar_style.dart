/// @docImport 'package:coil/app_bar.dart';
library;

import 'package:coil/foundation.dart';
import 'package:flutter/widgets.dart';

/// Overrides for a [CoilAppBar], on the theme or on the bar itself.
class CoilAppBarStyle extends CoilComponentStyle<CoilAppBarStyle> {
  /// Creates an app bar style.
  const CoilAppBarStyle({
    this.titleStyle,
    this.largeTitleStyle,
    this.subtitleStyle,
    this.backgroundColor,
    this.fadeExtent,
    this.padding,
    this.gap,
  }) : assert(gap == null || gap >= 0, 'gap must not be negative'),
       assert(fadeExtent == null || fadeExtent >= 0, 'negative fadeExtent');

  /// The defaults from the theme's tokens.
  factory CoilAppBarStyle.fallback(CoilThemeData theme, CoilMetrics metrics) {
    final text = theme.typography.colored(
      metrics.tier,
      metrics.size,
      theme.colors,
    );
    return CoilAppBarStyle(
      titleStyle: text.title,
      largeTitleStyle: text.display,
      // Leave contrast headroom for text passing under the lower edge.
      subtitleStyle: text.muted.caption.copyWith(
        color: Color.lerp(
          theme.colors.mutedForeground,
          theme.colors.foreground,
          0.25,
        ),
      ),
      fadeExtent: 256,
      // On touch, 4 plus the 12 inside a ghost button aligns its glyph
      // with the page's 16 gutter.
      padding: EdgeInsets.symmetric(
        horizontal: 4,
        vertical: metrics.popupInset,
      ),
      gap: metrics.buttonGap,
    );
  }

  /// The heading in a compact-only bar. In a collapsing large bar, only
  /// its font size sets the pinned scale; the same large heading stays
  /// mounted, with its original font, wrapping and other styling.
  final TextStyle? titleStyle;

  /// The expanded heading, scaled to [titleStyle]'s size as it collapses.
  final TextStyle? largeTitleStyle;

  /// The context below the heading.
  final TextStyle? subtitleStyle;

  /// The solid color behind the pinned controls and in the scroll fade.
  /// Defaults to the current Coil surface.
  final Color? backgroundColor;

  /// How far the pinned bar's fade reaches into the list. Set to zero
  /// to show a divider instead, only while content scrolls underneath.
  final double? fadeExtent;

  /// The toolbar's dense edge and long, light tail. Use this same curve
  /// with `CoilScrollEdgeFade.solid` below a fixed app bar.
  static const fadeCurve = Cubic(0.085, 0.65, 0.38, 0.8);

  /// Space around the controls, inside the safe area.
  final EdgeInsetsGeometry? padding;

  /// Space between the heading and either control group.
  final double? gap;

  @override
  CoilAppBarStyle merge(CoilAppBarStyle? other) => other == null
      ? this
      : CoilAppBarStyle(
          titleStyle: titleStyle?.merge(other.titleStyle) ?? other.titleStyle,
          largeTitleStyle:
              largeTitleStyle?.merge(other.largeTitleStyle) ??
              other.largeTitleStyle,
          subtitleStyle:
              subtitleStyle?.merge(other.subtitleStyle) ?? other.subtitleStyle,
          backgroundColor: other.backgroundColor ?? backgroundColor,
          fadeExtent: other.fadeExtent ?? fadeExtent,
          padding: other.padding ?? padding,
          gap: other.gap ?? gap,
        );

  @override
  List<Object?> get props => [
    titleStyle,
    largeTitleStyle,
    subtitleStyle,
    backgroundColor,
    fadeExtent,
    padding,
    gap,
  ];
}
