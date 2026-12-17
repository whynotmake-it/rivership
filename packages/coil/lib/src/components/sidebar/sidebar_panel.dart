/// @docImport 'package:coil/kbd.dart';
/// @docImport 'package:coil/src/components/sidebar/sidebar_menu.dart';
library;

import 'dart:async';

import 'package:coil/foundation.dart';
import 'package:coil/primitives.dart';
import 'package:coil/scroll_area.dart';
import 'package:coil/src/components/sidebar/sidebar_scaffold.dart';
import 'package:coil/src/components/sidebar/sidebar_scope.dart';
import 'package:coil/src/components/sidebar/sidebar_style.dart';
import 'package:coil/src/components/sidebar/sidebar_text.dart';
import 'package:coil/tooltip.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// The sidebar's row height per tier and size: 32 / 28 on pointer, 44 / 36 on
/// touch.
///
/// Heights are minimums.
double coilSidebarRowHeight(CoilMetrics metrics) =>
    switch ((metrics.tier, metrics.size)) {
      (CoilTier.pointer, CoilSize.regular) => 32,
      (CoilTier.pointer, CoilSize.compact) => 28,
      (CoilTier.touch, CoilSize.regular) => 44,
      (CoilTier.touch, CoilSize.compact) => 36,
    };

/// The space between a trailing 24 box and the row's end, so every action,
/// badge and chevron in the sidebar shares one axis.
const double _trailingInset = 6;

CoilSidebarStyle _styleOf(BuildContext context, CoilSidebarStyle? style) =>
    CoilSidebarStyle.fallback(
      CoilTheme.of(context),
      CoilTheme.metricsOf(context),
    ).merge(CoilTheme.styleOf<CoilSidebarStyle>(context)).merge(style);

/// The sidebar's panel: a [header], scrolling [children] and a [footer].
///
/// The header and footer stay put while the children scroll, with edge
/// fades. Stack the header's or footer's parts in a [Column] (each on its
/// own row, actions as menu rows) or a [CoilSidebarBar] (the primary part
/// with icon actions beside it).
///
/// Sibling [CoilSidebarGroup]s and [CoilSidebarMenu]s share one gliding hover
/// highlight and cross-group selection. Gaps, static headings and separators
/// belong to the nearest row. To use direct hits and narrow seams only:
///
/// ```dart
/// CoilHoverScope(
///   nearest: false,
///   child: CoilSidebar(children: groups),
/// )
/// ```
class CoilSidebar extends StatelessWidget {
  /// Creates a sidebar panel.
  const CoilSidebar({
    required this.children,
    super.key,
    this.header,
    this.footer,
    this.semanticLabel,
    this.style,
  });

  /// Above the scrolling content, such as a workspace switcher.
  final Widget? header;

  /// The groups, usually [CoilSidebarGroup]s.
  final List<Widget> children;

  /// Below the scrolling content, such as callouts and the signed-in user.
  final Widget? footer;

  /// Names the sidebar for screen readers and makes it a navigation landmark.
  ///
  /// Each sidebar on screen needs its own name.
  final String? semanticLabel;

  /// Overrides the theme's sidebar style.
  final CoilSidebarStyle? style;

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    final metrics = CoilTheme.metricsOf(context);
    final motion = CoilTheme.motionOf(context);
    final look = _styleOf(context, style);
    final scope = CoilSidebarScope.maybeOf(context);
    final left = scope?.physicalLeft ?? true;
    final padding = EdgeInsets.all(look.padding!);
    final radius = theme.shape.radii(metrics.tier).item;
    final styledMotions =
        (CoilTheme.styleOf<CoilSidebarStyle>(context)?.merge(style) ?? style)
            ?.motions;
    final glideMotion = CoilTheme.trackMotionOf(
      context,
      CoilSidebarTrack.highlight,
      instance: null,
      styled: styledMotions,
      token: motion.quick,
    );
    final selectionMotion = CoilTheme.trackMotionOf(
      context,
      CoilSidebarTrack.selection,
      instance: null,
      styled: styledMotions,
      token: motion.standard,
    );
    Widget hoverRegion(Widget child) => _SidebarRegion(
      radius: radius,
      glideMotion: glideMotion,
      selectionMotion: selectionMotion,
      child: child,
    );
    return Semantics(
      role: semanticLabel == null ? null : SemanticsRole.navigation,
      label: semanticLabel,
      container: true,
      explicitChildNodes: true,
      // Scrolled rows can lie geometrically above the header or below
      // the page. Tab still walks the sidebar as one column.
      child: FocusTraversalGroup(
        policy: WidgetOrderTraversalPolicy(),
        child: SafeArea(
          left: left,
          right: !left,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (header case final header?)
                Padding(padding: padding, child: hoverRegion(header)),
              Expanded(
                child: CoilScrollArea(
                  child: SingleChildScrollView(
                    child: hoverRegion(
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ),
                    ),
                  ),
                ),
              ),
              if (footer case final footer?)
                Padding(padding: padding, child: hoverRegion(footer)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Coordinates shared selection fills and the keyboard focus ring across
/// sibling `CoilSidebarMenu`s inside one [CoilSidebar] region.
abstract interface class CoilSidebarMenuHost {
  /// The nearest sidebar menu host, if [context] is inside a [CoilSidebar].
  static CoilSidebarMenuHost? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_SidebarRegionScope>()?.host;

  /// Whether [context] sits inside a collapsed [CoilSidebarGroup].
  static bool isGroupCollapsed(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_SidebarGroupVisibility>()
          ?.collapsed ??
      false;

  /// Reports [menu]'s current selected and focused target IDs for this build.
  void report(
    Object menu, {
    required int? top,
    required int? nested,
    required int? focused,
  });

  /// Removes [menu]'s report when it unmounts or leaves this host.
  void unregister(Object menu);
}

@immutable
class _MenuReport {
  const _MenuReport({
    required this.top,
    required this.nested,
    required this.focused,
  });

  final int? top;
  final int? nested;
  final int? focused;

  @override
  bool operator ==(Object other) =>
      other is _MenuReport &&
      other.top == top &&
      other.nested == nested &&
      other.focused == focused;

  @override
  int get hashCode => Object.hash(top, nested, focused);
}

class _HighlightSlot {
  _HighlightSlot(this.key, this.target);

  final int key;
  int? target;
}

class _SidebarRegion extends StatefulWidget {
  const _SidebarRegion({
    required this.radius,
    required this.glideMotion,
    required this.selectionMotion,
    required this.child,
  });

  final double radius;
  final Motion glideMotion;
  final Motion selectionMotion;
  final Widget child;

  @override
  State<_SidebarRegion> createState() => _SidebarRegionState();
}

class _SidebarRegionState extends State<_SidebarRegion>
    implements CoilSidebarMenuHost {
  final _reports = <Object, _MenuReport>{};
  final _topSlots = <_HighlightSlot>[];
  final _nestedSlots = <_HighlightSlot>[];
  int _nextSlotKey = 0;
  int? _focusedTarget;
  bool _reconcileScheduled = false;

  @override
  void report(
    Object menu, {
    required int? top,
    required int? nested,
    required int? focused,
  }) {
    final next = _MenuReport(top: top, nested: nested, focused: focused);
    if (_reports[menu] == next) return;
    _reports[menu] = next;
    _scheduleReconcile();
  }

  @override
  void unregister(Object menu) {
    if (_reports.remove(menu) != null) _scheduleReconcile();
  }

  void _scheduleReconcile() {
    if (_reconcileScheduled) return;
    _reconcileScheduled = true;
    scheduleMicrotask(_reconcile);
  }

  void _reconcile() {
    _reconcileScheduled = false;
    if (!mounted) return;
    final nextTop = <int>{for (final r in _reports.values) ?r.top};
    final nextNested = <int>{for (final r in _reports.values) ?r.nested};
    final nextFocused = _reports.values
        .map((r) => r.focused)
        .nonNulls
        .firstOrNull;
    final topChanged = _syncSlots(_topSlots, nextTop);
    final nestedChanged = _syncSlots(_nestedSlots, nextNested);
    final focusChanged = nextFocused != _focusedTarget;
    if (topChanged || nestedChanged || focusChanged) {
      setState(() => _focusedTarget = nextFocused);
    }
  }

  bool _syncSlots(List<_HighlightSlot> slots, Set<int> next) {
    var changed = false;
    final assigned = <int>{};
    final vacatedActive = <_HighlightSlot>[];
    final vacatedIdle = <_HighlightSlot>[];
    for (final slot in slots) {
      final current = slot.target;
      if (current != null && next.contains(current)) {
        assigned.add(current);
      } else if (current != null) {
        vacatedActive.add(slot);
      } else {
        vacatedIdle.add(slot);
      }
    }
    final unassigned = next.difference(assigned);
    for (final id in unassigned) {
      if (vacatedActive.isNotEmpty) {
        // Reuse a slot that just vacated so selection glides across groups.
        vacatedActive.removeAt(0).target = id;
      } else if (vacatedIdle.isNotEmpty) {
        vacatedIdle.removeAt(0).target = id;
      } else {
        slots.add(_HighlightSlot(_nextSlotKey++, id));
      }
      changed = true;
    }
    for (final slot in vacatedActive) {
      slot.target = null;
      changed = true;
    }
    return changed;
  }

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    final colors = theme.colors;
    final motion = CoilTheme.motionOf(context);
    final decoration = ShapeDecoration(
      color: colors.selection.fill,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(widget.radius),
      ),
    );
    CoilHighlight selection(String label, int? target) => CoilHighlight(
      key: ValueKey(label),
      debugLabel: label,
      target: target,
      fadeIn: false,
      motion: widget.selectionMotion,
      exitMotion: motion.fadeExit,
      exitTravelMotion: widget.selectionMotion,
      fade: motion.fade,
      decoration: decoration,
    );
    return _SidebarRegionScope(
      host: this,
      child: CoilHoverRegion(
        nearest: CoilHoverScope.maybeNearestOf(context) ?? true,
        followFocus: false,
        child: CoilHoverHighlight(
          radius: widget.radius,
          glideMotion: widget.glideMotion,
          background: [
            for (final slot in _topSlots)
              selection('CoilSidebar.selected.${slot.key}', slot.target),
            for (final slot in _nestedSlots)
              selection('CoilSidebar.selectedNested.${slot.key}', slot.target),
          ],
          foreground: [
            CoilHighlight(
              key: const ValueKey('CoilSidebar.ring'),
              debugLabel: 'CoilSidebar.ring',
              target: _focusedTarget,
              fadeIn: false,
              motion: motion.quick,
              exitMotion: motion.fadeExit,
              exitTravelMotion: motion.quick,
              fade: motion.fade,
              inflate: theme.focusRing.extent,
              decoration: theme.focusRing.decorationAround(
                colors,
                radius: widget.radius,
              ),
            ),
          ],
          child: widget.child,
        ),
      ),
    );
  }
}

class _SidebarRegionScope extends InheritedWidget {
  const _SidebarRegionScope({required this.host, required super.child});

  final CoilSidebarMenuHost host;

  @override
  bool updateShouldNotify(_SidebarRegionScope oldWidget) =>
      oldWidget.host != host;
}

class _SidebarGroupVisibility extends InheritedWidget {
  const _SidebarGroupVisibility({
    required this.collapsed,
    required super.child,
  });

  final bool collapsed;

  @override
  bool updateShouldNotify(_SidebarGroupVisibility oldWidget) =>
      oldWidget.collapsed != collapsed;
}

/// A header or footer row: the [primary] part, such as a workspace switcher
/// or the user's menu, with [actions] beside it on the sidebar's trailing
/// action axis.
class CoilSidebarBar extends StatelessWidget {
  /// Creates a bar.
  const CoilSidebarBar({
    required this.primary,
    super.key,
    this.actions = const [],
    this.style,
  });

  /// The main part; it takes the width the actions leave.
  final Widget primary;

  /// One to three [CoilSidebarAction]s.
  final List<Widget> actions;

  /// Overrides the theme's sidebar style.
  final CoilSidebarStyle? style;

  @override
  Widget build(BuildContext context) {
    final look = _styleOf(context, style);
    if (actions.isEmpty) return primary;
    return Row(
      spacing: look.actionGap!,
      children: [
        Expanded(child: primary),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: _trailingInset),
          child: CoilTooltipGroup(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: look.actionGap!,
              children: actions,
            ),
          ),
        ),
      ],
    );
  }
}

/// Marks the subtree as a selected sidebar row, so its actions read the
/// selection role's colors.
class CoilSidebarSelectedRow extends InheritedWidget {
  /// Creates the marker.
  const CoilSidebarSelectedRow({required super.child, super.key});

  /// Whether [context] is inside a selected row.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CoilSidebarSelectedRow>() !=
      null;

  @override
  bool updateShouldNotify(CoilSidebarSelectedRow oldWidget) => false;
}

/// The sidebar's icon button: a 24 square with a 16 icon, used in bars,
/// group labels and rows so every action lines up on one rhythm.
///
/// On a touch screen its hit area grows to 44. [tooltip] names it on hover,
/// with [shortcut]'s keys;
/// leave it null for a button that opens a menu.
class CoilSidebarAction extends StatelessWidget {
  /// Creates an action.
  const CoilSidebarAction({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    super.key,
    this.tooltip,
    this.shortcut,
    this.focusNode,
    this.style,
  });

  /// The icon, styled by [IconTheme].
  final Widget icon;

  /// Names the action for screen readers.
  final String semanticLabel;

  /// Called on tap, Enter or Space.
  ///
  /// Null disables the action.
  final VoidCallback? onPressed;

  /// The tooltip, usually a [Text].
  final Widget? tooltip;

  /// A shortcut the tooltip shows after [tooltip], usually a [CoilKbd],
  /// such as `CoilKbd.activator(activator)`.
  final Widget? shortcut;

  /// The action's focus node.
  final FocusNode? focusNode;

  /// Overrides the theme's sidebar style.
  final CoilSidebarStyle? style;

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    final colors = theme.colors;
    final metrics = CoilTheme.metricsOf(context);
    final motion = CoilTheme.motionOf(context);
    final look = _styleOf(context, style);
    final radius = BorderRadius.circular(
      theme.shape.radii(metrics.tier).item,
    );
    final size = look.actionSize!;
    // On a selected row the button sits on the selection fill.
    final onSelection = CoilSidebarSelectedRow.of(context);
    final rest = onSelection
        ? colors.selection.onMuted
        : colors.mutedForeground;
    final onColor = onSelection ? colors.selection.on : colors.foreground;
    final wash = onSelection ? colors.selection.hover : colors.hover;
    Widget button = Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: semanticLabel,
      child: CoilInteraction(
        onPressed: onPressed,
        focusNode: focusNode,
        minHitTarget: metrics.minHitTarget,
        builder: (context, states, _) {
          final lit =
              states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.pressed);
          return CoilFocusRing(
            visible: states.contains(WidgetState.focused),
            borderRadius: radius,
            child: SingleMotionBuilder(
              value: lit ? 1 : 0,
              motion: lit ? motion.fade : motion.fadeExit,
              builder: (context, t, _) => Opacity(
                opacity: onPressed == null ? metrics.disabledOpacity : 1,
                child: SizedBox.square(
                  dimension: size,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: wash.withValues(
                        alpha: wash.a * t.clamp(0, 1),
                      ),
                      shape: RoundedSuperellipseBorder(borderRadius: radius),
                    ),
                    child: Center(
                      child: IconTheme(
                        data: IconThemeData(
                          size: 16,
                          applyTextScaling: true,
                          color: Color.lerp(rest, onColor, t.clamp(0, 1)),
                          weight:
                              CoilIconWeight.rest +
                              (CoilIconWeight.emphasis - CoilIconWeight.rest) *
                                  t.clamp(0, 1),
                        ),
                        child: ExcludeSemantics(child: icon),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    if (tooltip case final tooltip?) {
      button = CoilTooltip(
        semanticLabel: semanticLabel,
        message: tooltip,
        shortcut: shortcut,
        child: button,
      );
    }
    return CoilHoverExclude(excluding: onPressed != null, child: button);
  }
}

/// A hairline between sidebar sections.
class CoilSidebarSeparator extends StatelessWidget {
  /// Creates a separator.
  const CoilSidebarSeparator({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: SizedBox(
      height: 1,
      child: ColoredBox(color: CoilTheme.of(context).colors.border),
    ),
  );
}

/// A section of the sidebar: an optional caption [label], [actions] on its
/// row, and [child], usually a sidebar menu.
///
/// Give [onExpandedChanged] to make the label a toggle that folds [child]
/// away. Hovering the label raises its contrast and shows a chevron, which
/// stays while the section is folded; on touch the chevron always shows.
class CoilSidebarGroup extends StatefulWidget {
  /// Creates a group.
  const CoilSidebarGroup({
    required this.child,
    super.key,
    this.label,
    this.semanticLabel,
    this.actions = const [],
    this.expanded = true,
    this.onExpandedChanged,
    this.style,
    this.motion,
  });

  /// The section's caption.
  ///
  /// The section's caption, usually a [Text], styled by [DefaultTextStyle].
  final Widget? label;

  /// The caption for screen readers.
  ///
  /// Null reads the text of a [Text] [label]; give it for any other widget.
  final String? semanticLabel;

  /// One to three [CoilSidebarAction]s on the label's row, always shown.
  final List<Widget> actions;

  /// Whether [child] shows.
  ///
  /// Only a group with [onExpandedChanged] folds.
  final bool expanded;

  /// Called with the new [expanded] when the label is pressed.
  ///
  /// Null keeps the label a static caption.
  final ValueChanged<bool>? onExpandedChanged;

  /// The section's content.
  final Widget child;

  /// Overrides the theme's sidebar style.
  final CoilSidebarStyle? style;

  /// Overrides the theme's motion tokens.
  final CoilMotion? motion;

  @override
  State<CoilSidebarGroup> createState() => _CoilSidebarGroupState();
}

class _CoilSidebarGroupState extends State<CoilSidebarGroup> {
  final _contentId = UniqueKey().toString();

  @override
  Widget build(BuildContext context) {
    final look = _styleOf(context, widget.style);
    final collapsible = widget.onExpandedChanged != null;
    final expanded = !collapsible || widget.expanded;
    final label = widget.label;
    Widget? header;
    if (label != null || widget.actions.isNotEmpty) {
      header = Row(
        children: [
          Expanded(
            child: collapsible && label != null
                ? _GroupToggle(
                    label: label,
                    semanticLabel:
                        widget.semanticLabel ?? coilSidebarPlainText(label),
                    expanded: expanded,
                    contentId: _contentId,
                    look: look,
                    motion: widget.motion,
                    onPressed: () => widget.onExpandedChanged!(!expanded),
                  )
                : _StaticLabel(label: label, look: look),
          ),
          if (widget.actions.isNotEmpty)
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: look.actionGap!,
                end: _trailingInset,
              ),
              child: CoilTooltipGroup(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: look.actionGap!,
                  children: widget.actions,
                ),
              ),
            ),
        ],
      );
    }
    return Padding(
      padding: EdgeInsets.all(look.padding!),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?header,
          if (collapsible)
            Semantics(
              identifier: _contentId,
              child: CoilCollapsible(
                expanded: expanded,
                motion: widget.motion,
                child: _SidebarGroupVisibility(
                  collapsed: !expanded,
                  child: widget.child,
                ),
              ),
            )
          else
            widget.child,
        ],
      ),
    );
  }
}

class _StaticLabel extends StatelessWidget {
  const _StaticLabel({required this.label, required this.look});

  final Widget? label;
  final CoilSidebarStyle look;

  @override
  Widget build(BuildContext context) {
    final metrics = CoilTheme.metricsOf(context);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: coilSidebarRowHeight(metrics)),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: label == null
              ? null
              : Semantics(
                  header: true,
                  child: DefaultTextStyle(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: look.labelStyle!.copyWith(
                      color: look.labelColor!.resolve({}),
                    ),
                    child: label!,
                  ),
                ),
        ),
      ),
    );
  }
}

/// A collapsible group's label: a toggle with a chevron.
class _GroupToggle extends StatelessWidget {
  const _GroupToggle({
    required this.label,
    required this.semanticLabel,
    required this.expanded,
    required this.contentId,
    required this.look,
    required this.onPressed,
    this.motion,
  });

  final Widget label;
  final String? semanticLabel;
  final bool expanded;
  final String contentId;
  final CoilSidebarStyle look;
  final VoidCallback onPressed;
  final CoilMotion? motion;

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    final metrics = CoilTheme.metricsOf(context);
    final tokens = CoilTheme.motionOf(context, override: motion);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final radius = BorderRadius.circular(
      theme.shape.radii(metrics.tier).item,
    );
    final touch = metrics.tier == CoilTier.touch;
    return CoilHoverExclude(
      child: Semantics(
        header: true,
        button: true,
        enabled: true,
        expanded: expanded,
        label: semanticLabel,
        controlsNodes: {contentId},
        child: CoilInteraction(
          onPressed: onPressed,
          minHitTarget: metrics.minHitTarget,
          builder: (context, states, _) {
            final lit =
                states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.focused);
            final color = look.labelColor!.resolve(states)!;
            // Open, the chevron only shows while the label is lit (always on
            // touch); folded, it stays as the cue to reopen.
            final chevron = !expanded || lit || touch;
            return CoilFocusRing(
              visible: states.contains(WidgetState.focused),
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: coilSidebarRowHeight(metrics),
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 8),
                  child: Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: DefaultTextStyle(
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: look.labelStyle!.copyWith(color: color),
                          child: ExcludeSemantics(child: label),
                        ),
                      ),
                      // Hover is paint-only. Inserting a child here would
                      // resize the label under a stationary pointer.
                      SizedBox.square(
                        dimension: look.actionSize,
                        child: Center(
                          child: SingleMotionBuilder(
                            value: chevron ? 1 : 0,
                            motion: chevron ? tokens.fade : tokens.fadeExit,
                            builder: (context, opacity, child) => opacity <= 0
                                ? const SizedBox.shrink()
                                : Opacity(
                                    opacity: opacity.clamp(0, 1),
                                    child: child,
                                  ),
                            child: SingleMotionBuilder(
                              value: expanded ? 1 : 0,
                              motion: tokens.quick,
                              builder: (context, turn, child) =>
                                  Transform.rotate(
                                    angle: turn * (rtl ? -1 : 1) * 1.5707963,
                                    child: child,
                                  ),
                              child: IconTheme(
                                data: IconThemeData(
                                  size: 16,
                                  applyTextScaling: true,
                                  color: theme.colors.mutedForeground,
                                ),
                                child: const CoilIcon(CoilIconRole.chevronEnd),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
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
