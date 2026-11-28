import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:turns/turns.dart';
import 'package:turns_example/src/concepts/concept_page.dart';
import 'package:turns_example/src/shell/turns_playground.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// A sectioned chat whose date headers read their role and position from
/// [TurnSectionHeader] and print it on themselves, so you can watch a
/// header go from inline, to stuck, to sticky, and back.
class SectionsConcept extends StatefulWidget {
  const SectionsConcept({super.key});

  @override
  State<SectionsConcept> createState() => _SectionsConceptState();
}

const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'];

const _lines = [
  'Morning! Coffee first.',
  'Standup in five.',
  'Shipped the fix.',
  'Can you review my PR?',
  'Looks good, merging.',
  'Lunch?',
  'Back in 10.',
  'Calling it a day.',
];

enum _WhileStuck {
  hide('Hide it'),
  rule('Keep the rule');

  const _WhileStuck(this.label);

  final String label;
}

class _SectionsConceptState extends State<SectionsConcept> {
  var _whileStuck = _WhileStuck.rule;
  var _showValues = true;

  static const _perDay = 8;

  static const _stuckLine =
      '  stuckSectionHeaderBuilder: (context, day) => DayHeader(day),\n';

  String get _code =>
      'TurnScrollView.sectioned(\n'
      '  sectionHeaderBuilder: (context, day) => DayHeader(day),\n'
      '${_whileStuck == _WhileStuck.rule ? _stuckLine : ''}'
      '  ...\n'
      ')\n'
      '\n'
      '// In DayHeader:\n'
      'final sticky = TurnSectionHeader.isStickyOf(context);\n'
      'final stuck = TurnSectionHeader.isStuckOf(context);\n'
      'final slot = TurnSectionHeader.slotOffsetOf(context);';

  @override
  Widget build(BuildContext context) {
    Widget header(BuildContext context, int day) =>
        _DayHeader(label: _days[day], showValues: _showValues);
    return ConceptPage(
      routeName: turnsSectionsRouteName,
      actions: [
        SizedBox(
          width: 280,
          child: PlaygroundChoice<_WhileStuck>(
            label: 'While its pill sticks, the header',
            value: _whileStuck,
            options: {for (final w in _WhileStuck.values) w: w.label},
            onChanged: (v) => setState(() => _whileStuck = v),
          ),
        ),
      ],
      settings: [
        PlaygroundToggle(
          label: 'Show what each header reads',
          value: _showValues,
          onChanged: (v) => setState(() => _showValues = v),
        ),
      ],
      stage: TurnScrollView<int>.sectioned(
        itemCount: _days.length * _perDay,
        itemId: (i) => i,
        sectionId: (i) => i ~/ _perDay,
        initialAtBottom: false,
        itemSpacing: 6,
        sectionHeaderSpacing: 4,
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
        sectionHeaderBuilder: header,
        stuckSectionHeaderBuilder: _whileStuck == _WhileStuck.rule
            ? header
            : null,
        itemBuilder: (context, i) => CoilChatMessage(
          entrance: CoilChatMessageEntrance.none,
          sender: i.isEven ? CoilChatSender.assistant : CoilChatSender.user,
          child: Text(_lines[i % _lines.length]),
        ),
      ),
      stageHeight: 480,
      code: ValueNotifier(_code),
    );
  }
}

/// A date line: a rule with the day's pill in a gap. As the sticky copy,
/// only the pill, lifting off as its day scrolls under it. While stuck, the
/// rule with an empty gap the pill slots back into.
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label, required this.showValues});

  final String label;
  final bool showValues;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final sticky = TurnSectionHeader.isStickyOf(context);
    final stuck = TurnSectionHeader.isStuckOf(context);
    Widget rule() => Expanded(
      child: ColoredBox(color: colors.border, child: const SizedBox(height: 1)),
    );
    final pill = _Pill(label: label, liftsOff: sticky);
    return SizedBox(
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (sticky)
            pill
          else
            Row(
              children: [
                rule(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Visibility.maintain(visible: !stuck, child: pill),
                ),
                rule(),
              ],
            ),
          // A stuck header reads what its sticky copy shows over it.
          if (showValues && !stuck)
            const PositionedDirectional(
              end: 0,
              top: 0,
              bottom: 0,
              child: Center(child: _Readout()),
            ),
        ],
      ),
    );
  }
}

/// What the header reads from [TurnSectionHeader], printed on it. Only this
/// widget follows the scroll; the header around it does not rebuild.
class _Readout extends StatelessWidget {
  const _Readout();

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final sticky = TurnSectionHeader.isStickyOf(context);
    final stuck = TurnSectionHeader.isStuckOf(context);
    final slot = TurnSectionHeader.slotOffsetOf(context);
    final role = sticky
        ? 'sticky'
        : stuck
        ? 'stuck'
        : 'inline';
    final where = slot.isInfinite ? 'far above' : '${slot.round()} px';
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: sticky ? colors.brandWash : colors.background,
        shape: StadiumBorder(
          side: BorderSide(color: sticky ? colors.brandMark : colors.border),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          '$role · $where',
          style: text.micro.tabular.copyWith(
            color: sticky ? colors.brandInk : colors.mutedForeground,
            fontFamily: 'JetBrains Mono',
            fontFamilyFallback: const ['monospace'],
          ),
        ),
      ),
    );
  }
}

/// The date pill. When it [liftsOff] (the sticky copy), it gains a shadow as
/// its day scrolls past the sticky line, so it slots back into the rule
/// looking exactly like the inline pill.
class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.liftsOff});

  final String label;
  final bool liftsOff;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final lift = liftsOff
        ? (-TurnSectionHeader.slotOffsetOf(context) / 16).clamp(0.0, 1.0)
        : 0.0;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: Color.lerp(colors.surfaces[1], colors.background, lift),
        shape: StadiumBorder(side: BorderSide(color: colors.border)),
        shadows: [
          BoxShadow(
            color: colors.shadowColor.withValues(alpha: 0.22 * lift),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Text(
          label,
          style: text.caption.copyWith(fontWeight: text.emphasis),
        ),
      ),
    );
  }
}
