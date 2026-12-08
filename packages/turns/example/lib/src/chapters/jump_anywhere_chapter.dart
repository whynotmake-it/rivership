import 'dart:async';
import 'package:coil/coil.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/course/chapter_page.dart';
import 'package:turns_example/src/course/chat.dart';
import 'package:turns_example/src/course/compare.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// Chapter 3: 10,000 messages of different heights in a `ListView` and a
/// `TurnScrollView`. The main button sends only the TurnScrollView to a
/// message; the ListView goes there only when you ask it to, because its
/// jump freezes the app. Each pane then shows where it landed, its longest
/// frame and how many rows it built, all measured.
class JumpAnywhereChapter extends StatefulWidget {
  const JumpAnywhereChapter({super.key});

  @override
  State<JumpAnywhereChapter> createState() => _JumpAnywhereChapterState();
}

const _count = 10000;

/// Where each press goes, in turn.
const _targets = [4812, 9137, 1206, 7350];

final _subjects = [
  'The build',
  'Our demo',
  'The new logo',
  'Priya',
  'The cache',
  'Marco',
  'The release',
  'The intern',
  "Tuesday's standup",
  'The dashboard',
  'Lena',
  'The API',
];
final _verbs = [
  'needs another look at',
  'finally fixed',
  'broke',
  'is waiting on',
  'shipped',
  'reviewed',
  'cannot find',
  'renamed',
];
final _objects = [
  'the login flow',
  'the dark mode colors',
  'the flaky test',
  'the onboarding copy',
  'the billing page',
  'the search index',
  'the iOS build',
  'the release notes',
  'the font sizes',
  'the error messages',
];
final _tails = [
  'Can someone confirm before lunch?',
  'I left notes in the doc, mostly small things, nothing that blocks us.',
  'Not urgent.',
  'Let us pair on it tomorrow morning, once we both look at the logs.',
  'Thanks!',
  'More in the thread.',
];

/// A message that is different from its neighbours, with a length (one to
/// four lines) that comes from its number.
ChatLine _message(int id) {
  final h = _hash(id);
  final text = StringBuffer(
    '${_subjects[h % _subjects.length]} '
    '${_verbs[(h >> 4) % _verbs.length]} '
    '${_objects[(h >> 8) % _objects.length]}.',
  );
  final extra = (h >> 12) % 4;
  for (var i = 0; i < extra; i++) {
    text.write(' ${_tails[(h >> (16 + i * 3)) % _tails.length]}');
  }
  return ChatLine(
    id: id,
    text: text.toString(),
    mine: (h >> 20).isOdd,
    // A band of color every 250 messages, so a jump shows.
    day: (id - 1) ~/ 250,
  );
}

int _hash(int id) {
  var x = id * 0x9E3779B1;
  x = (x ^ (x >> 15)) * 0x85EBCA77;
  return (x ^ (x >> 13)) & 0x7FFFFFFF;
}

String _number(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// Where one jump in one pane ended up, and what it cost.
@immutable
class _Landing {
  const _Landing({
    required this.target,
    required this.landed,
    required this.built,
    required this.longestFrame,
  });

  final int target;

  /// The message at the top of the pane afterwards.
  final int? landed;

  /// How many rows the list built to get there.
  final int built;

  /// The longest frame while it went there: build, layout and paint.
  final Duration longestFrame;

  bool get exact => landed == target;
}

enum _ListKind {
  list('ListView', 'jumpTo(guess)'),
  turns('TurnScrollView', 'scrollTo(id)');

  const _ListKind(this.title, this.detail);

  final String title;
  final String detail;
}

/// Measures the longest frame while it runs: the time from the start of a
/// frame to the end of its build, layout and paint.
class _FrameMeter {
  final _watch = Stopwatch();
  var _running = false;
  var _longest = Duration.zero;

  void start() {
    _longest = Duration.zero;
    _running = true;
    _measureNextFrame();
  }

  void _measureNextFrame() {
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _watch
        ..reset()
        ..start();
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _watch.stop();
        if (_watch.elapsed > _longest) _longest = _watch.elapsed;
        if (_running) _measureNextFrame();
      });
    });
  }

  Duration stop() {
    _running = false;
    return _longest;
  }
}

class _JumpAnywhereChapterState extends State<JumpAnywhereChapter> {
  var _generation = 0;
  var _busy = false;

  /// Per pane: how many jumps it made, the message it last went to, and
  /// what that jump measured. Each pane jumps on its own button.
  final _jumps = [0, 0];
  final _targetsOf = <int?>[null, null];
  final _panes = [GlobalKey<_PaneState>(), GlobalKey<_PaneState>()];
  final _landings = <_Landing?>[null, null];

  int _nextFor(int pane) => _targets[_jumps[pane] % _targets.length];

  Future<void> _go(int pane) async {
    if (_busy) return;
    final target = _nextFor(pane);
    // Outline the target first, so that rebuild is not part of the jump.
    setState(() {
      _busy = true;
      _targetsOf[pane] = target;
      _landings[pane] = null;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final landing = await _panes[pane].currentState?.jumpTo(target);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _jumps[pane]++;
      _landings[pane] = landing;
    });
  }

  void _reset() => setState(() {
    _generation++;
    _jumps.fillRange(0, _jumps.length, 0);
    _targetsOf.fillRange(0, _targetsOf.length, null);
    _landings.fillRange(0, _landings.length, null);
  });

  @override
  Widget build(BuildContext context) {
    return ChapterPage(
      routeName: turnsJumpRouteName,
      actions: [
        CoilButton(
          key: const Key('chapter.jump.reset'),
          variant: CoilButtonVariant.ghost,
          size: CoilSize.compact,
          leading: const Icon(LucideIcons.rotateCcw, size: 14),
          onPressed: _reset,
          child: const Text('Reset'),
        ),
      ],
      stage: ComparePanes(
        children: [
          for (final (i, kind) in _ListKind.values.indexed)
            ComparePane(
              key: ValueKey(kind),
              title: kind.title,
              detail: kind.detail,
              turns: kind == _ListKind.turns,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _Pane(
                    key: _panes[i],
                    generation: _generation,
                    kind: kind,
                    target: _targetsOf[i],
                  ),
                  PositionedDirectional(
                    start: 8,
                    end: 8,
                    bottom: 8,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        if (_landings[i] case final landing?)
                          _LandingCard(
                            landing: landing,
                            turns: kind == _ListKind.turns,
                          ),
                        Builder(
                          builder: (context) {
                            final compact = PaneScale.compactOf(context);
                            final number = _number(_nextFor(i));
                            final list = kind == _ListKind.list;
                            return CoilButton(
                              key: Key(
                                list ? 'chapter.jump.list' : 'chapter.jump.go',
                              ),
                              size: CoilSize.compact,
                              leading: Icon(
                                list
                                    ? LucideIcons.triangleAlert
                                    : LucideIcons.locateFixed,
                                size: 14,
                              ),
                              onPressed: _busy ? null : () => unawaited(_go(i)),
                              child: Text(
                                switch ((list, compact)) {
                                  (false, _) => 'Go to $number',
                                  (true, true) => '$number · freezes',
                                  (true, false) =>
                                    'Go to $number (freezes the app)',
                                },
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      why: const ChapterWhy(
        text:
            "ListView can't target a message by ID, leaving you to guess an "
            'offset from the average row height. It then builds every row '
            'along the way in one frame, freezing the UI and landing off '
            'target.\n\n'
            "TurnScrollView's scrollTo looks up the message by itemId, "
            'recenters around it to build roughly one screen, and glides to '
            'an exact stop.',
      ),
      code: ValueNotifier(_code),
    );
  }
}

const _code = '''
// ListView: guess the offset. Every row on the way is laid out.
scroll.jumpTo((4812 - 1) * averageRowHeight);

// TurnScrollView: name the message.
TurnScrollView<int>(
  controller: controller,
  itemCount: 10000,
  itemId: (i) => i + 1,
  itemBuilder: (context, i) => Bubble(messages[i]),
);
await controller.scrollTo(4812);''';

/// One pane's list of 10,000 messages, opened at message 1, counting the
/// rows it builds.
class _Pane extends StatefulWidget {
  const _Pane({
    required this.generation,
    required this.kind,
    required this.target,
    super.key,
  });

  final int generation;
  final _ListKind kind;
  final int? target;

  @override
  State<_Pane> createState() => _PaneState();
}

class _PaneState extends State<_Pane> {
  var _probe = ReadingProbe();
  var _scroll = ScrollController();
  var _controller = TurnScrollController();

  /// Rows built since the last jump started.
  var _built = 0;
  var _counting = false;
  final _meter = _FrameMeter();

  @override
  void didUpdateWidget(_Pane old) {
    super.didUpdateWidget(old);
    if (old.generation != widget.generation) {
      _scroll.dispose();
      _controller.dispose();
      _scroll = ScrollController();
      _controller = TurnScrollController();
      _probe = ReadingProbe();
      _counting = false;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _controller.dispose();
    _meter.stop();
    super.dispose();
  }

  void _countBuild() {
    if (_counting) _built++;
  }

  /// The average height of the rows laid out now: what a ListView user
  /// would measure to turn a message number into an offset.
  double _averageRowExtent() {
    var total = 0.0;
    var rows = 0;
    for (var id = 1; id <= _count; id++) {
      final rect = _probe.rectOf(id);
      if (rect == null) {
        if (rows > 0) break;
        continue;
      }
      total += rect.height + _rowGap;
      rows++;
    }
    return rows == 0 ? 60 : total / rows;
  }

  /// The message at the top of the pane.
  int? _topMessage() {
    int? best;
    var bestTop = double.infinity;
    for (var id = 1; id <= _count; id++) {
      final rect = _probe.rectOf(id);
      if (rect == null || rect.bottom <= _topInset + 1) continue;
      if (rect.top > _probe.height) continue;
      if (rect.top < bestTop) {
        bestTop = rect.top;
        best = id;
      }
    }
    return best;
  }

  /// Goes to message [target] the way this pane's list can, and reports
  /// where it landed, how many rows it built and its longest frame.
  Future<_Landing> jumpTo(int target) async {
    final average = _averageRowExtent();
    _built = 0;
    _counting = true;
    _meter.start();
    switch (widget.kind) {
      case _ListKind.list:
        if (_scroll.hasClients) {
          final position = _scroll.position;
          position.jumpTo(
            ((target - 1) * average).clamp(
              position.minScrollExtent,
              position.maxScrollExtent,
            ),
          );
        }
        await WidgetsBinding.instance.endOfFrame;
      // A jump past the extent the list had estimated lands short;
      // clamping is part of the guess, so it stays.
      case _ListKind.turns:
        await _controller.scrollTo(target);
    }
    await WidgetsBinding.instance.endOfFrame;
    _counting = false;
    final longest = _meter.stop();
    return _Landing(
      target: target,
      landed: _topMessage(),
      built: _built,
      longestFrame: longest,
    );
  }

  Widget _row(BuildContext context, int index) {
    _countBuild();
    final line = _message(index + 1);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: _rowGap / 2),
      child: KeyedSubtree(
        key: _probe.keyFor(line.id),
        child: ChatBubble(line: line, reading: line.id == widget.target),
      ),
    );
  }

  static const _rowGap = 6.0;
  static const _topInset = 10.0;

  @override
  Widget build(BuildContext context) {
    final padding = PaneScale.compactOf(context)
        ? const EdgeInsets.fromLTRB(6, _topInset, 6, 10)
        : const EdgeInsets.fromLTRB(10, _topInset, 10, 12);
    final list = switch (widget.kind) {
      _ListKind.list => ListView.builder(
        key: ValueKey(widget.generation),
        controller: _scroll,
        padding: padding,
        itemCount: _count,
        itemBuilder: _row,
      ),
      _ListKind.turns => TurnScrollView<Object>(
        key: ValueKey(widget.generation),
        controller: _controller,
        itemCount: _count,
        itemId: (i) => i + 1,
        initialItemId: 1,
        initialAtBottom: false,
        itemSpacing: 0,
        padding: padding,
        itemBuilder: _row,
      ),
    };
    return KeyedSubtree(key: _probe.viewportKey, child: list);
  }
}

/// What one jump did, in one card over the bottom of its pane: where it
/// landed, its longest frame against the 16 ms a frame has, and the rows it
/// built.
class _LandingCard extends StatelessWidget {
  const _LandingCard({required this.landing, required this.turns});

  final _Landing landing;
  final bool turns;

  static const _budget = 16.0;

  /// A frame this long is a freeze you see. Shorter ones still show against
  /// the budget tick, but are not called out: debug builds run slower than
  /// release, and a cold first flight more so.
  static const _freeze = 100.0;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final ms = landing.longestFrame.inMicroseconds / 1000;
    final overBudget = ms > _freeze;
    final landed = landing.landed;
    final good = colors.brandInk;
    final bad = colors.error.on;
    final value = text.caption.tabular.copyWith(fontWeight: text.emphasis);

    Widget row(String label, Widget trailing) => Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.muted.caption,
          ),
        ),
        const SizedBox(width: 8),
        trailing,
      ],
    );

    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: colors.background,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(
              CoilTheme.radiiOf(context).item,
            ),
            side: BorderSide(color: colors.border),
          ),
          shadows: const [BoxShadow(color: Color(0x14000000), blurRadius: 10)],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              row(
                'Landed',
                Text(
                  switch (landed) {
                    null => 'lost',
                    _ when landing.exact => '#${_number(landed)}',
                    _ => '${_number((landed - landing.target).abs())} off',
                  },
                  style: value.copyWith(color: landing.exact ? good : bad),
                ),
              ),
              row(
                PaneScale.compactOf(context) ? 'Frame' : 'Longest frame',
                Text(
                  '${ms < 10 ? ms.toStringAsFixed(1) : ms.round()} ms',
                  style: value.copyWith(color: overBudget ? bad : good),
                ),
              ),
              _FrameBar(
                fraction: ms / (_budget * 4),
                budget: 0.25,
                color: overBudget ? bad : good,
              ),
              row(
                'Rows built',
                Text(
                  _number(landing.built),
                  style: value.copyWith(color: turns ? good : bad),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A bar filled to [fraction], with a tick at [budget]: the 16 ms a frame
/// has at 60 Hz.
class _FrameBar extends StatelessWidget {
  const _FrameBar({
    required this.fraction,
    required this.budget,
    required this.color,
  });

  final double fraction;
  final double budget;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    return ExcludeSemantics(
      child: SizedBox(
        height: 6,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: colors.fill,
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: width * fraction.clamp(0.02, 1),
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: color,
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
                Positioned(
                  left: width * budget - 0.5,
                  top: -1,
                  bottom: -1,
                  width: 1.5,
                  child: ColoredBox(color: colors.foreground),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
