import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// The version the finale announces.
const turnsVersion = '0.1.0';

/// The demo's two themes: white for the assistant, graphite for the team
/// chat.
///
/// Both are neutral gray, ink on paper with no accent: the brand is the
/// foreground, so a send button reads as ink and the only color on screen
/// is the people's.
abstract final class DemoTheme {
  static final light = _theme(Brightness.light);
  static final dark = _theme(Brightness.dark);

  static CoilThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final seeded = CoilColors.fromSeed(
      brightness: brightness,
      brand: dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717),
    );
    return CoilThemeData(
      colors: seeded,
      // The assistant is all pills; the team chat keeps its corners.
      shape: dark ? CoilShape.rounded : CoilShape.pill,
      typography: CoilTypography.inter(),
      plasticity: CoilPlasticity.subtle,
    );
  }

  /// The monospace of the install command.
  static const mono = 'JetBrains Mono';

  /// How a sent prompt flies from the composer into the chat: quick, with
  /// a touch of overshoot as it lands.
  static const flight = Motion.snappySpring(
    duration: Duration(milliseconds: 380),
  );
}

/// The light that marks the message a jump landed on: a gray a step
/// stronger than a hover, so it stays in the palette.
Color landedLight(BuildContext context) =>
    CoilTheme.of(context).colors.fillStrong;
