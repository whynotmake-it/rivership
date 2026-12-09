/// @docImport 'package:coil/src/primitives/layer.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where the targets of a [CoilMotionLayer] are, read at paint time.
abstract interface class CoilLayerGeometry {
  /// The rect of target [index] in the layer's coordinates, or null if no
  /// such target is laid out.
  Rect? rectOf(int index);

  /// The ambient reading direction of the layer, for painters whose shapes
  /// depend on which side is the start (directional radii, a run of items
  /// laid out right to left).
  TextDirection get textDirection;
}

/// Paints a decoration behind or in front of a [CoilMotionLayer]'s child:
/// a travelling highlight, a selection block, a focus ring.
///
/// Painters notify their listeners when they need a repaint (their Motor
/// controllers ticked); the layer then repaints itself only. Nothing
/// rebuilds and nothing is measured outside paint: target rects come from
/// [CoilLayerGeometry] while painting, after this frame's layout.
abstract class CoilLayerPainter extends ChangeNotifier {
  bool _painting = false;

  /// Paints at [offset] (the layer's origin on [canvas]).
  ///
  /// Starting or redirecting animations here is fine: notifications raised
  /// while painting are swallowed (this frame is being painted already),
  /// and later ticks repaint as usual.
  void paint(Canvas canvas, Offset offset, CoilLayerGeometry geometry);

  /// Runs [paint] with notifications suppressed.
  @nonVirtual
  void paintLayer(Canvas canvas, Offset offset, CoilLayerGeometry geometry) {
    _painting = true;
    try {
      paint(canvas, offset, geometry);
    } finally {
      _painting = false;
    }
  }

  /// Whether [paintBackgroundOverlay] has visible content to composite onto
  /// the layer's background on this frame.
  bool get hasBackgroundOverlay => false;

  /// Paints an overlay composited onto the layer's background pixels inside an
  /// offscreen layer scoped to [bounds].
  void paintBackgroundOverlay(
    Canvas canvas,
    Offset offset,
    CoilLayerGeometry geometry,
    Rect bounds,
  ) {}

  @override
  void notifyListeners() {
    if (_painting) return;
    super.notifyListeners();
  }
}

/// A paint layer for decorations shared by sibling items: a gliding
/// highlight, a tab pill, merged selection blocks, a travelling ring.
///
/// It wraps a group of [CoilMotionTarget]s. While painting it reads each
/// target's rect, then paints [underlay], [background], the child and
/// [foreground]. A decoration follows a target that resizes or reflows in the
/// same frame, with no measuring pass and no rebuild. Put the layer inside a
/// scroll view's content so it moves with the items.
///
/// Components use [CoilMotionLayer], which takes immutable layer items;
/// this widget takes the painters it owns.
class CoilPainterLayer extends SingleChildRenderObjectWidget {
  /// Creates a painter layer.
  const CoilPainterLayer({
    required super.child,
    super.key,
    this.underlay = const [],
    this.background = const [],
    this.foreground = const [],
  });

  /// Painted behind [background] and contributed backgrounds (for example, a
  /// neutral hover plate underneath selection fills).
  final List<CoilLayerPainter> underlay;

  /// Painted behind the child.
  final List<CoilLayerPainter> background;

  /// Painted in front of the child.
  final List<CoilLayerPainter> foreground;

  @override
  RenderCoilMotionLayer createRenderObject(BuildContext context) =>
      RenderCoilMotionLayer(
        underlay: underlay,
        background: background,
        foreground: foreground,
        textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCoilMotionLayer renderObject,
  ) {
    renderObject
      ..underlay = underlay
      ..background = background
      ..foreground = foreground
      ..textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
  }
}

/// The render object of [CoilPainterLayer].
class RenderCoilMotionLayer extends RenderProxyBox
    implements CoilLayerGeometry {
  /// Creates the render object.
  RenderCoilMotionLayer({
    this._underlay = const [],
    this._background = const [],
    this._foreground = const [],
    this._textDirection = TextDirection.ltr,
  });

  @override
  TextDirection get textDirection => _textDirection;
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsPaint();
  }

  final _targets = <int, RenderBox>{};
  final _contributions = <RenderCoilLayerContribution>[];

  /// Painters behind [background] and contributed backgrounds.
  List<CoilLayerPainter> get underlay => _underlay;
  List<CoilLayerPainter> _underlay;
  set underlay(List<CoilLayerPainter> value) {
    if (listEquals(value, _underlay)) return;
    _relisten(_underlay, value);
    _underlay = value;
    markNeedsPaint();
  }

  /// Painters behind the child.
  List<CoilLayerPainter> get background => _background;
  List<CoilLayerPainter> _background;
  set background(List<CoilLayerPainter> value) {
    if (listEquals(value, _background)) return;
    _relisten(_background, value);
    _background = value;
    markNeedsPaint();
  }

  /// Painters in front of the child.
  List<CoilLayerPainter> get foreground => _foreground;
  List<CoilLayerPainter> _foreground;
  set foreground(List<CoilLayerPainter> value) {
    if (listEquals(value, _foreground)) return;
    _relisten(_foreground, value);
    _foreground = value;
    markNeedsPaint();
  }

  void _relisten(List<CoilLayerPainter> old, List<CoilLayerPainter> next) {
    if (!attached) return;
    for (final p in old) {
      p.removeListener(markNeedsPaint);
    }
    for (final p in next) {
      p.addListener(markNeedsPaint);
    }
  }

  void _addContribution(RenderCoilLayerContribution contribution) {
    _contributions.add(contribution);
    if (attached) {
      for (final p in [
        ...contribution._background,
        ...contribution._foreground,
      ]) {
        p.addListener(markNeedsPaint);
      }
    }
    markNeedsPaint();
  }

  void _removeContribution(RenderCoilLayerContribution contribution) {
    if (!_contributions.remove(contribution)) return;
    if (attached) {
      for (final p in [
        ...contribution._background,
        ...contribution._foreground,
      ]) {
        p.removeListener(markNeedsPaint);
      }
      markNeedsPaint();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    for (final p in [..._underlay, ..._background, ..._foreground]) {
      p.addListener(markNeedsPaint);
    }
    for (final c in _contributions) {
      for (final p in [...c._background, ...c._foreground]) {
        p.addListener(markNeedsPaint);
      }
    }
  }

  @override
  void detach() {
    for (final p in [..._underlay, ..._background, ..._foreground]) {
      p.removeListener(markNeedsPaint);
    }
    for (final c in _contributions) {
      for (final p in [...c._background, ...c._foreground]) {
        p.removeListener(markNeedsPaint);
      }
    }
    super.detach();
  }

  void _register(int index, RenderBox box) {
    _targets[index] = box;
    markNeedsPaint();
  }

  void _unregister(int index, RenderBox box) {
    if (_targets[index] == box) _targets.remove(index);
    if (attached) markNeedsPaint();
  }

  @override
  Rect? rectOf(int index) {
    final box = _targets[index];
    if (box == null || !box.attached || !box.hasSize || !hasSize) return null;
    return MatrixUtils.transformRect(
      box.getTransformTo(this),
      Offset.zero & box.size,
    );
  }

  void _paintBackground(Canvas canvas, Offset offset) {
    for (final c in _contributions) {
      for (final p in c._background) {
        p.paintLayer(canvas, offset, this);
      }
    }
    for (final p in _background) {
      p.paintLayer(canvas, offset, this);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final p in _underlay) {
      p.paintLayer(context.canvas, offset, this);
    }
    final hasBackground =
        _background.isNotEmpty ||
        _contributions.any((c) => c._background.isNotEmpty);
    if (hasBackground) {
      final hasOverlay = _underlay.any((p) => p.hasBackgroundOverlay);
      if (!hasOverlay) {
        _paintBackground(context.canvas, offset);
      } else {
        // Generous margin so bouncy spring overshoots are never clipped by the
        // offscreen compositing buffer.
        final bounds = (offset & size).inflate(32);
        context.canvas.saveLayer(bounds, Paint());
        _paintBackground(context.canvas, offset);
        for (final p in _underlay) {
          if (p.hasBackgroundOverlay) {
            p.paintBackgroundOverlay(context.canvas, offset, this, bounds);
          }
        }
        context.canvas.restore();
      }
    }
    super.paint(context, offset);
    for (final p in _foreground) {
      p.paintLayer(context.canvas, offset, this);
    }
    for (final c in _contributions) {
      for (final p in c._foreground) {
        p.paintLayer(context.canvas, offset, this);
      }
    }
  }
}

/// Contributes [background] and [foreground] painters to the nearest ancestor
/// [CoilPainterLayer].
class CoilPainterContribution extends SingleChildRenderObjectWidget {
  /// Creates a painter contribution.
  const CoilPainterContribution({
    required super.child,
    super.key,
    this.background = const [],
    this.foreground = const [],
  });

  /// Painted behind the layer's own background painters and child.
  final List<CoilLayerPainter> background;

  /// Painted in front of the child and the layer's own foreground painters.
  final List<CoilLayerPainter> foreground;

  @override
  RenderCoilLayerContribution createRenderObject(BuildContext context) =>
      RenderCoilLayerContribution(
        background: background,
        foreground: foreground,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCoilLayerContribution renderObject,
  ) {
    renderObject
      ..background = background
      ..foreground = foreground;
  }
}

/// The render object of [CoilPainterContribution].
class RenderCoilLayerContribution extends RenderProxyBox {
  /// Creates the render object.
  RenderCoilLayerContribution({
    List<CoilLayerPainter> background = const [],
    List<CoilLayerPainter> foreground = const [],
  }) {
    _background = background;
    _foreground = foreground;
  }

  RenderCoilMotionLayer? _layer;

  /// Painters behind the layer's own background painters.
  List<CoilLayerPainter> get background => _background;
  late List<CoilLayerPainter> _background;
  set background(List<CoilLayerPainter> value) {
    if (listEquals(value, _background)) return;
    _layer?._relisten(_background, value);
    _background = value;
    _layer?.markNeedsPaint();
  }

  /// Painters in front of the layer's own foreground painters.
  List<CoilLayerPainter> get foreground => _foreground;
  late List<CoilLayerPainter> _foreground;
  set foreground(List<CoilLayerPainter> value) {
    if (listEquals(value, _foreground)) return;
    _layer?._relisten(_foreground, value);
    _foreground = value;
    _layer?.markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var node = parent;
    while (node != null && node is! RenderCoilMotionLayer) {
      node = node.parent;
    }
    _layer = node as RenderCoilMotionLayer?;
    _layer?._addContribution(this);
  }

  @override
  void detach() {
    _layer?._removeContribution(this);
    _layer = null;
    super.detach();
  }
}

/// Marks [child] as target [index] of the nearest [CoilMotionLayer].
///
/// The render object registers itself with the layer when attached and
/// asks it to repaint whenever it is laid out, so the layer paints against
/// this frame's geometry.
class CoilMotionTarget extends SingleChildRenderObjectWidget {
  /// Creates a motion target.
  const CoilMotionTarget({required this.index, super.key, super.child});

  /// The target's index in its layer.
  final int index;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCoilMotionTarget(index);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderCoilMotionTarget).index = index;
}

class _RenderCoilMotionTarget extends RenderProxyBox {
  _RenderCoilMotionTarget(this._index);

  RenderCoilMotionLayer? _layer;

  int get index => _index;
  int _index;
  set index(int value) {
    if (value == _index) return;
    _layer?._unregister(_index, this);
    _index = value;
    _layer?._register(_index, this);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var node = parent;
    while (node != null && node is! RenderCoilMotionLayer) {
      node = node.parent;
    }
    _layer = node as RenderCoilMotionLayer?;
    _layer?._register(_index, this);
  }

  @override
  void detach() {
    _layer?._unregister(_index, this);
    _layer = null;
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    // Our geometry may have changed: the layer paints against it.
    _layer?.markNeedsPaint();
  }
}
