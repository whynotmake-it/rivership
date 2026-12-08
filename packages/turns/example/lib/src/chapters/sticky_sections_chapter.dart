import 'dart:async';

import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/course/chapter_page.dart';
import 'package:turns_example/src/course/chat.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// Chapter 6: a week of a group chat in a `TurnScrollView.sectioned`, with
/// one day header that reads its role from `TurnSectionHeader`: a line in
/// the list, a floating pill at the top, pushed away by the next day.
///
/// A toggle shows one live readout of what the floating header reads.
class StickySectionsChapter extends StatefulWidget {
  const StickySectionsChapter({super.key});

  @override
  State<StickySectionsChapter> createState() => _StickySectionsChapterState();
}

/// A week of a community garden's group chat: every message different, and
/// days of different lengths, so headers pass at different rhythms.
const _week = <List<(String, bool)>>[
  [
    ('Who is watering this week?', false),
    ('I can do Monday and Tuesday', true),
    ('I will take Wednesday', false),
    ('Thursday is mine', false),
    ('Great, the rota is full', true),
    ('Remember the tomatoes need extra', false),
  ],
  [
    ('The new compost bin arrived', false),
    ('Where do we put it?', true),
    ('Behind the shed, out of the sun', false),
    ('I will carry it over after work', true),
    ('Need a hand? I finish at 5', false),
  ],
  [
    ('Slugs got into the lettuce again', false),
    ('Copper tape works for us at home', true),
    ('Beer traps worked last year', false),
    ('Let us try both and compare', true),
    ('Science!', false),
    ('I will buy the tape on the way', true),
    ('Saving the bottle caps for the traps', false),
  ],
  [
    ('First strawberries are red', false),
    ('Do not let the birds see them', true),
    ('Net is up since this morning', false),
    ('You are a hero', true),
  ],
  [
    ('Open day is tomorrow at 10', false),
    ('I baked two lemon cakes', true),
    ('Can someone print the plant labels?', false),
    ('On it, 40 labels', true),
    ('Chairs are in the shed', false),
    ('Bringing a gazebo in case of rain', false),
  ],
  [
    ('So many visitors today!', false),
    ('All the cake was gone by noon', true),
    ('Three people asked to join', false),
    ('We should start a waiting list', true),
    ('Making one tonight', false),
    ('The kids loved the worm farm', true),
    ('Best open day yet', false),
  ],
  [
    ('Quiet morning, just weeding', false),
    ('Photos from yesterday are in the album', true),
    ('The one with the sunflowers is lovely', false),
    ('Next work day in two weeks?', true),
    ('Saturday the 14th works for me', false),
  ],
];

/// The day Jump goes to.
const _jumpDay = 2;

int _idOf(int day, int index) => day * 100 + index + 1;

final _messages = <ChatLine>[
  for (final (day, lines) in _week.indexed)
    for (final (i, (text, mine)) in lines.indexed)
      ChatLine(id: _idOf(day, i), text: text, mine: mine, day: day),
];

/// What a floating copy last read from its context.
@immutable
class _Reading {
  const _Reading({required this.day, required this.slot, required this.push});

  final int day;
  final double slot;
  final double push;

  @override
  bool operator ==(Object other) =>
      other is _Reading &&
      other.day == day &&
      other.slot == slot &&
      other.push == push;

  @override
  int get hashCode => Object.hash(day, slot, push);
}

/// What every floating copy on screen reads, by day. While one day hands
/// over to the next, two copies float for a moment.
class _Readings extends ChangeNotifier {
  final _byDay = <int, _Reading>{};

  /// The copy in charge: the one pushed least.
  _Reading? get current {
    _Reading? best;
    for (final reading in _byDay.values) {
      if (best == null || reading.push > best.push) best = reading;
    }
    return best;
  }

  var _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void report(_Reading reading) {
    if (_disposed || _byDay[reading.day] == reading) return;
    _byDay[reading.day] = reading;
    notifyListeners();
  }

  void forget(int day) {
    if (!_disposed && _byDay.remove(day) != null) notifyListeners();
  }
}

class _StickySectionsChapterState extends State<StickySectionsChapter> {
  final _controller = TurnScrollController();
  final _readings = _Readings();
  var _showState = false;

  @override
  void dispose() {
    _readings.dispose();
    _controller.dispose();
    super.dispose();
  }

  Widget _header(BuildContext context, int day) =>
      _DayHeader(day: day, readings: _readings);

  @override
  Widget build(BuildContext context) => ChapterPage(
    routeName: turnsSectionsRouteName,
    actions: [
      CoilButton(
        key: const Key('chapter.sections.jump'),
        size: CoilSize.compact,
        leading: const Icon(LucideIcons.calendarDays, size: 14),
        onPressed: () => unawaited(_controller.scrollTo(_idOf(_jumpDay, 0))),
        child: Text('Jump to ${chatDayNames[_jumpDay]}'),
      ),
      CoilButton(
        key: const Key('chapter.sections.latest'),
        variant: CoilButtonVariant.secondary,
        size: CoilSize.compact,
        leading: const Icon(LucideIcons.arrowDownToLine, size: 14),
        onPressed: () => unawaited(_controller.scrollToBottom()),
        child: const Text('Back to today'),
      ),
      CoilButton(
        key: const Key('chapter.sections.state'),
        variant: CoilButtonVariant.ghost,
        size: CoilSize.compact,
        selected: _showState,
        leading: const Icon(LucideIcons.scanEye, size: 14),
        onPressed: () => setState(() => _showState = !_showState),
        child: const Text('Show header state'),
      ),
    ],
    stage: Stack(
      fit: StackFit.expand,
      children: [
        TurnScrollView<int>.sectioned(
          controller: _controller,
          itemCount: _messages.length,
          itemId: (i) => _messages[i].id,
          sectionId: (i) => _messages[i].day,
          itemSpacing: 6,
          sectionHeaderSpacing: 6,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          sectionHeaderBuilder: _header,
          stuckSectionHeaderBuilder: _header,
          itemBuilder: (context, i) => ChatBubble(line: _messages[i]),
        ),
        if (_showState)
          PositionedDirectional(
            end: 10,
            bottom: 10,
            child: IgnorePointer(child: _Readout(readings: _readings)),
          ),
      ],
    ),
    stageHeight: 500,
    why: const ChapterWhy(
      text:
          'Doing sticky day headers with ListView means hand-building '
          'slivers for every day. TurnScrollView.sectioned starts a new '
          'section wherever sectionId changes and floats the active header '
          'at the top.\n\n'
          "Your header reads whether it's floating and how far the next day "
          'is pushing it from context via TurnSectionHeader.',
    ),
    code: ValueNotifier(_code),
  );
}

const _code = '''
TurnScrollView<int>.sectioned(
  itemCount: messages.length,
  itemId: (i) => messages[i].id,
  sectionId: (i) => messages[i].day, // a new header where this changes
  sectionHeaderBuilder: (context, day) => DayHeader(day),
  itemBuilder: (context, i) => Bubble(messages[i]),
);

// Inside DayHeader:
final floating = TurnSectionHeader.isStickyOf(context);
final pushed = TurnSectionHeader.pushOffsetOf(context);''';

/// A day header in all three roles.
///
/// Inline, a line in the day's color with its name in a pill. Stuck, the
/// same line with an empty gap, because the pill floats at the top. Sticky,
/// only the pill, which lifts as its day scrolls under it and fades as the
/// next day pushes it away.
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.day, required this.readings});

  final int day;
  final _Readings readings;

  static const height = 40.0;

  @override
  Widget build(BuildContext context) {
    final sticky = TurnSectionHeader.isStickyOf(context);
    final stuck = TurnSectionHeader.isStuckOf(context);
    return SizedBox(
      height: height,
      child: sticky
          ? _Reporter(
              day: day,
              readings: readings,
              child: Center(child: _FloatingPill(day: day)),
            )
          : _DayLine(day: day, gap: stuck),
    );
  }
}

/// A line in the day's color with its pill in a gap; with [gap], the gap
/// stays empty.
class _DayLine extends StatelessWidget {
  const _DayLine({required this.day, this.gap = false});

  final int day;
  final bool gap;

  @override
  Widget build(BuildContext context) {
    Widget rule() => Expanded(
      child: ColoredBox(
        color: chatDayInk(context, day).withValues(alpha: 0.35),
        child: const SizedBox(height: 1),
      ),
    );
    return Row(
      children: [
        rule(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Visibility.maintain(
            visible: !gap,
            child: _Pill(day: day),
          ),
        ),
        rule(),
      ],
    );
  }
}

/// The day's name in a pill tinted like its messages.
class _Pill extends StatelessWidget {
  const _Pill({required this.day, this.lift = 0});

  final int day;

  /// 0 resting in the line, 1 fully lifted off it, with a shadow.
  final double lift;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: chatDayColor(context, day),
        shape: StadiumBorder(
          side: BorderSide(
            color: chatDayInk(context, day).withValues(alpha: 0.25),
          ),
        ),
        shadows: [
          if (lift > 0)
            BoxShadow(
              color: colors.shadowColor.withValues(alpha: 0.2 * lift),
              blurRadius: 10 * lift,
              offset: Offset(0, 3 * lift),
            ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        child: Text(
          chatDayNames[day],
          style: text.caption.copyWith(
            fontWeight: text.emphasis,
            color: chatDayInk(context, day),
          ),
        ),
      ),
    );
  }
}

/// The sticky copy's pill. Only this widget follows the scroll: it lifts
/// off as its day scrolls under the top (slotOffsetOf) and fades as the
/// next day pushes it away (pushOffsetOf).
class _FloatingPill extends StatelessWidget {
  const _FloatingPill({required this.day});

  final int day;

  @override
  Widget build(BuildContext context) {
    final slot = TurnSectionHeader.slotOffsetOf(context);
    final push = TurnSectionHeader.pushOffsetOf(context);
    final lift = slot.isInfinite ? 1.0 : (-slot / 16).clamp(0.0, 1.0);
    final away = (-push / _DayHeader.height).clamp(0.0, 1.0);
    return Opacity(
      opacity: 1 - 0.6 * away,
      child: Transform.scale(
        scale: 1 - 0.08 * away,
        child: _Pill(day: day, lift: lift),
      ),
    );
  }
}

/// Tells the chapter what a floating copy reads, after the frame, for the
/// readout; forgets it when the copy goes.
class _Reporter extends StatefulWidget {
  const _Reporter({
    required this.day,
    required this.readings,
    required this.child,
  });

  final int day;
  final _Readings readings;
  final Widget child;

  @override
  State<_Reporter> createState() => _ReporterState();
}

class _ReporterState extends State<_Reporter> {
  @override
  void didUpdateWidget(_Reporter oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The same floating copy can go on to float another day.
    if (oldWidget.day != widget.day) {
      final readings = oldWidget.readings;
      final day = oldWidget.day;
      WidgetsBinding.instance.addPostFrameCallback((_) => readings.forget(day));
    }
  }

  @override
  void dispose() {
    final readings = widget.readings;
    final day = widget.day;
    WidgetsBinding.instance.addPostFrameCallback((_) => readings.forget(day));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reading = _Reading(
      day: widget.day,
      slot: TurnSectionHeader.slotOffsetOf(context),
      push: TurnSectionHeader.pushOffsetOf(context),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.readings.report(reading);
    });
    return widget.child;
  }
}

/// What the floating header reads, live: the two offsets it draws with.
class _Readout extends StatelessWidget {
  const _Readout({required this.readings});

  final _Readings readings;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final mono = monoStyle(text.micro).tabular.copyWith(fontSize: 11);
    return ListenableBuilder(
      listenable: readings,
      builder: (context, _) {
        final current = readings.current;
        String px(double v) => v.isInfinite ? '−∞' : '${v.round()} px';
        final rows = [
          ('slotOffsetOf', current == null ? '–' : px(current.slot)),
          ('pushOffsetOf', current == null ? '–' : px(current.push)),
        ];
        return DecoratedBox(
          key: const Key('chapter.sections.readout'),
          decoration: ShapeDecoration(
            color: colors.background,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: colors.border),
            ),
            shadows: [
              BoxShadow(
                color: colors.shadowColor.withValues(alpha: 0.12),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: 3,
              children: [
                Text(
                  current == null
                      ? 'No floating header'
                      : '${chatDayNames[current.day]} is floating',
                  style: text.caption.copyWith(fontWeight: text.emphasis),
                ),
                for (final (name, value) in rows)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 100,
                        child: Text(
                          name,
                          style: mono.copyWith(color: colors.mutedForeground),
                        ),
                      ),
                      Text(
                        value,
                        style: mono.copyWith(
                          color: colors.brandInk,
                          fontWeight: text.emphasis,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
