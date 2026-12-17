/// @docImport 'package:coil/src/primitives/interaction.dart';
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// How many items of a [CoilRovingFocus] Tab can reach.
enum CoilRovingTabStops {
  /// Only the item at `tabStop`: a radio group, tab list or toolbar.
  one,

  /// Every item.
  ///
  /// The arrow keys still move focus: a checkbox group.
  each,
}

/// One tab stop for a group of items, with arrow keys between them.
///
/// The roving tab index of WAI-ARIA toolbars, tab lists and radio groups:
/// only the item at [tabStop] is reached with Tab, and the arrow keys along
/// [axis], Home and End move focus between [nodes]. Items whose node can't
/// take focus (disabled) are skipped. Horizontal arrows follow the ambient
/// [Directionality], so Right moves backwards in RTL. Tab and Shift+Tab
/// leave a single-stop group even after moving away from [tabStop].
///
/// The caller owns [nodes] (usually one per item, passed to each item's
/// [CoilInteraction.focusNode]) and decides [tabStop] (usually the selected
/// item). Moving focus does not activate an item; listen to the nodes for
/// that.
class CoilRovingFocus extends StatefulWidget {
  /// Creates a roving focus group.
  const CoilRovingFocus({
    required this.nodes,
    required this.tabStop,
    required this.child,
    super.key,
    this.axis = Axis.horizontal,
    this.wrap = true,
    this.tabStops = CoilRovingTabStops.one,
    this.onMoved,
  });

  /// The items' focus nodes, in order.
  final List<FocusNode> nodes;

  /// The index of the item Tab reaches.
  ///
  /// Null or out of range: the first focusable item.
  final int? tabStop;

  /// The arrow keys that move focus: Left/Right or Up/Down.
  final Axis axis;

  /// Whether moving past the last item goes to the first, and back.
  final bool wrap;

  /// Which items Tab reaches.
  ///
  /// With [CoilRovingTabStops.each], `tabStop` is ignored.
  final CoilRovingTabStops tabStops;

  /// Called with the index of the item an arrow key, Home or End moved
  /// focus to, after the request.
  ///
  /// Not called for other focus changes.
  final ValueChanged<int>? onMoved;

  /// The items, anywhere below.
  final Widget child;

  @override
  State<CoilRovingFocus> createState() => _CoilRovingFocusState();
}

class _CoilRovingFocusState extends State<CoilRovingFocus> {
  // Keep our own snapshot: the caller may resize its list in place.
  Set<FocusNode> _members = {};
  FocusNode? _blockingAncestor;
  bool _syncPending = false;

  @override
  void initState() {
    super.initState();
    _watchNodes();
  }

  @override
  void didUpdateWidget(CoilRovingFocus oldWidget) {
    super.didUpdateWidget(oldWidget);
    _watchNodes();
  }

  @override
  void dispose() {
    _blockingAncestor?.removeListener(_scheduleSync);
    _release(_members);
    super.dispose();
  }

  void _release(Iterable<FocusNode> nodes) {
    for (final node in nodes) {
      node
        ..removeListener(_scheduleSync)
        ..skipTraversal = false;
    }
  }

  void _watchNodes() {
    final next = widget.tabStops == CoilRovingTabStops.one
        ? widget.nodes.toSet()
        : <FocusNode>{};
    _release(_members.difference(next));
    for (final node in next.difference(_members)) {
      node.addListener(_scheduleSync);
    }
    _members = next;
    if (_members.isNotEmpty || _blockingAncestor != null) _scheduleSync();
  }

  void _scheduleSync() {
    // The child Focus widgets set canRequestFocus after this group builds.
    // Also let FocusManager finish notifying nodes before changing them.
    if (_syncPending) return;
    _syncPending = true;
    scheduleMicrotask(() {
      _syncPending = false;
      if (!mounted) return;
      _blockingAncestor?.removeListener(_scheduleSync);
      _blockingAncestor = null;
      if (_members.isEmpty) return;
      // Flutter always includes the primary focus in traversal, even if
      // skipped. Make it the sole stop until Tab leaves the group, then
      // restore the caller's entry point.
      final entry = widget.tabStop;
      final preferred = entry == null || entry < 0
          ? null
          : widget.nodes.elementAtOrNull(entry);
      final stop =
          _members.where((n) => n.hasPrimaryFocus).firstOrNull ??
          (preferred != null && preferred.canRequestFocus
              ? preferred
              : _members.where((n) => n.canRequestFocus).firstOrNull);
      // ExcludeFocus can hide the entire group at mount. Only its node
      // is notified when it opens, not the items it was excluding.
      if (stop == null) {
        _blockingAncestor = _members.first.ancestors
            .where((ancestor) => !ancestor.descendantsAreFocusable)
            .firstOrNull;
        _blockingAncestor?.addListener(_scheduleSync);
        return;
      }
      for (final node in _members) {
        node.skipTraversal = node != stop;
      }
    });
  }

  /// The next focusable index from [from] in [step] direction, or null.
  int? _next(int from, int step) {
    final count = widget.nodes.length;
    var i = from;
    for (var n = 0; n < count; n++) {
      i += step;
      if (i < 0 || i >= count) {
        if (!widget.wrap) return null;
        i = (i + count) % count;
      }
      if (widget.nodes[i].canRequestFocus) return i;
    }
    return null;
  }

  /// The index of the item that has focus, or -1.
  ///
  /// An item counts while it has primary focus, or while focus is on an
  /// item of a group nested in it: an arrow that group leaves alone moves
  /// this one. Focus anywhere else inside an item, such as a text field,
  /// keeps its arrows.
  int get _current {
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null) return -1;
    final own = widget.nodes.indexOf(primary);
    if (own >= 0) return own;
    final nested = primary.context
        ?.findAncestorStateOfType<_CoilRovingFocusState>();
    if (nested == null ||
        nested == this ||
        !nested.widget.nodes.contains(primary)) {
      return -1;
    }
    return widget.nodes.indexWhere((n) => n.hasFocus);
  }

  /// Where [move] goes from the focused item; null when nowhere.
  int? _target(_Move move) {
    final current = _current;
    if (current < 0) return null;
    return switch (move) {
      _Move.next => _next(current, 1),
      _Move.previous => _next(current, -1),
      _Move.first => _next(-1, 1),
      _Move.last => _next(widget.nodes.length, -1),
    };
  }

  late final _action = _RoveAction(this);

  void _rove(_RoveIntent intent) {
    final target = _target(intent.move);
    // Keys we own are consumed at the ends too, so focus doesn't leak to
    // a directional traversal outside the group.
    if (target == null) return;
    final node = widget.nodes[target]..requestFocus();
    // Reveal the row in enclosing viewports, without jumping a scrollable
    // managed inside the group (such as a tab strip with its own reveal).
    final row = node.context?.findRenderObject();
    if (row != null) context.findRenderObject()?.showOnScreen(descendant: row);
    widget.onMoved?.call(target);
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    final forward = widget.axis == Axis.horizontal
        ? (rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight)
        : LogicalKeyboardKey.arrowDown;
    final backward = widget.axis == Axis.horizontal
        ? (rtl ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft)
        : LogicalKeyboardKey.arrowUp;
    final horizontal = widget.axis == Axis.horizontal;
    _RoveIntent intent(_Move move) =>
        horizontal ? _RoveHorizontalIntent(move) : _RoveVerticalIntent(move);
    return Shortcuts(
      includeSemantics: false,
      shortcuts: {
        SingleActivator(forward): intent(_Move.next),
        SingleActivator(backward): intent(_Move.previous),
        const SingleActivator(LogicalKeyboardKey.home): intent(_Move.first),
        const SingleActivator(LogicalKeyboardKey.end): intent(_Move.last),
      },
      child: Actions(
        actions: {
          if (horizontal) _RoveHorizontalIntent: _action,
          if (!horizontal) _RoveVerticalIntent: _action,
        },
        child: widget.child,
      ),
    );
  }
}

enum _Move { next, previous, first, last }

/// Moves focus within a [CoilRovingFocus].
///
/// Each axis has its own intent type, [_RoveHorizontalIntent] and
/// [_RoveVerticalIntent], and a group handles only its own. Actions are
/// looked up by type from the focused item, so an arrow an inner group
/// leaves alone, such as Down in a horizontal group, passes its [Actions]
/// by and reaches an outer vertical group's.
sealed class _RoveIntent extends Intent {
  const _RoveIntent(this.move);

  final _Move move;
}

class _RoveHorizontalIntent extends _RoveIntent {
  const _RoveHorizontalIntent(super.move);
}

class _RoveVerticalIntent extends _RoveIntent {
  const _RoveVerticalIntent(super.move);
}

/// Moves focus for a [_RoveIntent].
///
/// Disabled while focus is outside the group's items, and for Home and End
/// when no item can take focus, so the key goes on to whatever is above.
class _RoveAction extends Action<_RoveIntent> {
  _RoveAction(this.state);

  final _CoilRovingFocusState state;

  @override
  bool isEnabled(_RoveIntent intent) => switch (intent.move) {
    _Move.next || _Move.previous => state._current >= 0,
    _Move.first || _Move.last => state._target(intent.move) != null,
  };

  @override
  void invoke(_RoveIntent intent) => state._rove(intent);
}
