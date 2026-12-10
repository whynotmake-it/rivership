import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:turns_example/src/demo/demo_theme.dart';

/// The showcase's page, its tile grounds, inks and its one accent.
abstract final class Stage {
  static const page = Color(0xFFF6F3EE);
  static const tile = Color(0xFFF3F3F4);
  static const ink = Color(0xFF1A1A20);
  static const ink2 = Color(0xFF6E6E73);
  static const ink3 = Color(0xFFA1A1A6);

  /// Spent only on what holds still while everything around it moves.
  static const accent = Color(0xFFEF5B36);

  /// A ground per tile: three pastels at one lightness and chroma in
  /// OKLCH, an indigo from the lilac's hue, and ink.
  static const peach = Color(0xFFFCCCB2);
  static const peachBright = Color(0xFFFDC495);
  static const lilac = Color(0xFFD3C9F8);
  static const sage = Color(0xFFBAE7D2);
  static const indigo = Color(0xFF312B73);
  static const indigoDeep = Color(0xFF231C5C);
  static const indigoInk2 = Color(0xFFBFBFEA);
  static const night = Color(0xFF1A1A20);
  static const nightBubble = Color(0xFF32323A);
  static const nightInk = Color(0xFFF5F5F7);

  static const family = 'Inter';
  static const mono = DemoTheme.mono;

  static const tileRadius = 22.0;
  static const pad = 24.0;

  /// A window or card on a tile: a hairline, a soft drop and a contact
  /// shadow.
  static const lift = [
    BoxShadow(color: Color(0x0F000000), spreadRadius: 1),
    BoxShadow(
      color: Color(0x2E1E1E3C),
      blurRadius: 30,
      spreadRadius: -10,
      offset: Offset(0, 10),
    ),
    BoxShadow(color: Color(0x0A000000), blurRadius: 6, offset: Offset(0, 2)),
  ];
}

/// A tile's copy: a bold lead in ink, then one line in the second ink.
class TileCopy extends StatelessWidget {
  const TileCopy({
    required this.lead,
    this.line,
    this.ink = Stage.ink,
    this.ink2 = Stage.ink2,
    this.size = 17,
    this.leading = 24,
    super.key,
  });

  final String lead;
  final String? line;
  final Color ink;
  final Color ink2;

  /// 17/24 on a tile; the hero's copy is a step up.
  final double size;
  final double leading;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: line == null ? lead : '$lead ',
          style: TextStyle(color: ink, fontWeight: FontWeight.w600),
        ),
        if (line case final line?) TextSpan(text: line),
      ],
    ),
    style: TextStyle(
      fontFamily: Stage.family,
      fontSize: size,
      height: leading / size,
      letterSpacing: -0.016 * size,
      color: ink2,
    ),
  );
}

/// A tile: one ground, rounded, clipping what runs off it.
class TileBox extends StatelessWidget {
  const TileBox({required this.child, this.color = Stage.tile, super.key});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRSuperellipse(
    borderRadius: BorderRadius.circular(Stage.tileRadius),
    child: ColoredBox(color: color, child: child),
  );
}

/// Lays [child] out [scale] times larger than the space it gets, then draws
/// it scaled down into that space.
class Scaled extends StatelessWidget {
  const Scaled({required this.scale, required this.child, super.key});

  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => FittedBox(
      fit: BoxFit.fill,
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: box.maxWidth / scale,
        height: box.maxHeight / scale,
        child: child,
      ),
    ),
  );
}

/// The caret at the end of a reply that is still writing.
class Caret extends StatelessWidget {
  const Caret({super.key});

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    final size = style.fontSize ?? 15;
    final color = style.color ?? CoilTheme.of(context).colors.foreground;
    return CoilPulse(
      halfPeriod: const Duration(milliseconds: 1100),
      builder: (context, t) => Opacity(
        opacity: 0.25 + 0.75 * t,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 2),
          child: SizedBox(
            width: 2,
            height: size * 1.05,
            child: ColoredBox(color: color),
          ),
        ),
      ),
    );
  }
}
