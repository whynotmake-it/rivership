import 'dart:async';
import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/course/chapter_page.dart';
import 'package:turns_example/src/course/chat.dart';
import 'package:turns_example/src/course/compare.dart';
import 'package:turns_example/src/course/settings_panel.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// Chapter 4: you send a question and a three-screen answer streams in, in
/// a `ListView(reverse: true)` and in a `TurnScrollView` with `pinnedId`.
///
/// Each pane says, measured live, whether your question is still on screen.
/// Under the panes, the two [TurnAnchorConfig] parameters are live sliders,
/// and the turns pane draws them: a line where the question rests
/// (`alignment`) and the band kept clear below a tall one
/// (`minTrailingFraction`).
class PinPromptChapter extends StatefulWidget {
  const PinPromptChapter({super.key});

  @override
  State<PinPromptChapter> createState() => _PinPromptChapterState();
}

const _history = [
  ChatLine(id: 1, text: 'I got a jar of sourdough starter from a friend'),
  ChatLine(id: 2, text: 'Nice. Is it bubbly yet?', mine: true, day: 1),
  ChatLine(id: 3, text: 'Not really. It smells a bit like nail polish'),
];

const _shortQuestion = ChatLine(
  id: 4,
  text: 'How do I bring my sourdough starter back to life?',
  mine: true,
  day: 1,
);

/// A question taller than half the screen, so `minTrailingFraction` has
/// something to do: a pasted feeding log. It is the same message as the
/// short one with more pasted in, so switching edits it in place.
const _tallQuestion = ChatLine(
  id: 4,
  text:
      'Here is my feeding log. What am I doing wrong?\n'
      'Mon 8:00  fed 1:1:1, rose 10%\n'
      'Mon 20:00  fed 1:1:1, no rise\n'
      'Tue 8:00  smells like nail polish\n'
      'Tue 20:00  fed 1:2:2, rose 20%\n'
      'Wed 8:00  grey liquid on top\n'
      'Wed 20:00  poured it off, fed 1:1:1\n'
      'Thu 8:00  a few bubbles\n'
      'Thu 20:00  fed with rye, rose 40%\n'
      'Fri 8:00  sank in the float test\n'
      'Fri 20:00  fed 1:2:2, kitchen at 19 °C\n'
      'Sat 8:00  rose 30%, then fell\n'
      'Sat 20:00  fed 1:1:1\n'
      'Sun 8:00  still sluggish',
  mine: true,
  day: 1,
);

/// Three screens at desktop size, so the room fills and then overflows.
const _answer = '''
Good news: a starter that smells like nail polish is hungry, not dead. That smell is an alcohol the yeast makes once it runs out of food. Here is how to wake it up over the next few days.

1. Discard most of it. Keep about 50 grams in a clean jar and throw the rest away, or bake pancakes with it. A smaller starter needs less flour to get a strong feeding.

2. Feed it equal weights. Add 50 grams of flour and 50 grams of water to the 50 grams you kept. Use lukewarm water, around 26 °C, and stir until no dry flour is left. Scrape down the sides so you can see how far it rises.

3. Mark the level. Put a rubber band around the jar at the top of the starter. Over the next hours, the band tells you how much it grew. A healthy starter doubles within four to eight hours at room temperature.

4. Keep it warm. Yeast slows down a lot below 21 °C. The top of the fridge, an oven with only the light on, or a spot near a radiator all work. Avoid direct sun, which can overheat it.

5. Repeat twice a day. Discard down to 50 grams and feed again every 12 hours. The first two days it may rise a lot and then do nothing: that early rise is often bacteria, not yeast. Keep going.

6. Switch some of the flour. If it is still sluggish after three days, use one part whole wheat or rye to three parts white flour. Whole grains bring more nutrients and wild yeast.

7. Watch for the peak. When it doubles reliably within six hours of a feeding, smells pleasantly sour, and has a domed top full of bubbles, it is ready to bake with.

8. Do the float test, if you like. Drop a spoonful into water. If it floats, there is enough gas in it to raise a dough. If it sinks, give it another feeding or two.

9. Store it once it is strong. Between bakes, keep it in the fridge and feed it once a week. Take it out the day before you bake and feed it twice at room temperature.

10. Know when to start over. Pink or orange streaks mean bad bacteria have taken over: throw it out. Grey liquid on top is only alcohol. Pour it off and feed.

Most starters come back within three to five days. Bake a simple loaf first, and write down the times and temperatures, so the next one is easier.''';

/// How long the answer takes to stream in.
const _streamDuration = Duration(seconds: 15);
const _tick = Duration(milliseconds: 50);

const _answerId = 'answer';

enum _Pane { reversed, turns }

class _PinPromptChapterState extends State<PinPromptChapter> {
  var _generation = 0;
  var _sent = false;
  var _written = 0;
  Timer? _stream;

  /// The frame time of the first frame after Send.
  Duration? _sentAt;

  /// Whether the question you send is the tall, pasted one.
  var _tall = false;

  /// The pin's configuration, live.
  var _config = TurnAnchorConfig.standard;

  final _probes = {for (final pane in _Pane.values) pane: ReadingProbe()};
  final _turnsController = TurnScrollController();
  final _code = ValueNotifier(_codeFor(TurnAnchorConfig.standard));

  /// When each pane lost your question after Send; missing while it is
  /// still on screen.
  final _questionGone = <_Pane, Duration>{};

  /// Panes you scrolled yourself while the answer streamed: from then on,
  /// where the question is is your doing, so they are no longer measured.
  final _scrolledByYou = <_Pane>{};

  bool get _streaming => _stream?.isActive ?? false;
  ChatLine get _question => _tall ? _tallQuestion : _shortQuestion;

  @override
  void dispose() {
    _stream?.cancel();
    _turnsController.dispose();
    _code.dispose();
    super.dispose();
  }

  List<_Item> get _items => [
    for (final line in _history) _Item.line(line),
    if (_sent) ...[
      _Item.line(_question),
      _Item.answer(_answer.substring(0, _written)),
    ],
  ];

  void _send() {
    final step =
        (_answer.length * _tick.inMilliseconds / _streamDuration.inMilliseconds)
            .ceil();
    setState(() {
      _sent = true;
      _written = 0;
      _questionGone.clear();
      _scrolledByYou.clear();
    });
    _sentAt = null;
    _stream = Timer.periodic(_tick, (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _written = math.min(_answer.length, _written + step));
      if (_written >= _answer.length) timer.cancel();
      _measureAfterFrame();
    });
    _measureAfterFrame();
  }

  void _skipToEnd() {
    _stream?.cancel();
    setState(() => _written = _answer.length);
    _measureAfterFrame();
  }

  void _reset() {
    _stream?.cancel();
    setState(() {
      _generation++;
      _sent = false;
      _written = 0;
      _questionGone.clear();
      _scrolledByYou.clear();
      for (final probe in _probes.values) {
        probe.clear();
      }
    });
  }

  /// Edits the question in place: same message, same pin, and the answer
  /// keeps streaming. turns re-pins it at its new height.
  void _setTall(bool tall) {
    if (tall == _tall) return;
    setState(() => _tall = tall);
    _measureAfterFrame();
  }

  void _setConfig(TurnAnchorConfig config) {
    setState(() => _config = config);
    _code.value = _codeFor(config);
  }

  void _onUserScroll(_Pane pane) {
    if (!_streaming || _scrolledByYou.contains(pane)) return;
    setState(() => _scrolledByYou.add(pane));
  }

  /// After the next frame, notes in each pane whether your question has
  /// left the screen.
  void _measureAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_sent) return;
      final now = SchedulerBinding.instance.currentSystemFrameTimeStamp;
      final elapsed = now - (_sentAt ??= now);
      var changed = false;
      for (final pane in _Pane.values) {
        if (_scrolledByYou.contains(pane)) continue;
        final probe = _probes[pane]!;
        final question = probe.rectOf(_question.id);
        final onScreen =
            question != null &&
            question.bottom > 0 &&
            question.top < probe.height;
        if (!onScreen && !_questionGone.containsKey(pane)) {
          _questionGone[pane] = elapsed;
          changed = true;
        }
      }
      if (changed) setState(() {});
    });
  }

  Widget? _verdictFor(_Pane pane) {
    if (!_sent || _scrolledByYou.contains(pane)) return null;
    return switch (_questionGone[pane]) {
      final gone? => VerdictBadge(
        good: false,
        label: 'Question gone after ${_seconds(gone)}',
      ),
      null => const VerdictBadge(good: true, label: 'Question in view'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return ChapterPage(
      routeName: turnsPinRouteName,
      stageHeight: 560,
      actions: [
        CoilButton(
          key: const Key('chapter.pin.send'),
          size: CoilSize.compact,
          leading: const Icon(LucideIcons.send, size: 14),
          onPressed: _sent ? null : _send,
          child: Text(_streaming ? 'Streaming…' : 'Send the question'),
        ),
        CoilButton(
          key: const Key('chapter.pin.skip'),
          variant: CoilButtonVariant.secondary,
          size: CoilSize.compact,
          leading: const Icon(LucideIcons.skipForward, size: 14),
          onPressed: _streaming ? _skipToEnd : null,
          child: const Text('Skip to end'),
        ),
        if (MediaQuery.sizeOf(context).width < 600)
          CoilButton.icon(
            key: const Key('chapter.pin.reset'),
            variant: CoilButtonVariant.ghost,
            size: CoilSize.compact,
            semanticLabel: 'Reset',
            icon: const Icon(LucideIcons.rotateCcw, size: 14),
            onPressed: _sent ? _reset : null,
          )
        else
          CoilButton(
            key: const Key('chapter.pin.reset'),
            variant: CoilButtonVariant.ghost,
            size: CoilSize.compact,
            leading: const Icon(LucideIcons.rotateCcw, size: 14),
            onPressed: _sent ? _reset : null,
            child: const Text('Reset'),
          ),
      ],
      stage: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ComparePanes(
              children: [
                ComparePane(
                  key: const ValueKey(_Pane.reversed),
                  title: 'ListView',
                  detail: 'reverse: true',
                  verdict: _verdictFor(_Pane.reversed),
                  onUserScroll: () => _onUserScroll(_Pane.reversed),
                  child: _ReversedList(
                    key: ValueKey(('reversed', _generation)),
                    probe: _probes[_Pane.reversed]!,
                    items: items,
                  ),
                ),
                ComparePane(
                  key: const ValueKey(_Pane.turns),
                  title: 'TurnScrollView',
                  detail: 'pinnedId',
                  turns: true,
                  verdict: _verdictFor(_Pane.turns),
                  onUserScroll: () => _onUserScroll(_Pane.turns),
                  child: _PinnedList(
                    key: ValueKey(('turns', _generation)),
                    probe: _probes[_Pane.turns]!,
                    controller: _turnsController,
                    items: items,
                    pinnedId: _sent ? _question.id : null,
                    config: _config,
                  ),
                ),
              ],
            ),
          ),
          _PinControls(
            tall: _tall,
            config: _config,
            onTall: _setTall,
            onConfig: _setConfig,
          ),
        ],
      ),
      why: const ChapterWhy(
        text:
            'With reverse: true, ListView anchors to the bottom and pushes '
            'your question off the top as the reply streams in.\n\n'
            'With pinnedId, TurnScrollView rests the question at alignment '
            'and reserves blank space below that shrinks as the answer '
            'grows, preventing scroll jumps. For tall questions, '
            "TurnAnchorConfig's minTrailingFraction keeps enough of the "
            'viewport clear underneath.',
      ),
      code: _code,
    );
  }
}

String _seconds(Duration d) =>
    '${(d.inMilliseconds / 1000).toStringAsFixed(1)} s';

String _fraction(double value) => value.toStringAsFixed(2);

String _codeFor(TurnAnchorConfig config) {
  final trailing = config.minTrailingFraction;
  return '''
TurnScrollView<int>(
  itemCount: messages.length,
  itemId: (i) => messages[i].id,
  pinnedId: question.id,
  anchorConfig: TurnAnchorConfig(
    alignment: ${_fraction(config.alignment)},
    minTrailingFraction: ${trailing == null ? 'null' : _fraction(trailing)},
  ),
  itemBuilder: (context, i) => Message(messages[i]),
);''';
}

/// The question to send and the pin's two parameters, under the panes.
class _PinControls extends StatelessWidget {
  const _PinControls({
    required this.tall,
    required this.config,
    required this.onTall,
    required this.onConfig,
  });

  final bool tall;
  final TurnAnchorConfig config;
  final ValueChanged<bool> onTall;
  final ValueChanged<TurnAnchorConfig> onConfig;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final question = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Text('Question', style: text.muted.caption),
        CoilToggleGroup<bool>(
          key: const Key('chapter.pin.question'),
          size: CoilSize.compact,
          semanticLabel: 'Question',
          values: {tall},
          onChanged: (values) {
            final picked = values.difference({tall});
            if (picked.isNotEmpty) onTall(picked.first);
          },
          options: const [
            CoilOption(value: false, label: Text('Short')),
            CoilOption(value: true, label: Text('Tall')),
          ],
        ),
      ],
    );
    final alignment = SettingSlider(
      key: const Key('chapter.pin.alignment'),
      label: 'alignment',
      marker: _alignmentColor(context),
      value: config.alignment,
      min: 0,
      max: 0.6,
      divisions: 12,
      format: _fraction,
      onChanged: (v) => onConfig(config.copyWith(alignment: v)),
    );
    final trailing = SettingSlider(
      key: const Key('chapter.pin.trailing'),
      label: 'minTrailingFraction',
      marker: _trailingColor(context),
      value: config.minTrailingFraction ?? 0,
      min: 0,
      max: 0.8,
      divisions: 16,
      format: (v) => v == 0 ? 'null' : _fraction(v),
      onChanged: (v) =>
          onConfig(config.copyWith(minTrailingFraction: v == 0 ? null : v)),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 560) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 6,
                children: [
                  Align(alignment: Alignment.centerLeft, child: question),
                  alignment,
                  trailing,
                ],
              );
            }
            return Row(
              spacing: 16,
              children: [
                question,
                Expanded(child: alignment),
                Expanded(child: trailing),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The colors the two parameters are drawn in, on the stage and on their
/// sliders.
Color _alignmentColor(BuildContext context) =>
    CoilTheme.of(context).colors.brandInk;
Color _trailingColor(BuildContext context) => chatDayInk(context, 2);

/// One row in either list: a chat message, or the answer streamed so far.
@immutable
class _Item {
  const _Item.line(ChatLine this.line) : answer = null;
  const _Item.answer(String this.answer) : line = null;

  final ChatLine? line;
  final String? answer;

  Object get id => line?.id ?? _answerId;
}

Widget _buildItem(_Item item, ReadingProbe probe) => KeyedSubtree(
  key: probe.keyFor(item.id),
  child: switch (item) {
    // The question changes between short and tall in place: its size
    // springs, so turns re-pins it frame by frame instead of in one jump.
    _Item(line: final line?) => CoilSizeSwitcher(
      contentKey: line.text,
      child: ChatBubble(line: line),
    ),
    _Item(answer: final answer?) => _Answer(text: answer),
    _ => const SizedBox.shrink(),
  },
);

/// The answer, plain paragraphs, as an assistant writes them.
class _Answer extends StatelessWidget {
  const _Answer({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final styles = CoilTheme.textOf(context);
    final compact = PaneScale.compactOf(context);
    return Text(
      text.isEmpty ? '…' : text,
      style: (compact ? styles.caption : styles.body).copyWith(height: 1.45),
    );
  }
}

EdgeInsets _paddingOf(BuildContext context) => PaneScale.compactOf(context)
    ? const EdgeInsets.fromLTRB(8, 10, 8, 10)
    : const EdgeInsets.all(12);

/// The usual chat setup: a reversed `ListView`, at its bottom.
class _ReversedList extends StatelessWidget {
  const _ReversedList({
    required this.probe,
    required this.items,
    super.key,
  });

  final ReadingProbe probe;
  final List<_Item> items;

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: probe.viewportKey,
    child: ListView.builder(
      reverse: true,
      padding: _paddingOf(context),
      scrollCacheExtent: const ScrollCacheExtent.pixels(400),
      itemCount: items.length,
      itemBuilder: (context, i) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: _buildItem(items[items.length - 1 - i], probe),
      ),
    ),
  );
}

/// A `TurnScrollView` that pins your question, with its [config] drawn in
/// a thin gutter beside it: where the question rests, and the stretch kept
/// clear below a tall one.
class _PinnedList extends StatelessWidget {
  const _PinnedList({
    required this.probe,
    required this.controller,
    required this.items,
    required this.pinnedId,
    required this.config,
    super.key,
  });

  final ReadingProbe probe;
  final TurnScrollController controller;
  final List<_Item> items;
  final Object? pinnedId;
  final TurnAnchorConfig config;

  /// The gutter the markers sit in, left of the messages.
  static const _gutter = 14.0;

  @override
  Widget build(BuildContext context) {
    final padding = _paddingOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        KeyedSubtree(
          key: probe.viewportKey,
          child: TurnScrollView<Object>(
            controller: controller,
            itemCount: items.length,
            itemId: (i) => items[i].id,
            pinnedId: pinnedId,
            anchorConfig: config,
            itemSpacing: 12,
            padding: padding.copyWith(left: padding.left + _gutter),
            scrollCacheExtent: const ScrollCacheExtent.pixels(400),
            itemBuilder: (context, i) => _buildItem(items[i], probe),
          ),
        ),
        IgnorePointer(
          child: CustomPaint(
            painter: _ConfigPainter(
              config: config,
              top: padding.top,
              bottom: padding.bottom,
              gutter: _gutter,
              alignment: _alignmentColor(context),
              trailing: _trailingColor(context),
            ),
          ),
        ),
      ],
    );
  }
}

/// Draws a [TurnAnchorConfig] in the gutter: a marker where the pinned
/// question's top rests (`alignment`), and a bracket over the bottom
/// stretch a tall question's bottom stays above (`minTrailingFraction`).
/// A faint line carries each across the pane.
class _ConfigPainter extends CustomPainter {
  const _ConfigPainter({
    required this.config,
    required this.top,
    required this.bottom,
    required this.gutter,
    required this.alignment,
    required this.trailing,
  });

  final TurnAnchorConfig config;
  final double top;
  final double bottom;
  final double gutter;
  final Color alignment;
  final Color trailing;

  @override
  void paint(Canvas canvas, Size size) {
    final usable = size.height - top - bottom;
    if (usable <= 0) return;
    final x = gutter / 2 + 2;

    final fraction = config.minTrailingFraction;
    if (fraction != null && fraction > 0) {
      final from = size.height - bottom - usable * fraction;
      final to = size.height - bottom;
      final paint = Paint()
        ..color = trailing
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas
        ..drawLine(Offset(x, from), Offset(x, to), paint)
        ..drawLine(Offset(x, from), Offset(x + 5, from), paint)
        ..drawLine(Offset(x, to), Offset(x + 5, to), paint);
      _dashed(canvas, from, x + 8, size.width, trailing.withValues(alpha: 0.3));
    }

    final restY = top + usable * config.alignment;
    canvas.drawPath(
      Path()
        ..moveTo(x - 3, restY - 5)
        ..lineTo(x + 4, restY)
        ..lineTo(x - 3, restY + 5)
        ..close(),
      Paint()..color = alignment,
    );
    _dashed(canvas, restY, x + 8, size.width, alignment.withValues(alpha: 0.3));
  }

  void _dashed(Canvas canvas, double y, double from, double to, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var x = from; x < to; x += 8) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, to), y), paint);
    }
  }

  @override
  bool shouldRepaint(_ConfigPainter old) =>
      old.config != config ||
      old.top != top ||
      old.bottom != bottom ||
      old.alignment != alignment ||
      old.trailing != trailing;
}
