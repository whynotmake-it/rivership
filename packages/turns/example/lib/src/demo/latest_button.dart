import 'dart:async';

import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';

/// "Latest", solid ink on a raised surface, while you are away from the bottom
/// and nothing is flying there already.
class LatestButton extends StatelessWidget {
  const LatestButton({required this.controller, super.key});

  final TurnScrollController controller;

  @override
  Widget build(BuildContext context) {
    final motion = CoilTheme.motionOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller.isAwayFromBottom,
        controller.isAutoScrolling,
      ]),
      builder: (context, child) {
        final shown =
            controller.isAwayFromBottom.value &&
            !controller.isAutoScrolling.value;
        return IgnorePointer(
          ignoring: !shown,
          child: ExcludeSemantics(
            excluding: !shown,
            child: SingleMotionBuilder(
              value: shown ? 1 : 0,
              motion: shown ? motion.quick : motion.quickExit,
              builder: (context, t, child) => Opacity(
                opacity: t.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, 6 * (1 - t)),
                  child: Transform.scale(scale: 0.92 + 0.08 * t, child: child),
                ),
              ),
              child: child,
            ),
          ),
        );
      },
      child: CoilSurface(
        offset: 2,
        shadowLevel: 3,
        borderRadius: BorderRadius.circular(999),
        child: CoilButton(
          size: CoilSize.compact,
          style: const CoilButtonStyle(radius: 999),
          leading: const Icon(LucideIcons.arrowDown),
          onPressed: () => unawaited(controller.scrollToBottom()),
          child: const Text('Latest'),
        ),
      ),
    );
  }
}
