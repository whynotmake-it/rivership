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

/// Three common kinds of date header.
enum _Style {
  /// A centered pill (WhatsApp): the stuck one simply hides.
  pill('Pill'),

  /// A line with a pill in a gap (Slack): the stuck one keeps its line.
  line('Line + pill'),

  /// A full-width bar (iOS lists): the stuck one hides.
  bar('Bar');

  const _Style(this.label);

  final String label;
}

class _SectionsConceptState extends State<SectionsConcept> {
  var _style = _Style.line;
  var _showValues = true;

  static const _perDay = 8;

  String get _code => switch (_style) {
    _Style.pill =>
      'TurnScrollView.sectioned(\n'
          '  sectionHeaderBuilder: (context, day) => DayPill(day),\n'
          '  // No stuckSectionHeaderBuilder: a stuck header hides.\n'
          ')',
    _Style.line =>
      'TurnScrollView.sectioned(\n'
          '  sectionHeaderBuilder: (context, day) => DayLine(day),\n'
          '  // While stuck, the same header: it keeps the line and hides\n'
          '  // the pill, which TurnSectionHeader.isStuckOf tells it.\n'
          '  stuckSectionHeaderBuilder: (context, day) => DayLine(day),\n'
          ')',
    _Style.bar =>
      'TurnScrollView.sectioned(\n'
          '  sectionHeaderBuilder: (context, day) => DayBar(day),\n'
          ')\n'
          '\n'
          '// In DayBar: a shadow only once it sticks.\n'
          'final sticky = TurnSectionHeader.isStickyOf(context);',
  };

  @override
  Widget build(BuildContext context) {
    Widget header(BuildContext context, int day) => _DayHeader(
      label: _days[day],
      style: _style,
      showValues: _showValues,
    );
    return ConceptPage(
      routeName: turnsSectionsRouteName,
      actions: [
        SizedBox(
          width: 280,
          child: PlaygroundChoice<_Style>(
            label: 'Header',
            value: _style,
            options: {for (final w in _Style.values) w: w.label},
            onChanged: (v) => setState(() => _style = v),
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
        stuckSectionHeaderBuilder: _style == _Style.line ? header : null,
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
  const _DayHeader({
    required this.label,
    required this.style,
    required this.showValues,
  });

  final String label;
  final _Style style;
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
    final look = switch (style) {
      _Style.bar => _Bar(label: label, liftsOff: sticky),
      _Style.pill => pill,
      _Style.line when sticky => pill,
      _Style.line => Row(
        children: [
          rule(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Visibility.maintain(visible: !stuck, child: pill),
          ),
          rule(),
        ],
      ),
    };
    return SizedBox(
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          look,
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
        color: sticky ? colors.selection.fill : colors.background,
        shape: StadiumBorder(
          side: BorderSide(color: sticky ? colors.ring : colors.border),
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

/// A full-width bar with the day at the start. It gains a shadow as its
/// day scrolls under it when it [liftsOff] (the sticky copy).
class _Bar extends StatelessWidget {
  const _Bar({required this.label, required this.liftsOff});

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
      decoration: BoxDecoration(
        color: colors.surfaces[2],
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: colors.shadowColor.withValues(alpha: 0.18 * lift),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            label,
            style: text.caption.copyWith(fontWeight: text.emphasis),
          ),
        ),
      ),
    );
  }
}
