import 'dart:math' as math;

import 'package:coil/foundation.dart';
import 'package:coil/primitives.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// A square preview of a file: [image] cropped to fill, or, until it loads
/// and for files without one, [placeholder] on a muted tile.
///
/// [name] is what screen readers announce. With [onRemove], a small remove
/// button sits on the top end corner, as for files attached to a message.
///
/// Rendering a preview (a PDF's first page, a video frame) is the app's
/// job: pass the result as [image].
class CoilFileThumbnail extends StatelessWidget {
  /// Creates a file thumbnail.
  const CoilFileThumbnail({
    required this.name,
    super.key,
    this.image,
    this.placeholder,
    this.dimension = 56,
    this.onRemove,
    this.removeLabel = 'Remove',
  });

  /// The file's name, for screen readers.
  final String name;

  /// The preview.
  final ImageProvider? image;

  /// Shown without a preview; the name's extension when null.
  final Widget? placeholder;

  /// The side length. (`size` is the size step elsewhere in Coil.)
  ///
  /// A removable preview is at least as large as its hit target (44 on
  /// touch, 32 on pointer), subject to its parent's constraints.
  final double dimension;

  /// Shows a remove button that calls this.
  final VoidCallback? onRemove;

  /// The remove button's label for screen readers.
  final String removeLabel;

  /// The extension of [name], upper-cased, like "PDF".
  String get _extension {
    final dot = name.lastIndexOf('.');
    return dot < 0 || dot == name.length - 1
        ? ''
        : name.substring(dot + 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    final metrics = CoilTheme.metricsOf(context);
    final colors = theme.colors;
    final text = CoilTheme.textOf(context).muted;
    final onRemove = this.onRemove;
    final target = metrics.tier == CoilTier.touch ? 44.0 : 32.0;
    final side = onRemove == null ? dimension : math.max(dimension, target);
    final radius = BorderRadius.circular(theme.shape.radii(metrics.tier).item);
    // Keep the extension centered until it would run under the button.
    final caption = text.caption;
    final line = caption
        .copyWith(
          fontSize: MediaQuery.textScalerOf(context).scale(
            caption.fontSize ?? 14,
          ),
        )
        .lineHeight;
    final clear = 2 * _RemoveButton.footprint + line;
    final fallback = Padding(
      padding: EdgeInsets.only(
        top: onRemove == null
            ? 0
            : (clear - side).clamp(0.0, _RemoveButton.footprint),
      ),
      child: Center(
        child: IconTheme(
          data: IconThemeData(
            size: metrics.iconSize,
            applyTextScaling: true,
            color: colors.mutedForeground,
          ),
          child: DefaultTextStyle(
            style: text.caption.copyWith(fontWeight: text.emphasis),
            maxLines: 1,
            child:
                placeholder ??
                FittedBox(fit: BoxFit.scaleDown, child: Text(_extension)),
          ),
        ),
      ),
    );
    final tile = Semantics(
      container: true,
      excludeSemantics: true,
      image: image != null,
      label: name,
      child: SizedBox.square(
        dimension: side,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: colors.fill,
            shape: RoundedSuperellipseBorder(
              borderRadius: radius,
              side: BorderSide(color: colors.border),
            ),
          ),
          child: ClipRSuperellipse(
            borderRadius: radius,
            child: switch (image) {
              null => fallback,
              final image => Image(
                image: image,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                frameBuilder: (context, child, frame, synchronous) =>
                    frame == null && !synchronous ? fallback : child,
                errorBuilder: (context, error, stack) => fallback,
              ),
            },
          ),
        ),
      ),
    );
    if (onRemove == null) return tile;
    // A Stack doesn't hit test outside its bounds, even with Clip.none.
    // Grow the target inward, keeping the visible dot at the corner.
    return Stack(
      alignment: AlignmentDirectional.topEnd,
      children: [
        tile,
        SizedBox.square(
          dimension: target,
          child: _RemoveButton(onPressed: onRemove, label: removeLabel),
        ),
      ],
    );
  }
}

/// A quiet surface over both photographs and file-type labels.
class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onPressed, required this.label});

  static const _inset = 4.0;
  static const _size = 18.0;
  static const footprint = _inset + _size;

  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final motion = CoilTheme.motionOf(context);
    final radius = BorderRadius.circular(_size / 2);
    return CoilHoverExclude(
      child: Semantics(
        container: true,
        button: true,
        label: label,
        child: CoilInteraction(
          onPressed: onPressed,
          builder: (context, states, _) {
            final pressed = states.contains(WidgetState.pressed);
            final lit =
                pressed ||
                states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.focused);
            return Align(
              alignment: AlignmentDirectional.topEnd,
              child: Padding(
                padding: const EdgeInsets.all(_inset),
                child: CoilFocusRing(
                  visible: states.contains(WidgetState.focused),
                  borderRadius: radius,
                  child: SingleMotionBuilder(
                    value: lit ? 1 : 0,
                    motion: lit ? motion.fade : motion.fadeExit,
                    debugLabel: 'CoilFileThumbnail.remove',
                    child: const CoilIcon(CoilIconRole.close),
                    builder: (context, value, child) {
                      final t = value.clamp(0.0, 1.0);
                      return DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: pressed
                              ? colors.fillStrong
                              : colors
                                    .surface(1)
                                    .withValues(alpha: 0.9 + 0.1 * t),
                          border: Border.all(
                            color: Color.lerp(
                              colors.border,
                              colors.borderStrong,
                              t,
                            )!,
                            width: 0.5,
                          ),
                        ),
                        child: SizedBox.square(
                          dimension: _size,
                          child: Center(
                            child: IconTheme(
                              data: IconThemeData(
                                size: 16,
                                weight: CoilIconWeight.emphasis,
                                color: Color.lerp(
                                  colors.mutedForeground,
                                  colors.foreground,
                                  t,
                                ),
                              ),
                              child: child!,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
