/// Renders a recording's overlay in a widget tree of its own.
///
/// The overlay never joins the app's tree: it has its own [BuildOwner],
/// [PipelineOwner] and root render object, so the app's layout, hit
/// testing, semantics and frames are untouched. Only its animations share
/// the app's clock: tickers in the overlay run on the binding's scheduler,
/// so they advance whenever the test pumps.
library;

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';
import 'package:snaptest/src/video/video_frame.dart';

/// One rendered overlay snapshot and the logical rect it covers.
@internal
class OverlayImage {
  /// Creates an overlay image covering [logicalBounds].
  const OverlayImage(ui.Image this.image, this.logicalBounds)
    : engineLayer = null,
      isEmpty = false,
      hasChanged = true;

  /// Creates a retained engine-layer overlay snapshot covering
  /// [logicalBounds].
  const OverlayImage.layer({
    required this.logicalBounds,
    required this.engineLayer,
    required this.isEmpty,
    required this.hasChanged,
  }) : image = null;

  /// The rendered overlay image when provided directly, or `null` when backed
  /// by [engineLayer].
  final ui.Image? image;

  /// The retained overlay engine layer, or `null` when [isEmpty] or backed by
  /// [image].
  final ui.EngineLayer? engineLayer;

  /// The logical rect in view coordinates that this overlay covers.
  final Rect logicalBounds;

  /// Whether the overlay painted no visual content.
  final bool isEmpty;

  /// Whether the overlay's visual content or emptiness changed since the
  /// previous rendered frame.
  final bool hasChanged;

  /// Releases owned engine resources.
  void dispose() {
    image?.dispose();
    engineLayer?.dispose();
  }
}

/// A persistent, isolated widget tree that renders [builder] on demand.
@internal
class OverlayRenderer {
  /// Creates an overlay tree of the given logical [size] and
  /// [devicePixelRatio].
  OverlayRenderer({
    required this.builder,
    required Size size,
    required double devicePixelRatio,
  }) : _devicePixelRatio = devicePixelRatio,
       _frame = ValueNotifier(
         SnapVideoFrame(pointers: const [], elapsed: Duration.zero, size: size),
       ) {
    _root = _OverlayRenderRoot(size);
    _pipelineOwner.rootNode = _root;
    _root
      ..scheduleInitialLayout()
      ..scheduleInitialPaint(OffsetLayer()..attach(_root));
    _element = _OverlayRootElement(_rootWidget(_overlay()))
      ..assignOwner(_buildOwner);
    _buildOwner.buildScope(_element, () => _element.mount(null, null));
  }

  /// Builds the overlay for each frame.
  final SnapVideoOverlayBuilder builder;

  final _focusManager = FocusManager();
  late final _buildOwner = BuildOwner(focusManager: _focusManager);
  final _pipelineOwner = PipelineOwner();
  late final _OverlayRenderRoot _root;
  late final _OverlayRootElement _element;
  final ValueNotifier<SnapVideoFrame> _frame;
  double _devicePixelRatio;
  bool _hasRendered = false;
  bool _lastIsEmpty = true;
  Size? _lastSize;
  double? _lastDevicePixelRatio;
  ui.EngineLayer? _lastEngineLayer;
  bool _disposed = false;

  _OverlayRoot _rootWidget(Widget? child) =>
      _OverlayRoot(renderObject: _root, child: child);

  Widget _overlay() => ValueListenableBuilder<SnapVideoFrame>(
    valueListenable: _frame,
    builder: (context, frame, _) => MediaQuery(
      data: MediaQueryData(
        size: frame.size,
        devicePixelRatio: _devicePixelRatio,
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Builder(builder: (context) => builder(context, frame)),
      ),
    ),
  );

  /// Rebuilds the overlay for [frame] and captures a retained engine layer
  /// snapshot without rasterizing a full-screen bitmap.
  ///
  /// Runs synchronously in the test's fake-async zone.
  OverlayImage render(SnapVideoFrame frame, double devicePixelRatio) {
    assert(!_disposed, 'The overlay was already disposed.');
    _devicePixelRatio = devicePixelRatio;
    _root.size = frame.size;
    _frame.value = frame;
    _buildOwner
      ..buildScope(_element)
      ..finalizeTree();
    _pipelineOwner
      ..flushLayout()
      ..flushCompositingBits()
      ..flushPaint();

    final rootLayer = _root.rootLayer..updateSubtreeNeedsAddToScene();
    final isEmpty = !_hasVisualContent(rootLayer);
    final hasExternal = _hasExternalContent(rootLayer);
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    final previousEngineLayer = rootLayer.engineLayer;
    final layerDirty =
        // ignore: invalid_use_of_visible_for_testing_member
        (rootLayer.debugSubtreeNeedsAddToScene ?? true) ||
        !identical(previousEngineLayer, _lastEngineLayer);
    final sizeChanged =
        frame.size != _lastSize || devicePixelRatio != _lastDevicePixelRatio;

    if (layerDirty || previousEngineLayer == null) {
      rootLayer.buildScene(ui.SceneBuilder()).dispose();
    }

    final hasChanged = !_hasRendered
        ? !isEmpty
        : (isEmpty != _lastIsEmpty ||
              (!isEmpty && (layerDirty || sizeChanged || hasExternal)));

    _hasRendered = true;
    _lastIsEmpty = isEmpty;
    _lastSize = frame.size;
    _lastDevicePixelRatio = devicePixelRatio;
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    final currentEngineLayer = rootLayer.engineLayer;
    _lastEngineLayer = currentEngineLayer;

    ui.EngineLayer? ownedLayer;
    if (!isEmpty) {
      // Wrap in a fresh EngineLayer so subsequent repaints replacing
      // rootLayer.engineLayer cannot invalidate queued snapshots.
      final builder = ui.SceneBuilder();
      ownedLayer = builder.pushOffset(0, 0);
      builder
        ..addRetained(currentEngineLayer!)
        ..pop();
      builder.build().dispose();
    }

    return OverlayImage.layer(
      logicalBounds: Offset.zero & frame.size,
      engineLayer: ownedLayer,
      isEmpty: isEmpty,
      hasChanged: hasChanged,
    );
  }

  /// Unmounts the overlay tree, disposing its states and stopping their
  /// animations.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _lastEngineLayer = null;
    _buildOwner.buildScope(_element, () => _element.update(_rootWidget(null)));
    _buildOwner.finalizeTree();
    _pipelineOwner.rootNode = null;
    _root.dispose();
    _pipelineOwner.dispose();
    _frame.dispose();
    _focusManager.dispose();
  }
}

bool _hasVisualContent(Layer layer) {
  if (layer is PictureLayer) {
    return layer.picture != null;
  }
  if (layer is ContainerLayer) {
    var child = layer.firstChild;
    while (child != null) {
      if (_hasVisualContent(child)) return true;
      child = child.nextSibling;
    }
    return false;
  }
  return true;
}

bool _hasExternalContent(Layer layer) {
  if (layer is TextureLayer ||
      layer is PerformanceOverlayLayer ||
      layer is PlatformViewLayer) {
    return true;
  }
  if (layer is ContainerLayer) {
    var child = layer.firstChild;
    while (child != null) {
      if (_hasExternalContent(child)) return true;
      child = child.nextSibling;
    }
  }
  return false;
}

class _OverlayRoot extends RenderObjectWidget {
  const _OverlayRoot({required this.renderObject, this.child});

  final _OverlayRenderRoot renderObject;
  final Widget? child;

  @override
  _OverlayRootElement createElement() => _OverlayRootElement(this);

  @override
  _OverlayRenderRoot createRenderObject(BuildContext context) => renderObject;
}

class _OverlayRootElement extends RenderTreeRootElement with RootElementMixin {
  _OverlayRootElement(_OverlayRoot super.widget);

  Element? _child;

  @override
  _OverlayRenderRoot get renderObject =>
      super.renderObject as _OverlayRenderRoot;

  @override
  void visitChildren(ElementVisitor visitor) {
    if (_child != null) visitor(_child!);
  }

  @override
  void forgetChild(Element child) {
    assert(child == _child, 'Only the single child can be forgotten.');
    _child = null;
    super.forgetChild(child);
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _child = updateChild(_child, (widget as _OverlayRoot).child, null);
  }

  @override
  void update(_OverlayRoot newWidget) {
    super.update(newWidget);
    _child = updateChild(_child, newWidget.child, null);
  }

  @override
  void insertRenderObjectChild(RenderObject child, Object? slot) {
    renderObject.child = child as RenderBox;
  }

  @override
  void moveRenderObjectChild(
    RenderObject child,
    Object? oldSlot,
    Object? newSlot,
  ) {
    assert(false, 'The overlay root has a single child that never moves.');
  }

  @override
  void removeRenderObjectChild(RenderObject child, Object? slot) {
    renderObject.child = null;
  }
}

/// The root of the overlay's render tree: a fixed-size repaint boundary,
/// like a [RenderView] without a [ui.FlutterView].
class _OverlayRenderRoot extends RenderObject
    with RenderObjectWithChildMixin<RenderBox> {
  _OverlayRenderRoot(this._size);

  Size _size;

  Size get size => _size;

  set size(Size value) {
    if (value == _size) return;
    _size = value;
    markNeedsLayout();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get sizedByParent => false;

  @override
  void performResize() {
    assert(false, 'The overlay root is never resized by a parent.');
  }

  @override
  void performLayout() {
    child?.layout(BoxConstraints.tight(_size));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child != null) context.paintChild(child!, offset);
  }

  @override
  Rect get paintBounds => Offset.zero & _size;

  @override
  Rect get semanticBounds => Offset.zero & _size;

  OffsetLayer get rootLayer => layer! as OffsetLayer;

  @override
  void debugAssertDoesMeetConstraints() {}
}
