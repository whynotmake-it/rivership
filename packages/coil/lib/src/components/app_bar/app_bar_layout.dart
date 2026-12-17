import 'dart:math' as math;

import 'package:coil/foundation.dart';
import 'package:coil/primitives.dart';
import 'package:coil/src/components/app_bar/app_bar_style.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// A toolbar that takes its height from the controls and heading, rather
/// than requiring a fixed extent. The same children stay mounted when the
/// heading moves down, so a resize never costs an action its focus.
class AppBarLayout extends MultiChildRenderObjectWidget {
  /// Creates the slots in reading order.
  AppBarLayout({
    required Widget? leading,
    required Widget heading,
    required Widget? subtitle,
    required Widget? actions,
    required this.centered,
    required this.gap,
    required this.titleInset,
    required this.padding,
    required this.minHeight,
    required this.compactScale,
    required this.progress,
    super.key,
  }) : super(
         children: [
           leading ?? const SizedBox.shrink(),
           _headingBlock(heading, subtitle, compactScale, progress, centered),
           actions ?? const SizedBox.shrink(),
         ],
       );

  /// Resolved control padding and safe area.
  final EdgeInsets padding;

  /// Minimum control row height.
  final double minHeight;

  /// Scale of the compact endpoint, null for a compact-only bar.
  final double? compactScale;

  /// Scroll progress from fully open to pinned.
  final double progress;

  // Both lines shrink about one origin. At halfway they switch from the
  // page gutter to the toolbar. Fade through that handoff only in motion:
  // a wheel, a short page or a programmatic scroll can rest anywhere.
  static Widget _headingBlock(
    Widget heading,
    Widget? subtitle,
    double? compactScale,
    double progress,
    bool centered,
  ) {
    final expanded = compactScale != null && progress < 0.5;
    final scale = expanded ? 1.0 : compactScale ?? 1.0;
    final block = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: !expanded && centered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Align(
          widthFactor: scale,
          heightFactor: scale,
          child: Transform.scale(
            scale: scale,
            child: _HeadingLine(subtitle: false, child: heading),
          ),
        ),
        if (subtitle != null) _HeadingLine(subtitle: true, child: subtitle),
      ],
    );
    if (compactScale == null) return block;
    final presence = Curves.easeOut.transform((2 * progress - 1).abs());
    return Builder(
      builder: (context) => ValueListenableBuilder(
        valueListenable: Scrollable.of(context).position.isScrollingNotifier,
        child: block,
        builder: (context, scrolling, child) {
          final alignment = expanded
              ? AlignmentDirectional.topStart
              : centered
              ? Alignment.center
              : AlignmentDirectional.centerStart;
          final scale = expanded ? 0.82 : 0.9;
          return CoilBlurFade(
            presence: AlwaysStoppedAnimation(scrolling ? presence : 1),
            alignment: alignment,
            scale: scale,
            child: child!,
          );
        },
      ),
    );
  }

  /// Center relative to the whole bar, not the space between buttons.
  final bool centered;

  /// Minimum separation of controls and text.
  final double gap;

  /// Text inset on an edge with no button.
  final double titleInset;

  _Geometry _geometry(BuildContext context) => (
    centered: centered,
    gap: gap,
    inset: titleInset,
    padding: padding,
    minHeight: minHeight,
    compactScale: compactScale,
    progress: progress,
    direction: Directionality.of(context),
  );

  @override
  RenderBox createRenderObject(BuildContext context) =>
      _RenderAppBar(_geometry(context));

  @override
  void updateRenderObject(BuildContext context, RenderBox renderObject) {
    (renderObject as _RenderAppBar).updateGeometry(_geometry(context));
  }
}

typedef _Geometry = ({
  bool centered,
  double gap,
  double inset,
  EdgeInsets padding,
  double minHeight,
  double? compactScale,
  double progress,
  TextDirection direction,
});

class _ParentData extends ContainerBoxParentData<RenderBox> {}

// Keep both natural line sizes available to the toolbar even when their
// common transition is showing the compact endpoint.
class _HeadingLine extends SingleChildRenderObjectWidget {
  const _HeadingLine({required this.subtitle, required super.child});

  final bool subtitle;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHeadingLine(subtitle: subtitle);
}

class _RenderHeadingLine extends RenderProxyBox {
  _RenderHeadingLine({required this.subtitle});

  final bool subtitle;
  _RenderAppBar? _bar;
  late Size naturalSize;

  @override
  void performLayout() {
    super.performLayout();
    // Read the real measurement, including for titles such as LayoutBuilder
    // which can't provide a dry layout.
    naturalSize = size;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var node = parent;
    while (node != null && node is! _RenderAppBar) {
      node = node.parent;
    }
    _bar = node as _RenderAppBar?;
    if (subtitle) {
      _bar?._caption = this;
    } else {
      _bar?._title = this;
    }
  }

  @override
  void detach() {
    if (_bar?._title == this) _bar?._title = null;
    if (_bar?._caption == this) _bar?._caption = null;
    _bar = null;
    super.detach();
  }
}

class _RenderAppBar extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ParentData> {
  _RenderAppBar(this._geometry);

  double pinnedHeight = 0;

  _RenderHeadingLine? _title;
  _RenderHeadingLine? _caption;

  _Geometry _geometry;
  void updateGeometry(_Geometry value) {
    if (_geometry == value) return;
    _geometry = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ParentData) child.parentData = _ParentData();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layout(constraints, ChildLayoutHelper.dryLayoutChild);

  @override
  void performLayout() {
    size = _layout(constraints, ChildLayoutHelper.layoutChild, place: true);
  }

  Size _layout(
    BoxConstraints constraints,
    ChildLayouter measure, {
    bool place = false,
  }) {
    final leading = firstChild!;
    final heading = childAfter(leading)!;
    final actions = lastChild!;
    final (
      :centered,
      :gap,
      :inset,
      :direction,
      :padding,
      :minHeight,
      :compactScale,
      :progress,
    ) = _geometry;
    final width = math.max<double>(
      0,
      constraints.maxWidth - padding.horizontal,
    );
    assert(width.isFinite, 'CoilAppBar needs a bounded width.');
    final lead = measure(leading, BoxConstraints(maxWidth: width));
    final trail = measure(
      actions,
      BoxConstraints(maxWidth: width - lead.width),
    );
    final line = BoxConstraints(maxWidth: math.max(0, width - 2 * inset));
    final block = measure(heading, line);
    Size? measured(_RenderHeadingLine? child) =>
        place ? child?.naturalSize : child?.getDryLayout(line);
    final text = measured(_title) ?? block;
    final sub = measured(_caption) ?? Size.zero;
    final large = compactScale != null;
    final compact = text * (compactScale ?? 1);
    final groupWidth = math.max(compact.width, sub.width);
    final groupHeight = compact.height + sub.height;

    // Measure against the full line first. Narrowing the heading before
    // this decision would hide the overflow behind its own ellipsis.
    final start = lead.width == 0 ? inset : lead.width + gap;
    final end = trail.width == 0 ? inset : trail.width + gap;
    final stacked = start + groupWidth + end > width;
    final controls = math.max(minHeight, math.max(lead.height, trail.height));
    final row = stacked ? controls : math.max(controls, groupHeight);
    final pinned = row + (stacked ? gap + groupHeight : 0);
    final height = large
        ? math.max(pinned, row + gap + text.height + sub.height)
        : pinned;
    final size = constraints.constrain(
      Size(constraints.maxWidth, height + padding.vertical),
    );
    if (!place) return size;

    pinnedHeight = pinned + padding.vertical;
    void put(RenderBox child, Size box, double x, double y) {
      (child.parentData! as _ParentData).offset = Offset(
        padding.left +
            (direction == TextDirection.rtl ? width - x - box.width : x),
        padding.top + y,
      );
    }

    put(leading, lead, 0, (row - lead.height) / 2);
    put(actions, trail, width - trail.width, (row - trail.height) / 2);
    final anchor = stacked ? inset : start;
    final center = (width - groupWidth) / 2;
    final x = !centered
        ? anchor
        : stacked
        ? center
        : center
              .clamp(start, math.max(start, width - end - groupWidth))
              .toDouble();
    final y = stacked ? row + gap : (row - groupHeight) / 2;
    if (large && progress < 0.5) {
      put(heading, block, inset, row + gap - progress * (height - pinned));
    } else {
      put(heading, block, x, y);
    }
    return size;
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Pins a measured toolbar. Its scroll extent stays constant even as the
/// visible height changes. No prototype widgets or duplicate headings.
class AppBarSliver extends StatefulWidget {
  /// Creates the sliver.
  const AppBarSliver({
    required this.color,
    required this.fadeExtent,
    required this.snap,
    required this.layout,
    super.key,
  });

  /// The ambient surface.
  final Color color;

  /// Distance over which the list disappears.
  final double fadeExtent;

  /// Whether to settle a partially collapsed bar after a drag.
  final bool snap;

  /// Builds the toolbar for the current fraction of its measured travel.
  final AppBarLayout Function(double progress) layout;

  @override
  State<AppBarSliver> createState() => _AppBarSliverState();
}

class _AppBarSliverState extends State<AppBarSliver> {
  double? _travel;

  double _progress(double offset) => switch (_travel) {
    null => offset == 0 ? 0 : 1,
    final travel when travel > 0 => (offset / travel).clamp(0.0, 1.0),
    _ => 1,
  };

  // Only a new measurement (e.g. text scaling) can need another frame.
  // Ordinary scrolling drives the transition in the same layout pass.
  void _measured(double travel, double offset) {
    if (_travel == travel) return;
    final before = _progress(offset);
    _travel = travel;
    if (before == _progress(offset)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) => _PinnedBar(
      color: widget.color,
      fadeExtent: widget.fadeExtent,
      snap: widget.snap,
      onMeasured: _measured,
      child: widget.layout(_progress(constraints.scrollOffset)),
    ),
  );
}

class _PinnedBar extends SingleChildRenderObjectWidget {
  const _PinnedBar({
    required this.color,
    required this.fadeExtent,
    required this.snap,
    required this.onMeasured,
    required super.child,
  });

  final Color color;
  final double fadeExtent;
  final bool snap;
  final void Function(double, double) onMeasured;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderAppBarSliver(
        color,
        fadeExtent,
        CoilTheme.of(context).colors.border,
        onMeasured,
      )..configureSnap(
        snap ? Scrollable.of(context).position : null,
        CoilTheme.motionOf(context).gentle,
      );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderAppBarSliver)
      ..onMeasured = onMeasured
      ..updateSurface(color, fadeExtent, CoilTheme.of(context).colors.border)
      ..configureSnap(
        snap ? Scrollable.of(context).position : null,
        CoilTheme.motionOf(context).gentle,
      );
  }
}

class _RenderAppBarSliver extends RenderSliverSingleBoxAdapter {
  _RenderAppBarSliver(
    this._color,
    this._fadeExtent,
    this._divider,
    this.onMeasured,
  );

  void Function(double, double) onMeasured;
  Color _color;
  double _fadeExtent;
  Color _divider;
  double _edgeStrength = 0;
  double _visible = 0;
  ScrollPosition? _position;
  bool _startedIdle = false;
  late Motion _snapMotion;

  void configureSnap(ScrollPosition? position, Motion motion) {
    _snapMotion = motion;
    if (_position == position) return;
    _position?.isScrollingNotifier.removeListener(_onScroll);
    _position = position;
    _startedIdle = false;
    position?.isScrollingNotifier.addListener(_onScroll);
  }

  @override
  void dispose() {
    _position?.isScrollingNotifier.removeListener(_onScroll);
    super.dispose();
  }

  // A drag starts idle and acquires a user direction as the finger moves.
  // Wheel ticks already have a direction at start; driven scrolls stay idle.
  void _onScroll() {
    final position = _position!;
    if (position.isScrollingNotifier.value) {
      _startedIdle = position.userScrollDirection == ScrollDirection.idle;
      return;
    }
    if (!attached ||
        !_startedIdle ||
        position.userScrollDirection == ScrollDirection.idle) {
      return;
    }
    final at = position.pixels;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!attached ||
          position != _position ||
          position.pixels != at ||
          position.isScrollingNotifier.value ||
          position.outOfRange) {
        return;
      }
      final bar = child! as _RenderAppBar;
      final start = constraints.precedingScrollExtent;
      final end = start + bar.size.height - bar.pinnedHeight;
      if (at <= start || at >= end || end > position.maxScrollExtent) return;
      final target = at - start < end - at ? start : end;
      if ((target - at).abs() <=
          position.physics.toleranceFor(position).distance) {
        return;
      }
      CoilScrollSpring.scrollPositionTo(position, target, _snapMotion);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void updateSurface(Color color, double fadeExtent, Color divider) {
    if (_color == color && _fadeExtent == fadeExtent && _divider == divider) {
      return;
    }
    _color = color;
    _divider = divider;
    _fadeExtent = fadeExtent;
    markNeedsLayout();
  }

  @override
  double childMainAxisPosition(RenderObject child) => 0;

  @override
  void performLayout() {
    final c = constraints;
    assert(
      c.axisDirection == AxisDirection.down,
      'Use a vertical scroll view.',
    );
    final bar = (child! as _RenderAppBar)
      ..layout(
        BoxConstraints.tightFor(width: c.crossAxisExtent),
        parentUsesSize: true,
      );
    final height = bar.size.height;
    final travel = height - bar.pinnedHeight;
    onMeasured(travel, c.scrollOffset);
    _visible = math.max(bar.pinnedHeight, height - c.scrollOffset);
    final remaining = c.remainingPaintExtent;
    final layout = (height - c.scrollOffset).clamp(0.0, remaining);
    // Keep the first line readable at the snap. As content passes under
    // the controls, build coverage independently of the safe area.
    final collapse = travel > 0
        ? (c.scrollOffset / travel).clamp(0.0, 1.0)
        : 0.0;
    const coverDistance = 16.0;
    final under = ((c.scrollOffset - travel) / coverDistance).clamp(0.0, 1.0);
    final atSnap = travel > 0 ? 0.4 : 0.0;
    const atEdge = 0.72;
    final coverage = Curves.easeOutCubic.transform(under);
    // A divider marks content behind the bar, not the title collapsing.
    _edgeStrength = _fadeExtent == 0
        ? coverage
        : atSnap * collapse + (atEdge - atSnap) * coverage;
    final reach = _edgeStrength == 0 ? 0.0 : _fadeExtent;
    geometry = SliverGeometry(
      scrollExtent: height,
      paintOrigin: c.overlap,
      paintExtent: math.max(layout, math.min(_visible + reach, remaining)),
      hitTestExtent: math.min(_visible, remaining),
      layoutExtent: layout,
      maxPaintExtent: height + _fadeExtent,
      maxScrollObstructionExtent: bar.pinnedHeight,
      cacheExtent: calculateCacheOffset(c, from: 0, to: height),
      hasVisualOverflow: true,
    );
  }

  // Don't let a tap through to an obscured row. The gradient itself lies
  // outside hitTestExtent, so the first visible row remains interactive.
  @override
  bool hitTestSelf({
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) => true;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..explicitChildNodes = true
      ..addTagForChildren(RenderViewport.excludeFromScrolling);
  }

  // The list keeps repainting after the bar pins. Reuse its shader until
  // the surface, coverage or actual paint coordinates change.
  (Rect, double, double, Color, double)? _fadeKey;
  final _fadePaint = Paint();

  Paint _fade(Rect bounds, double inset) {
    final key = (bounds, inset, _visible, _color, _edgeStrength);
    if (_fadeKey != key) {
      final edge = _color.withValues(alpha: _color.a * _edgeStrength);
      final seam = _visible / bounds.height;
      final head = coilEasedGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        from: _color,
        to: edge,
        start: (_visible - inset) / bounds.height,
        stop: seam,
        curve: Curves.easeInCubic,
      );
      final tail = coilEasedGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        from: edge,
        to: _color.withValues(alpha: 0),
        start: seam,
        curve: CoilAppBarStyle.fadeCurve,
        steps: 32,
      );
      _fadePaint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [...head.colors, ...tail.colors.skip(1)],
        stops: [...head.stops!, ...tail.stops!.skip(1)],
      ).createShader(bounds);
      _fadeKey = key;
    }
    return _fadePaint;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final bar = child! as _RenderAppBar;
    final width = bar.size.width;
    final height = _visible;
    if (_fadeExtent == 0 || _edgeStrength == 0) {
      final bounds = offset & Size(width, height);
      context.canvas.drawRect(bounds, Paint()..color = _color);
      if (_edgeStrength > 0) {
        Border(
          bottom: BorderSide(
            width: 0.5,
            color: _divider.withValues(alpha: _divider.a * _edgeStrength),
          ),
        ).paint(context.canvas, bounds);
      }
    } else {
      // Start the fade INSIDE the toolbar. An opaque fill down to its
      // bottom would hide the underlap, however long the tail below it.
      final inset = math.min(bar._geometry.minHeight / 2, _fadeExtent / 4);
      final bounds = offset & Size(width, height + _fadeExtent);
      context.canvas.drawRect(bounds, _fade(bounds, inset));
    }
    context.paintChild(bar, offset);
  }
}
