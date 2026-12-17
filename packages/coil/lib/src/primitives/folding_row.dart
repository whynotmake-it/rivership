import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:coil/src/foundation/motion.dart';
import 'package:coil/src/foundation/theme.dart';
import 'package:coil/src/primitives/presence.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// A row whose [child] lifts above its controls when it no longer fits.
///
/// Give the row a bounded width. If [child] needs more height between the
/// compact controls than the taller control, it moves above them. Even when
/// expanded, only the compact geometry determines whether it fits.
///
/// Expanded alternatives grow and fade in from their outside edge.
/// Each expanded alternative is mounted alongside its compact control.
/// Give them distinct [FocusNode]s and [GlobalKey]s, or omit the alternative
/// to keep the very same control in both layouts.
class CoilFoldingRow extends StatefulWidget {
  /// Creates a folding row.
  const CoilFoldingRow({
    required this.child,
    super.key,
    this.forceExpanded = false,
    this.leading,
    this.trailing,
    this.expandedLeading,
    this.expandedTrailing,
    this.expandedContent,
    this.spacing = 0,
    this.expandedPadding = EdgeInsets.zero,
    this.motion,
  }) : assert(spacing >= 0, 'spacing must be non-negative');

  /// The content that moves between the controls and the row above them.
  ///
  /// Automatic folding requires a child that reports its minimum intrinsic
  /// height at a given width, such as a growing multiline text field.
  final Widget child;

  /// Keep [child] above the controls even when it would fit between them.
  final bool forceExpanded;

  /// The control at the start of the row.
  final Widget? leading;

  /// The control at the end of the row.
  final Widget? trailing;

  /// Replaces [leading] while expanded. Otherwise [leading] stays in place.
  final Widget? expandedLeading;

  /// Replaces [trailing] while expanded. Otherwise [trailing] stays in place.
  final Widget? expandedTrailing;

  /// Rises and fades into the space left between the expanded controls.
  /// Wrap in [Align] to position content within that space.
  final Widget? expandedContent;

  /// Horizontal gap between adjacent slots. The controls take priority
  /// if there's not enough room for both them and the gaps.
  final double spacing;

  /// Insets around [child] only while expanded.
  final EdgeInsetsGeometry expandedPadding;

  /// Overrides the theme's motion tokens for the fold.
  final CoilMotion? motion;

  @override
  State<CoilFoldingRow> createState() => _CoilFoldingRowState();
}

class _CoilFoldingRowState extends State<CoilFoldingRow>
    with SingleFixedTickerProviderStateMixin {
  @override
  Widget build(BuildContext context) => _FoldingLayout(
    row: widget,
    vsync: this,
    direction: Directionality.of(context),
    motion: CoilTheme.motionOf(context, override: widget.motion),
  );
}

// Only the dominant face owns the action, even while both are painted.
Widget _interactive({required bool active, required Widget child}) =>
    IgnorePointer(
      ignoring: !active,
      child: ExcludeFocus(
        excluding: !active,
        child: ExcludeSemantics(excluding: !active, child: child),
      ),
    );

// Keep the compact control measurable, but dormant when replaced.
Widget _compact(Widget? control, Widget? replacement) {
  if (control == null) return const SizedBox.shrink();
  if (replacement == null) return control;
  return LayoutBuilder(
    builder: (context, constraints) {
      final progress = (constraints as _SlotConstraints).progress;
      return _interactive(
        active: progress < .5,
        child: Opacity(
          opacity: 1 - progress,
          child: TickerMode(enabled: progress < 1, child: control),
        ),
      );
    },
  );
}

Widget _expanded(Widget? child, {AlignmentDirectional? edge}) {
  if (child == null) return const SizedBox.shrink();
  return LayoutBuilder(
    builder: (context, constraints) {
      final progress = (constraints as _SlotConstraints).progress;
      if (progress == 0) return const SizedBox.shrink();
      return _interactive(
        active: progress >= .5,
        child: CoilBlurFade(
          presence: AlwaysStoppedAnimation(progress),
          alignment: edge ?? AlignmentDirectional.centerStart,
          offset: edge == null ? const Offset(0, 6) : Offset.zero,
          scale: edge == null ? .94 : .82,
          child: child,
        ),
      );
    },
  );
}

class _FoldingLayout extends MultiChildRenderObjectWidget {
  _FoldingLayout({
    required this.row,
    required this.vsync,
    required this.direction,
    required this.motion,
  }) : super(
         children: [
           _compact(row.leading, row.expandedLeading),
           _compact(row.trailing, row.expandedTrailing),
           _expanded(
             row.expandedLeading,
             edge: AlignmentDirectional.centerStart,
           ),
           _expanded(
             row.expandedTrailing,
             edge: AlignmentDirectional.centerEnd,
           ),
           _expanded(row.expandedContent),
           ClipRect(
             clipper: const _HorizontalClipper(),
             child: _FoldViewport(direction: direction, child: row.child),
           ),
         ],
       );

  final CoilFoldingRow row;
  final TickerProvider vsync;
  final TextDirection direction;
  final CoilMotion motion;

  @override
  _RenderFoldingRow createRenderObject(BuildContext context) =>
      _RenderFoldingRow(this);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderFoldingRow renderObject,
  ) {
    renderObject
      ..layoutWidget = this
      ..markNeedsLayout();
  }
}

// Unlike LayoutBuilder, RenderShiftedBox lets the row ask for the child's
// intrinsic height before layout. Only the viewport slides; the child gets
// its destination width immediately and doesn't rewrap on every tick.
class _FoldViewport extends SingleChildRenderObjectWidget {
  const _FoldViewport({required this.direction, required super.child});

  final TextDirection direction;

  @override
  _RenderFoldViewport createRenderObject(BuildContext context) =>
      _RenderFoldViewport(direction);

  @override
  void updateRenderObject(BuildContext context, _RenderFoldViewport box) {
    if (box.direction == direction) return;
    box
      ..direction = direction
      ..markNeedsLayout();
  }
}

class _RenderFoldViewport extends RenderShiftedBox {
  _RenderFoldViewport(this.direction) : super(null);

  TextDirection direction;

  @override
  void performLayout() {
    final width = (constraints as _SlotConstraints).childWidth!;
    final content = child!
      ..layout(
        constraints.copyWith(minWidth: width, maxWidth: width),
        parentUsesSize: true,
      );
    size = constraints.constrain(content.size);
    final dx = direction == TextDirection.rtl ? size.width - width : 0.0;
    (content.parentData! as BoxParentData).offset = Offset(dx, 0);
  }
}

// Protect the controls during the slide, allowing a full child height of
// vertical bleed on either side. Rect.largest can blank text at 2× raster.
class _HorizontalClipper extends CustomClipper<Rect> {
  const _HorizontalClipper();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, -size.height, size.width, 2 * size.height);

  @override
  bool shouldReclip(_HorizontalClipper oldClipper) => false;
}

class _SlotConstraints extends BoxConstraints {
  const _SlotConstraints({
    required super.maxWidth,
    required super.maxHeight,
    super.minWidth,
    this.progress = 0,
    this.childWidth,
  });

  final double progress;
  final double? childWidth;

  @override
  bool operator ==(Object other) =>
      other is _SlotConstraints &&
      super == other &&
      progress == other.progress &&
      childWidth == other.childWidth;

  @override
  int get hashCode => Object.hash(super.hashCode, progress, childWidth);
}

class _Data extends ContainerBoxParentData<RenderBox> {}

class _RenderFoldingRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Data>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Data> {
  _RenderFoldingRow(this.layoutWidget);

  _FoldingLayout layoutWidget;
  SingleMotionController? _fold;
  bool? _expanded;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Data) child.parentData = _Data();
  }

  @override
  void dispose() {
    _fold?.dispose();
    super.dispose();
  }

  // The target is known only after layout of the compact controls. Listen
  // for future ticks, not the synchronous value change of an instant motion.
  double _progress(bool expanded) {
    final target = expanded ? 1.0 : 0.0;
    final tokens = layoutWidget.motion;
    final motion = expanded ? tokens.standard : tokens.standardExit;
    final fold = _fold ??= SingleMotionController(
      vsync: layoutWidget.vsync,
      motion: motion,
      initialValue: target,
      debugLabel: 'CoilFoldingRow',
    );
    if (_expanded != expanded || fold.motion != motion) {
      fold
        ..removeListener(markNeedsLayout)
        ..motion = motion;
      if (_expanded != null && _expanded != expanded) fold.animateTo(target);
      _expanded = expanded;
      fold.addListener(markNeedsLayout);
    }
    return fold.value.clamp(0.0, 1.0);
  }

  // One playhead in either direction: lift the child first, open the edges
  // as it clears them, then bring the middle up just behind the edges.
  static const _rise = Interval(0, .48, curve: Curves.easeOutQuad);
  static const _edges = Interval(.28, 1);
  static const _slide = Interval(.35, 1);
  static const _middle = Interval(.36, 1);

  @override
  void performLayout() {
    assert(constraints.hasBoundedWidth, 'CoilFoldingRow needs a bounded width');
    final row = layoutWidget.row;
    final width = constraints.maxWidth;
    final [leading, trailing, wideLeading, wideTrailing, extra, viewport] =
        getChildrenAsList();

    void control(
      RenderBox box,
      double room,
      double progress, {
      bool fill = false,
    }) {
      box.layout(
        _SlotConstraints(
          minWidth: fill ? math.max(0, room) : 0,
          maxWidth: math.max(0, room),
          maxHeight: constraints.maxHeight,
          progress: progress,
        ),
        parentUsesSize: true,
      );
    }

    void compact(double progress) {
      control(leading, width, row.expandedLeading == null ? 0 : progress);
      control(
        trailing,
        width - leading.size.width,
        row.expandedTrailing == null ? 0 : progress,
      );
    }

    final current = _edges.transform((_fold?.value ?? 0).clamp(0.0, 1.0));
    compact(current);
    final start = leading.size.width + (row.leading == null ? 0 : row.spacing);
    final end = trailing.size.width + (row.trailing == null ? 0 : row.spacing);
    final inlineWidth = math.max<double>(0, width - start - end);
    final compactHeight = math.max(leading.size.height, trailing.size.height);
    final expanded =
        row.forceExpanded ||
        inlineWidth == 0 ||
        viewport.getMinIntrinsicHeight(inlineWidth) > compactHeight;
    final t = _progress(expanded);
    final rise = _rise.transform(t);
    final slide = _slide.transform(t);
    final edges = _edges.transform(t);
    // Initial layout or an instant motion can change the playhead right now.
    if (current != edges) compact(edges);
    final hasStart = row.leading != null || row.expandedLeading != null;
    final hasEnd = row.trailing != null || row.expandedTrailing != null;
    final gaps = row.expandedContent != null
        ? (hasStart ? 1 : 0) + (hasEnd ? 1 : 0)
        : (hasStart && hasEnd ? 1 : 0);
    // Reserve the opposite control's compact touch target before letting a
    // label grow. The trailing alternative gets the remaining width.
    final room = math.max(
      leading.size.width + trailing.size.width,
      width - gaps * row.spacing,
    );
    control(wideLeading, room - trailing.size.width, edges);
    final first = edges > 0 && row.expandedLeading != null
        ? wideLeading
        : leading;
    control(wideTrailing, room - first.size.width, edges);
    final last = edges > 0 && row.expandedTrailing != null
        ? wideTrailing
        : trailing;
    final free = room - first.size.width - last.size.width;
    final middle = free > 0 ? _middle.transform(t) : 0.0;
    control(extra, free, middle, fill: true);
    final sides = lerpDouble(
      compactHeight,
      math.max(first.size.height, last.size.height),
      edges,
    )!;
    final toolbar = math.max(
      sides,
      lerpDouble(sides, extra.size.height, middle)!,
    );

    final direction = layoutWidget.direction;
    final padding = row.expandedPadding.resolve(direction);
    final ltr = direction == TextDirection.ltr;
    final inset = lerpDouble(start, ltr ? padding.left : padding.right, slide)!;
    final fullWidth = math.max<double>(0, width - padding.horizontal);
    final viewWidth = lerpDouble(inlineWidth, fullWidth, slide)!;
    viewport.layout(
      _SlotConstraints(
        minWidth: viewWidth,
        maxWidth: viewWidth,
        maxHeight: math.max(
          0,
          constraints.maxHeight - (toolbar + padding.vertical) * rise,
        ),
        childWidth: expanded ? fullWidth : inlineWidth,
      ),
      parentUsesSize: true,
    );
    final height = viewport.size.height;
    final center = math.max(0, (toolbar - height) / 2);
    final below = lerpDouble(center, toolbar + padding.bottom, rise)!;
    final above = lerpDouble(center, padding.top, t)!;
    size = constraints.constrain(Size(width, above + height + below));

    void place(RenderBox box, double x, double y) {
      (box.parentData! as _Data).offset = Offset(
        ltr ? x : width - x - box.size.width,
        y,
      );
    }

    void action(RenderBox box, double x) =>
        place(box, x, size.height - (toolbar + box.size.height) / 2);

    action(leading, 0);
    action(trailing, width - trailing.size.width);
    action(wideLeading, 0);
    action(wideTrailing, width - wideTrailing.size.width);
    action(extra, first.size.width + (hasStart ? row.spacing : 0));
    place(viewport, inset, size.height - below - height);
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
