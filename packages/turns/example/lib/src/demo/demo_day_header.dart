import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:turns/scroll.dart';

/// A day's header: a hairline with the day's label in the list, and the
/// label alone, raised, while it sticks to the top.
///
/// The sticky copy has no shadow: an opaque fill and a hairline keep it
/// apart from what scrolls under it. As its day scrolls past the top its
/// fill turns to the raised surface; at rest it matches the inline label
/// exactly, so it slots back in unseen.
class DemoDayHeader extends StatelessWidget {
  const DemoDayHeader({required this.label, super.key});

  final String label;

  static const height = 40.0;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final sticky = TurnSectionHeader.isStickyOf(context);
    final stuck = TurnSectionHeader.isStuckOf(context);
    final pill = _Pill(label: label, floats: sticky);
    final line = Expanded(
      child: ColoredBox(
        color: colors.borderFaint,
        child: const SizedBox(height: 1),
      ),
    );
    return SizedBox(
      height: height,
      child: sticky
          ? Center(child: pill)
          : Row(
              children: [
                line,
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Visibility.maintain(visible: !stuck, child: pill),
                ),
                line,
              ],
            ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.floats});

  final String label;
  final bool floats;

  /// How far past the top the day scrolls for the label to fully lift.
  static const _liftDistance = 16.0;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final lift = floats
        ? (-TurnSectionHeader.slotOffsetOf(context) / _liftDistance).clamp(
            0.0,
            1.0,
          )
        : 0.0;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: Color.lerp(colors.background, colors.surface(2), lift),
        shape: StadiumBorder(
          side: BorderSide(
            color: Color.lerp(colors.border, colors.borderFaint, lift)!,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 3, 12, 4),
        child: Text(
          label,
          style: text.micro.copyWith(
            fontWeight: FontWeight.w600,
            color: colors.mutedForeground,
            letterSpacing: 0.1,
          ),
        ),
      ),
    );
  }
}
