import 'package:motor/motor.dart';

/// Default Motor spring (360ms smooth spring) for programmatic scrolls.
///
/// Used by `TurnScrollView` and `CustomTurnScrollView` for `pinnedId`,
/// `scrollTo`, and `scrollToBottom`. Does not affect user drag `physics`.
const Motion defaultTurnAutoScrollMotion = Motion.smoothSpring(
  duration: Duration(milliseconds: 360),
);
