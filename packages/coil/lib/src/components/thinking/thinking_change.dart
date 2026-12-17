import 'package:coil/primitives.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';
import 'package:motor_widgets/motor_widgets.dart';

/// Crossfade words in place, or reveal a detail at its own height. Only
/// the incoming content is interactive and readable by screen readers.
///
/// Only the summary supplies [shimmer]. Keep its sweep inside the switcher
/// so starting or stopping it never remounts an in-flight transition.
Widget thinkingChange({
  required Widget? child,
  required Motion sizeMotion,
  required Motion fadeMotion,
  required Motion fadeExitMotion,
  required String debugLabel,
  double gap = 0,
  bool? shimmer,
  bool followChildHeight = false,
}) {
  final summary = shimmer != null;
  final content = child == null
      ? null
      : KeyedSubtree(
          key: ValueKey((
            child.runtimeType,
            child.key ?? CoilSizeSwitcher.contentKeyOf(child),
          )),
          child: summary
              ? CoilShimmer(active: shimmer, child: child)
              : Padding(
                  padding: EdgeInsets.only(top: gap),
                  child: child,
                ),
        );
  // A detail can already animate its own size (e.g. a file accordion).
  // Spring only its presence, not every intermediate height. On replacement
  // the two fractions add up to a continuous handoff of the available space.
  if (followChildHeight && sizeMotion != const Motion.instant()) {
    return MotionSwitcher(
      motion: sizeMotion,
      debugLabel: debugLabel,
      transitionBuilder: _reveal,
      layoutBuilder: (current, previous) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [?current, ...previous],
      ),
      child: content,
    );
  }
  final change = MotionSizeSwitcher(
    motion: fadeMotion,
    exitMotion: fadeExitMotion,
    sizeMotion: sizeMotion,
    alignment: summary
        ? AlignmentDirectional.centerStart
        : AlignmentDirectional.topStart,
    // Clip at the moving edge, not the new child's final size. Otherwise
    // the outgoing words disappear at once when the new child is shorter.
    clipBehavior: Clip.none,
    immediateResize: true,
    debugLabel: debugLabel,
    transitionBuilder: _fade,
    child: content,
  );
  return ClipRect(child: change);
}

Widget _reveal(Widget child, Animation<double> presence) => SizeTransition(
  sizeFactor: presence,
  alignment: AlignmentDirectional.topStart,
  child: _fade(child, presence),
);

Widget _fade(Widget child, Animation<double> presence) => FadeTransition(
  opacity: presence,
  alwaysIncludeSemantics: true,
  child: child,
);
