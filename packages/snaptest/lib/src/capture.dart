/// Low-level capture and composition primitives shared by [snap] and
/// [SnapRecording].
///
/// Everything in this file is package-internal: these functions rasterize
/// already-painted layer trees and never pump frames, load fonts, or change
/// the test environment. The higher-level `snap()` API adds that environment
/// setup on top.
/// @docImport 'package:snaptest/src/snap.dart';
/// @docImport 'package:snaptest/src/video/snap_recording.dart';
library;

import 'dart:ui' as ui;

import 'package:device_frame/device_frame.dart';
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaptest/src/blocked_text_painting_context.dart';
import 'package:snaptest/src/video/overlay_renderer.dart';
import 'package:snaptest/src/video/video_settings.dart';

/// The result of capturing an element's closest [RepaintBoundary].
@internal
class CapturedImage {
  /// Creates a captured image result.
  const CapturedImage({
    required this.image,
    required this.logicalBounds,
    required this.imageContentBounds,
  });

  /// The rasterized image.
  final ui.Image image;

  /// The captured region in logical coordinates.
  final Rect logicalBounds;

  /// The bounds inside [image] that contain the actual content.
  ///
  /// This differs from the full image bounds when a device frame was
  /// composited around the content: the image then includes the bezel, and
  /// this rect marks the screen area.
  final Rect imageContentBounds;
}

/// The result of compositing an image inside a device frame.
@internal
class FramedImage {
  /// Creates a framed image result.
  const FramedImage({
    required this.image,
    required this.screenBounds,
  });

  /// The composited image including the device frame.
  final ui.Image image;

  /// The screen area inside the frame, in image coordinates.
  final Rect screenBounds;
}

/// The logical bounds of the implicit test view.
@internal
Rect viewLogicalBounds() {
  final implicitView =
      TestWidgetsFlutterBinding.instance.platformDispatcher.implicitView!;
  final logicalSize = implicitView.physicalSize / implicitView.devicePixelRatio;
  return Offset.zero & logicalSize;
}

/// The bounds of the given [image] in image coordinates.
@internal
Rect imageBounds(ui.Image image) =>
    Offset.zero & Size(image.width.toDouble(), image.height.toDouble());

/// Runs a given function [fn] in a runAsync block.
///
/// If the function is already in a runAsync block, it will be run immediately.
/// Otherwise, it will be run in a runAsync block.
@internal
Future<T?> maybeRunAsync<T>(Future<T> Function() fn) async {
  final binding = TestWidgetsFlutterBinding.instance;

  late final bool isInRunAsync;

  try {
    await binding.runAsync(() async {});
    isInRunAsync = false;
  } catch (e) {
    isInRunAsync = true;
  }

  if (isInRunAsync) {
    return fn();
  }

  return binding.runAsync(fn);
}

/// Renders the closest [RepaintBoundary] of the [element] into an image.
///
/// Set [blockText] to `true` to replace text with colored rectangles for
/// cross-platform consistency in golden tests.
///
/// If [includeDeviceFrame] is `true` and a [device] is provided, the image
/// will be wrapped with the device's frame.
///
/// See also:
///
///  * [OffsetLayer.toImage] which is the actual method being called.
@internal
Future<CapturedImage> captureElementImage(
  Element element, {
  bool blockText = false,
  DeviceInfo? device,
  Orientation orientation = Orientation.portrait,
  bool includeDeviceFrame = false,
}) async {
  final isViewCapture = element.widget is View;
  assert(
    element.renderObject != null,
    'The given element $element does not have a RenderObject',
  );
  var renderObject = element.renderObject!;
  while (!renderObject.isRepaintBoundary) {
    // ignore: unnecessary_cast
    renderObject = renderObject.parent! as RenderObject;
  }
  assert(!renderObject.debugNeedsPaint, 'The RenderObject needs painting');

  // RepaintBoundary is guaranteed to have an OffsetLayer
  // ignore: invalid_use_of_protected_member
  final layer = renderObject.layer! as OffsetLayer;

  if (blockText) {
    BlockedTextPaintingContext(
      containerLayer: layer,
      estimatedBounds: renderObject.paintBounds,
    ).paintSingleChild(renderObject);
  }

  final image = await layer.toImage(renderObject.paintBounds);
  final bounds = isViewCapture
      ? viewLogicalBounds()
      : MatrixUtils.transformRect(
          renderObject.getTransformTo(null),
          renderObject.paintBounds,
        );

  if (element.renderObject is RenderBox) {
    final expectedSize = (element.renderObject as RenderBox?)!.size;
    if (expectedSize.width.ceil() != image.width ||
        expectedSize.height.ceil() != image.height) {
      // ignore: avoid_print
      print(
        'Warning: The screenshot captured of ${element.toStringShort()} is '
        'larger (${image.width}, ${image.height}) than '
        '${element.toStringShort()} (${expectedSize.width}, '
        '${expectedSize.height}) itself.\n'
        'Wrap the ${element.toStringShort()} in a RepaintBoundary to be able '
        'to capture only that layer. ',
      );
    }
  }

  if (includeDeviceFrame && device != null) {
    final framedImage = await wrapImageWithDeviceFrame(
      image,
      device,
      orientation,
    );
    return CapturedImage(
      image: framedImage.image,
      logicalBounds: bounds,
      imageContentBounds: framedImage.screenBounds,
    );
  }

  return CapturedImage(
    image: image,
    logicalBounds: bounds,
    imageContentBounds: imageBounds(image),
  );
}

/// Crops [image] to the [crop] rect given in logical coordinates.
///
/// [captured] carries the coordinate mapping produced by
/// [captureElementImage] so the logical crop is correctly mapped into the
/// image, including when a device frame shifted the content area.
///
/// Disposes [image]. Returns a new image that the caller must dispose.
@internal
Future<ui.Image> cropCapturedImage(
  ui.Image image,
  Rect crop,
  CapturedImage captured,
) async {
  final croppedBounds = crop.intersect(captured.logicalBounds);
  if (croppedBounds.isEmpty) {
    image.dispose();
    throw ArgumentError.value(
      crop,
      'crop',
      'Crop rect must intersect the snapped bounds.',
    );
  }

  final cropRectInBounds = croppedBounds.translate(
    -captured.logicalBounds.left,
    -captured.logicalBounds.top,
  );
  final scaleX =
      captured.imageContentBounds.width / captured.logicalBounds.width;
  final scaleY =
      captured.imageContentBounds.height / captured.logicalBounds.height;
  final sourceRect = Rect.fromLTWH(
    captured.imageContentBounds.left + cropRectInBounds.left * scaleX,
    captured.imageContentBounds.top + cropRectInBounds.top * scaleY,
    cropRectInBounds.width * scaleX,
    cropRectInBounds.height * scaleY,
  );
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final outputWidth = croppedBounds.width.ceil();
  final outputHeight = croppedBounds.height.ceil();
  final outputSize = Size(
    outputWidth.toDouble(),
    outputHeight.toDouble(),
  );

  canvas.drawImageRect(
    image,
    sourceRect,
    Offset.zero & outputSize,
    Paint(),
  );

  final picture = recorder.endRecording();
  final croppedImage = await picture.toImage(outputWidth, outputHeight);

  picture.dispose();
  image.dispose();
  return croppedImage;
}

/// Wraps the given [image] with a device frame for the specified [device].
///
/// This creates a new image that includes the device frame around the content
/// without modifying the original widget tree.
///
/// Disposes [image]. Returns a new image that the caller must dispose.
@internal
Future<FramedImage> wrapImageWithDeviceFrame(
  ui.Image image,
  DeviceInfo device,
  Orientation orientation,
) async {
  // Create a picture recorder to draw the device frame
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);

  final (deviceFrameSize, screenPath) = _paintDeviceFrame(
    canvas,
    device,
    orientation,
  );
  final screenRect = screenPath.getBounds();
  canvas
    ..clipPath(screenPath)
    ..drawImageRect(image, imageBounds(image), screenRect, Paint());
  final picture = recorder.endRecording();
  final framedImage = await picture.toImage(
    deviceFrameSize.width.round(),
    deviceFrameSize.height.round(),
  );
  picture.dispose();
  image.dispose();
  return FramedImage(image: framedImage, screenBounds: screenRect);
}

(Size, Path) _paintDeviceFrame(
  Canvas canvas,
  DeviceInfo device,
  Orientation orientation,
) {
  // Get frame size and screen path based on orientation
  Size deviceFrameSize;
  Path screenPath;

  if (orientation == Orientation.landscape) {
    // For landscape, we need to rotate the device frame
    deviceFrameSize = Size(device.frameSize.height, device.frameSize.width);

    // Transform the screen path for landscape orientation
    final transform = Matrix4.identity()
      // ignore: deprecated_member_use
      ..translate(
        deviceFrameSize.width / 2,
        deviceFrameSize.height / 2,
      )
      ..rotateZ(1.5708) // 90 degrees in radians
      // ignore: deprecated_member_use
      ..translate(
        -device.frameSize.width / 2,
        -device.frameSize.height / 2,
      );

    screenPath = device.screenPath.transform(transform.storage);
  } else {
    deviceFrameSize = device.frameSize;
    screenPath = device.screenPath;
  }

  // Save canvas state before transformation
  canvas.save();

  if (orientation == Orientation.landscape) {
    // Rotate the canvas for landscape device frame painting
    canvas
      ..translate(deviceFrameSize.width / 2, deviceFrameSize.height / 2)
      ..rotate(1.5708) // 90 degrees
      ..translate(-device.frameSize.width / 2, -device.frameSize.height / 2);
  }

  device.framePainter.paint(canvas, device.frameSize);

  // Restore canvas state
  canvas.restore();

  return (deviceFrameSize, screenPath);
}

/// A recording-scoped compositor and conservative retained-scene cache.
@internal
class VideoFrameCapture {
  /// Creates a compositor with fixed output settings.
  VideoFrameCapture(this.settings, this.crop);

  /// Fixed composition settings for the recording.
  final SnapVideoSettings settings;

  /// The optional logical capture rectangle.
  final Rect? crop;

  OffsetLayer? _lastLayer;
  ui.EngineLayer? _lastEngineLayer;
  Rect? _lastBounds;
  Rect? _lastPaintBounds;
  DeviceInfo? _device;
  Orientation? _orientation;
  late bool _deviceFrameDirty = true;
  bool _lastHadVisibleOverlay = false;

  ui.Image? _deviceImage;
  ui.Picture? _deviceImagePicture;
  late Path _screenPath;
  late Size _deviceSize;

  ui.EngineLayer? _savedAppLayer;
  late Rect _savedPaintBounds;
  late Offset _savedLayerOffset;
  late Rect _savedLogicalBounds;
  ui.Image? _cachedAppImage;
  ui.Picture? _cachedAppPicture;
  Size? _cachedAppContentSize;

  ui.Picture? _bgPicture;
  Color? _bgColor;
  int? _bgWidth;
  int? _bgHeight;

  /// Returns `true` when neither the captured app subtree nor [overlay] has
  /// changed since the last captured frame.
  bool isUnchanged(
    Element element, {
    required DeviceInfo? device,
    required Orientation orientation,
    OverlayImage? overlay,
  }) {
    final (renderObject, layer, bounds) = _resolveTarget(element);
    final framedDevice = settings.includeDeviceFrame ? device : null;
    layer.updateSubtreeNeedsAddToScene();
    final appUnchanged = _isAppUnchanged(
      layer,
      bounds,
      renderObject.paintBounds,
      framedDevice,
      orientation,
    );
    if (!appUnchanged) return false;
    final hasVisibleOverlay = overlay != null && !overlay.isEmpty;
    final overlayChanged = overlay == null
        ? _lastHadVisibleOverlay
        : (overlay.hasChanged || hasVisibleOverlay != _lastHadVisibleOverlay);
    return !overlayChanged;
  }

  /// Returns `null` when the complete captured scene is unchanged.
  ///
  /// [overlay] is drawn over the app content; it is not disposed.
  Future<ui.Image?> capture(
    Element element, {
    required DeviceInfo? device,
    required Orientation orientation,
    OverlayImage? overlay,
  }) async {
    final (renderObject, layer, bounds) = _resolveTarget(element);
    final framedDevice = settings.includeDeviceFrame ? device : null;
    layer.updateSubtreeNeedsAddToScene();
    final appUnchanged = _isAppUnchanged(
      layer,
      bounds,
      renderObject.paintBounds,
      framedDevice,
      orientation,
    );
    final hasVisibleOverlay = overlay != null && !overlay.isEmpty;
    final overlayChanged = overlay == null
        ? _lastHadVisibleOverlay
        : (overlay.hasChanged || hasVisibleOverlay != _lastHadVisibleOverlay);
    if (appUnchanged && !overlayChanged) {
      return null;
    }

    if (_deviceFrameDirty ||
        framedDevice != _device ||
        orientation != _orientation) {
      await _rebuildDeviceFrame(framedDevice, orientation);
    }

    if (appUnchanged) {
      _lastHadVisibleOverlay = hasVisibleOverlay;
      if (_savedAppLayer == null) {
        _saveAppSnapshot(
          // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
          layer.engineLayer!,
          renderObject.paintBounds,
          layer.offset,
          bounds,
        );
      }
      return _renderCachedApp(overlay);
    }

    // Ensure the layer has an up-to-date EngineLayer (e.g. after a paint-only
    // repaint that skipped compositeFrame).
    if (
    // ignore: invalid_use_of_visible_for_testing_member
    (layer.debugSubtreeNeedsAddToScene ?? true) ||
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        layer.engineLayer == null) {
      layer.buildScene(ui.SceneBuilder()).dispose();
    }
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    final appEngineLayer = layer.engineLayer!;

    _disposeSavedApp();
    if (settings.overlay != null || overlay != null) {
      _saveAppSnapshot(
        appEngineLayer,
        renderObject.paintBounds,
        layer.offset,
        bounds,
      );
    }

    _lastLayer = layer;
    _lastEngineLayer = appEngineLayer;
    _lastBounds = bounds;
    _lastPaintBounds = renderObject.paintBounds;
    _lastHadVisibleOverlay = hasVisibleOverlay;

    return _renderScene(
      appEngineLayer: appEngineLayer,
      paintBounds: renderObject.paintBounds,
      layerOffset: layer.offset,
      logicalBounds: bounds,
      overlay: overlay,
      useCachedApp: false,
    );
  }

  /// Draws [overlay] on the previous painted scene, not a future scene.
  ///
  /// [overlay] is not disposed.
  Future<ui.Image> captureOverlay(OverlayImage overlay) {
    _lastHadVisibleOverlay = !overlay.isEmpty;
    return _renderCachedApp(overlay);
  }

  (RenderObject, OffsetLayer, Rect) _resolveTarget(Element element) {
    assert(
      element.renderObject != null,
      'The given element $element does not have a RenderObject',
    );
    var renderObject = element.renderObject!;
    while (!renderObject.isRepaintBoundary) {
      renderObject = renderObject.parent!;
    }
    assert(!renderObject.debugNeedsPaint, 'The RenderObject needs painting');
    // RepaintBoundary is guaranteed to have an OffsetLayer.
    // ignore: invalid_use_of_protected_member
    final layer = renderObject.layer! as OffsetLayer;
    final bounds = element.widget is View
        ? viewLogicalBounds()
        : MatrixUtils.transformRect(
            renderObject.getTransformTo(null),
            renderObject.paintBounds,
          );
    return (renderObject, layer, bounds);
  }

  bool _isAppUnchanged(
    OffsetLayer layer,
    Rect bounds,
    Rect paintBounds,
    DeviceInfo? framedDevice,
    Orientation orientation,
  ) =>
      identical(layer, _lastLayer) &&
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      identical(layer.engineLayer, _lastEngineLayer) &&
      // ignore: invalid_use_of_visible_for_testing_member
      layer.debugSubtreeNeedsAddToScene == false &&
      bounds == _lastBounds &&
      paintBounds == _lastPaintBounds &&
      framedDevice == _device &&
      orientation == _orientation &&
      !_deviceFrameDirty &&
      !_hasExternalContent(layer);

  Future<void> _rebuildDeviceFrame(
    DeviceInfo? framedDevice,
    Orientation orientation,
  ) async {
    _device?.framePainter.removeListener(_markDeviceFrameDirty);
    _deviceImage?.dispose();
    _deviceImage = null;
    _deviceImagePicture?.dispose();
    _deviceImagePicture = null;
    _device = framedDevice;
    _orientation = orientation;
    _deviceFrameDirty = false;
    if (framedDevice == null) return;

    framedDevice.framePainter.addListener(_markDeviceFrameDirty);
    final recorder = ui.PictureRecorder();
    final (Size, Path) geometry;
    try {
      geometry = _paintDeviceFrame(
        Canvas(recorder),
        framedDevice,
        orientation,
      );
    } catch (_) {
      recorder.endRecording().dispose();
      rethrow;
    }
    final tempPicture = recorder.endRecording();
    try {
      _deviceSize = geometry.$1;
      _screenPath = geometry.$2;
      _deviceImage = await tempPicture.toImage(
        _deviceSize.width.round(),
        _deviceSize.height.round(),
      );
    } catch (_) {
      _deviceFrameDirty = true;
      rethrow;
    } finally {
      tempPicture.dispose();
    }
    final imageRecorder = ui.PictureRecorder();
    Canvas(imageRecorder).drawImage(_deviceImage!, Offset.zero, Paint());
    _deviceImagePicture = imageRecorder.endRecording();
  }

  void _saveAppSnapshot(
    ui.EngineLayer appEngineLayer,
    Rect paintBounds,
    Offset layerOffset,
    Rect logicalBounds,
  ) {
    _disposeSavedApp();
    final builder = ui.SceneBuilder();
    final ownedLayer = builder.pushOffset(0, 0);
    builder
      ..addRetained(appEngineLayer)
      ..pop();
    builder.build().dispose();
    _savedAppLayer = ownedLayer;
    _savedPaintBounds = paintBounds;
    _savedLayerOffset = layerOffset;
    _savedLogicalBounds = logicalBounds;
  }

  void _disposeSavedApp() {
    _savedAppLayer?.dispose();
    _savedAppLayer = null;
    _cachedAppImage?.dispose();
    _cachedAppImage = null;
    _cachedAppPicture?.dispose();
    _cachedAppPicture = null;
    _cachedAppContentSize = null;
  }

  Future<ui.Image> _renderCachedApp(OverlayImage? overlay) async {
    final framed = _deviceImage != null;
    final paintBounds = _savedPaintBounds;
    final baseWidth = framed
        ? _deviceSize.width.round()
        : paintBounds.width.ceil();
    final baseHeight = framed
        ? _deviceSize.height.round()
        : paintBounds.height.ceil();
    final contentRect = framed
        ? _screenPath.getBounds()
        : Rect.fromLTWH(0, 0, baseWidth.toDouble(), baseHeight.toDouble());

    if (_cachedAppImage == null || _cachedAppContentSize != contentRect.size) {
      _cachedAppImage?.dispose();
      _cachedAppImage = null;
      _cachedAppPicture?.dispose();
      _cachedAppPicture = null;

      final cacheW = contentRect.width.ceil();
      final cacheH = contentRect.height.ceil();
      final scaleX = framed ? contentRect.width / paintBounds.width : 1.0;
      final scaleY = framed ? contentRect.height / paintBounds.height : 1.0;
      final transform = Matrix4.identity()
        ..scaleByDouble(scaleX, scaleY, 1, 1)
        ..translateByDouble(
          -(paintBounds.left + _savedLayerOffset.dx),
          -(paintBounds.top + _savedLayerOffset.dy),
          0,
          1,
        );
      final builder = ui.SceneBuilder()
        ..pushTransform(transform.storage)
        ..addRetained(_savedAppLayer!)
        ..pop();
      final scene = builder.build();
      try {
        _cachedAppImage = await scene.toImage(cacheW, cacheH);
      } finally {
        scene.dispose();
      }
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawImageRect(
        _cachedAppImage!,
        Rect.fromLTWH(0, 0, contentRect.width, contentRect.height),
        contentRect,
        Paint(),
      );
      _cachedAppPicture = recorder.endRecording();
      _cachedAppContentSize = contentRect.size;
    }

    return _renderScene(
      appEngineLayer: _savedAppLayer!,
      paintBounds: paintBounds,
      layerOffset: _savedLayerOffset,
      logicalBounds: _savedLogicalBounds,
      overlay: overlay,
      useCachedApp: true,
    );
  }

  void _markDeviceFrameDirty() => _deviceFrameDirty = true;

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

  ui.Picture _backgroundPicture(Color color, int width, int height) {
    if (_bgPicture != null &&
        _bgColor == color &&
        _bgWidth == width &&
        _bgHeight == height) {
      return _bgPicture!;
    }
    _bgPicture?.dispose();
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..color = color,
    );
    _bgColor = color;
    _bgWidth = width;
    _bgHeight = height;
    return _bgPicture = recorder.endRecording();
  }

  Future<ui.Image> _renderScene({
    required ui.EngineLayer appEngineLayer,
    required Rect paintBounds,
    required Offset layerOffset,
    required Rect logicalBounds,
    required OverlayImage? overlay,
    required bool useCachedApp,
  }) async {
    final framed = _deviceImage != null;
    final baseWidth = framed
        ? _deviceSize.width.round()
        : paintBounds.width.ceil();
    final baseHeight = framed
        ? _deviceSize.height.round()
        : paintBounds.height.ceil();
    final contentRect = framed
        ? _screenPath.getBounds()
        : Rect.fromLTWH(0, 0, baseWidth.toDouble(), baseHeight.toDouble());
    final background =
        settings.backgroundColor ??
        (settings.encoding.supportsAlpha
            ? const Color(0x00000000)
            : const Color(0xFFFFFFFF));

    final int unpaddedW;
    final int unpaddedH;
    final Matrix4? cropMatrix;
    if (crop != null) {
      final croppedBounds = crop!.intersect(logicalBounds);
      if (croppedBounds.isEmpty) {
        throw ArgumentError.value(
          crop,
          'crop',
          'Crop rect must intersect the snapped bounds.',
        );
      }
      final cropRectInBounds = croppedBounds.translate(
        -logicalBounds.left,
        -logicalBounds.top,
      );
      final scaleX = contentRect.width / logicalBounds.width;
      final scaleY = contentRect.height / logicalBounds.height;
      final sourceRect = Rect.fromLTWH(
        contentRect.left + cropRectInBounds.left * scaleX,
        contentRect.top + cropRectInBounds.top * scaleY,
        cropRectInBounds.width * scaleX,
        cropRectInBounds.height * scaleY,
      );
      unpaddedW = croppedBounds.width.ceil();
      unpaddedH = croppedBounds.height.ceil();
      cropMatrix =
          Matrix4.diagonal3Values(
            unpaddedW / sourceRect.width,
            unpaddedH / sourceRect.height,
            1,
          )..translateByDouble(
            -sourceRect.left,
            -sourceRect.top,
            0,
            1,
          );
    } else {
      unpaddedW = baseWidth;
      unpaddedH = baseHeight;
      cropMatrix = null;
    }

    final outW = unpaddedW + (unpaddedW & 1);
    final outH = unpaddedH + (unpaddedH & 1);

    final builder = ui.SceneBuilder();
    ui.Picture? tempOverlayPicture;
    ui.Scene? scene;

    try {
      if (background.a > 0) {
        builder.addPicture(
          Offset.zero,
          _backgroundPicture(background, outW, outH),
        );
      }
      builder.pushClipRect(
        Rect.fromLTWH(0, 0, unpaddedW.toDouble(), unpaddedH.toDouble()),
        clipBehavior: ui.Clip.hardEdge,
      );
      if (cropMatrix != null) {
        builder.pushTransform(cropMatrix.storage);
      }
      builder.pushClipRect(
        Rect.fromLTWH(0, 0, baseWidth.toDouble(), baseHeight.toDouble()),
        clipBehavior: ui.Clip.hardEdge,
      );
      if (framed) {
        builder
          ..addPicture(Offset.zero, _deviceImagePicture!)
          ..pushClipPath(_screenPath);
      }

      if (useCachedApp) {
        builder.addPicture(Offset.zero, _cachedAppPicture!);
      } else {
        final appScaleX = framed ? contentRect.width / paintBounds.width : 1.0;
        final appScaleY = framed
            ? contentRect.height / paintBounds.height
            : 1.0;
        final appTransform = Matrix4.identity()
          ..translateByDouble(contentRect.left, contentRect.top, 0, 1)
          ..scaleByDouble(appScaleX, appScaleY, 1, 1)
          ..translateByDouble(
            -(paintBounds.left + layerOffset.dx),
            -(paintBounds.top + layerOffset.dy),
            0,
            1,
          );
        builder
          ..pushTransform(appTransform.storage)
          ..addRetained(appEngineLayer)
          ..pop();
      }

      if (overlay != null && !overlay.isEmpty) {
        final mapped = _mapLogicalRect(
          overlay.logicalBounds,
          logicalBounds,
          contentRect,
        );
        if (overlay.engineLayer != null) {
          final ovScaleX = mapped.width / overlay.logicalBounds.width;
          final ovScaleY = mapped.height / overlay.logicalBounds.height;
          final ovTransform = Matrix4.identity()
            ..translateByDouble(mapped.left, mapped.top, 0, 1)
            ..scaleByDouble(ovScaleX, ovScaleY, 1, 1)
            ..translateByDouble(
              -overlay.logicalBounds.left,
              -overlay.logicalBounds.top,
              0,
              1,
            );
          builder
            ..pushTransform(ovTransform.storage)
            ..addRetained(overlay.engineLayer!)
            ..pop();
        } else if (overlay.image != null) {
          final overlayImage = overlay.image!;
          final recorder = ui.PictureRecorder();
          Canvas(recorder).drawImageRect(
            overlayImage,
            imageBounds(overlayImage),
            mapped,
            Paint(),
          );
          tempOverlayPicture = recorder.endRecording();
          builder.addPicture(Offset.zero, tempOverlayPicture);
        }
      }

      if (framed) {
        builder.pop();
      }
      builder.pop();
      if (cropMatrix != null) {
        builder.pop();
      }
      builder.pop();

      scene = builder.build();
      return await scene.toImage(outW, outH);
    } finally {
      scene?.dispose();
      tempOverlayPicture?.dispose();
    }
  }

  /// Maps [rect] from logical view coordinates into [contentRect] using
  /// [logicalBounds].
  Rect _mapLogicalRect(Rect rect, Rect logicalBounds, Rect contentRect) {
    final scaleX = contentRect.width / logicalBounds.width;
    final scaleY = contentRect.height / logicalBounds.height;
    return Rect.fromLTWH(
      contentRect.left + (rect.left - logicalBounds.left) * scaleX,
      contentRect.top + (rect.top - logicalBounds.top) * scaleY,
      rect.width * scaleX,
      rect.height * scaleY,
    );
  }

  /// Releases cached engine resources when recording ends.
  void dispose() {
    _disposeSavedApp();
    _device?.framePainter.removeListener(_markDeviceFrameDirty);
    _deviceImage?.dispose();
    _deviceImage = null;
    _deviceImagePicture?.dispose();
    _deviceImagePicture = null;
    _bgPicture?.dispose();
    _bgPicture = null;
    _lastLayer = null;
    _lastEngineLayer = null;
  }
}
