import 'dart:async';

import 'package:coil/coil.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/course/chapter_page.dart';
import 'package:turns_example/src/course/chat.dart';
import 'package:turns_example/src/course/compare.dart';
import 'package:turns_example/src/course/zero_diagram.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// Chapter 1: the same chat in a `ListView`, a `ListView(reverse: true)`
/// and a `TurnScrollView`. Older messages load above the one you read, a
/// new one arrives below it, and each pane measures how far that moved it.
class BothEndsChapter extends StatefulWidget {
  const BothEndsChapter({super.key});

  @override
  State<BothEndsChapter> createState() => _BothEndsChapterState();
}

/// A week of a team chat, one day per page; every message is different,
/// so a day landing above you looks nothing like the one you were reading.
const _week = <List<(String, bool)>>[
  [
    ('Who has the keys to the van?', false),
    ('I do. Picking it up at 8.', true),
    ('Bring the long cables this time', false),
    ('Already packed', true),
    ('Legend', false),
  ],
  [
    ('Soundcheck moved to 4pm', false),
    ('Venue says load-in by 3', false),
    ('Works for me', true),
    ('Can someone grab the setlist printouts?', false),
    ('On it, 6 copies', true),
  ],
  [
    ('Rehearsal notes are in the doc', false),
    ('The bridge in song 3 is still rushed', false),
    ('Agreed, let us slow it to 92', true),
    ('Click track updated', false),
    ('Sounds much better now', true),
  ],
  [
    ('Merch boxes arrived!', false),
    ('How many shirts?', true),
    ('120, mostly medium', false),
    ('We will need a card reader', true),
    ('Ordered one, arrives Friday', false),
  ],
  [
    ('Card reader is here', false),
    ('Tested it, works', true),
    ('Doors at 7, we are on at 9', false),
    ('Dinner at the Thai place first?', true),
    ('Booked for six', false),
  ],
  [
    ('What a night. Thank you all', false),
    ('Best crowd so far', true),
    ('Sold 84 shirts!', false),
    ('Van is back at the lot', true),
    ('Sleeping until noon', false),
  ],
  [
    ('Photos from last night are up', false),
    ('The one from the balcony is great', true),
    ('Next show is in three weeks', false),
    ('Same setlist?', true),
    ('Let us swap in the new song', false),
  ],
];

/// What arrives below, one per press.
const _incoming = [
  'Does anyone have the venue contact?',
  'Found it, sending now',
  'Also, the van needs new tires',
  'I can take it on Tuesday',
  'Perfect, thanks',
  'Rehearsal Thursday at 7?',
];

const _perDay = 5;
const _initialDays = 3;

/// The message you start out reading: the third of Saturday.
final _startReading = _idOf(5, 2);

int _idOf(int day, int index) => day * _perDay + index + 1;

List<ChatLine> _day(int day) => [
  for (final (i, (text, mine)) in _week[day].indexed)
    ChatLine(id: _idOf(day, i), text: text, mine: mine, day: day),
];

/// The id of the [i]th message to arrive below.
int _incomingId(int i) => 1000 + i;

enum _Change { older, newer }

class _BothEndsChapterState extends State<BothEndsChapter> {
  var _firstDay = _week.length - _initialDays;
  var _arrived = 0;
  var _generation = 0;
  var _busy = false;

  /// The message that just arrived, growing in, until it has settled.
  int? _entering;

  final _probes = [ReadingProbe(), ReadingProbe(), ReadingProbe()];
  final _moves = <ReadingMove?>[null, null, null];

  late List<ChatLine> _messages = _build();

  /// The message you are reading in each pane.
  List<int> get _reading => [
    for (final move in _moves)
      switch (move?.id) {
        final int id => id,
        _ => _startReading,
      },
  ];

  List<ChatLine> _build() => [
    for (var day = _firstDay; day < _week.length; day++) ..._day(day),
    for (var i = 0; i < _arrived; i++)
      ChatLine(
        id: _incomingId(i),
        text: _incoming[i],
        mine: i.isOdd,
        day: _week.length - 1,
      ),
  ];

  Future<void> _apply(_Change change) async {
    if (_busy) return;
    _busy = true;
    final moves = await measureReadingMoves(
      reading: _reading,
      _probes,
      untilSettled: true,
      () {
        setState(() {
          switch (change) {
            case _Change.older:
              _firstDay--;
            case _Change.newer:
              _entering = _incomingId(_arrived);
              _arrived++;
          }
          _messages = _build();
        });
      },
    );
    _busy = false;
    if (!mounted) return;
    setState(() {
      _entering = null;
      for (var i = 0; i < moves.length; i++) {
        _moves[i] = moves[i];
      }
    });
  }

  void _reset() => setState(() {
    _firstDay = _week.length - _initialDays;
    _arrived = 0;
    _entering = null;
    _generation++;
    _moves.fillRange(0, _moves.length, null);
    for (final probe in _probes) {
      probe.clear();
    }
    _messages = _build();
  });

  @override
  Widget build(BuildContext context) {
    final canLoadOlder = _firstDay > 0;
    final canReceive = _arrived < _incoming.length;
    return ChapterPage(
      routeName: turnsBothEndsRouteName,
      actions: [
        CoilButton(
          key: const Key('chapter.both_ends.older'),
          size: CoilSize.compact,
          leading: const Icon(LucideIcons.arrowUpToLine, size: 14),
          onPressed: canLoadOlder
              ? () => unawaited(_apply(_Change.older))
              : null,
          child: Text(
            canLoadOlder
                ? 'Load ${chatDayNames[_firstDay - 1]} above'
                : 'Whole week loaded',
          ),
        ),
        CoilButton(
          key: const Key('chapter.both_ends.newer'),
          size: CoilSize.compact,
          leading: const Icon(LucideIcons.arrowDownToLine, size: 14),
          onPressed: canReceive ? () => unawaited(_apply(_Change.newer)) : null,
          child: const Text('New message below'),
        ),
        CoilButton(
          key: const Key('chapter.both_ends.reset'),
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
              move: _moves[i],
              onUserScroll: () {
                if (_moves[i] != null) setState(() => _moves[i] = null);
              },
              child: _ChatList(
                key: ValueKey((kind, _generation)),
                kind: kind,
                probe: _probes[i],
                messages: _messages,
                reading: _reading[i],
                entering: _entering,
              ),
            ),
        ],
      ),
      why: const ChapterWhy(
        diagram: ZeroDiagram(),
        text:
            'Scroll views hold a fixed distance from 0, meaning anything '
            'inserted inside that bracket shifts your message.\n\n'
            'ListView puts 0 at the top and reverse: true puts it at the '
            'bottom, leaving one end inside the bracket. TurnScrollView uses '
            "Flutter's Viewport(center:) to place 0 on a message in the "
            'middle, keeping both ends outside.',
      ),
      code: ValueNotifier(_code),
    );
  }
}

const _code = '''
// The same messages, changed the same way:
setState(() => messages.insertAll(0, olderDay)); // above
setState(() => messages.add(newMessage));        // below

ListView.builder(...);                // zero: the first message
ListView.builder(reverse: true, ...); // zero: the last message

TurnScrollView<int>(                  // zero: a message in the middle
  itemCount: messages.length,
  itemId: (i) => messages[i].id,      // which message is which
  itemBuilder: (context, i) => Bubble(messages[i]),
);''';

enum _ListKind {
  list('ListView', null),
  reversed('ListView', 'reverse: true'),
  turns('TurnScrollView', null);

  const _ListKind(this.title, this.detail);

  final String title;
  final String? detail;
}

/// One pane's list, opened with the message you are reading in its middle.
class _ChatList extends StatefulWidget {
  const _ChatList({
    required this.kind,
    required this.probe,
    required this.messages,
    required this.reading,
    required this.entering,
    super.key,
  });

  final _ListKind kind;
  final ReadingProbe probe;
  final List<ChatLine> messages;
  final int reading;

  /// The message that just arrived: it grows in, so you see each list make
  /// room for it.
  final int? entering;

  @override
  State<_ChatList> createState() => _ChatListState();
}

class _ChatListState extends State<_ChatList> {
  final _scroll = ScrollController();

  static const _padding = EdgeInsets.fromLTRB(10, 12, 10, 12);
  static const _cacheExtent = 1200.0;

  @override
  void initState() {
    super.initState();
    // Every list opens at the latest message, as a chat does, then scrolls
    // up to the message you are reading, the same way in all three.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = widget.probe.keyFor(_startReading).currentContext;
      if (!mounted || context == null) return;
      unawaited(Scrollable.ensureVisible(context, alignment: 0.5));
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Widget _message(BuildContext context, ChatLine line) {
    final message = Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: KeyedSubtree(
        key: widget.probe.keyFor(line.id),
        child: ChatBubble(line: line, reading: line.id == widget.reading),
      ),
    );
    if (line.id != widget.entering) return message;
    return _GrowIn(child: message);
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    final padding = PaneScale.compactOf(context)
        ? const EdgeInsets.fromLTRB(6, 10, 6, 10)
        : _padding;
    final list = switch (widget.kind) {
      _ListKind.list => ListView.builder(
        controller: _scroll,
        padding: padding,
        scrollCacheExtent: const ScrollCacheExtent.pixels(_cacheExtent),
        itemCount: messages.length,
        itemBuilder: (context, i) => _message(context, messages[i]),
      ),
      _ListKind.reversed => ListView.builder(
        controller: _scroll,
        reverse: true,
        padding: padding,
        scrollCacheExtent: const ScrollCacheExtent.pixels(_cacheExtent),
        itemCount: messages.length,
        itemBuilder: (context, i) =>
            _message(context, messages[messages.length - 1 - i]),
      ),
      _ListKind.turns => TurnScrollView<Object>(
        itemCount: messages.length,
        itemId: (i) => messages[i].id,
        itemSpacing: 0,
        padding: padding,
        scrollCacheExtent: const ScrollCacheExtent.pixels(_cacheExtent),
        itemBuilder: (context, i) => _message(context, messages[i]),
      ),
    };
    return KeyedSubtree(key: widget.probe.viewportKey, child: list);
  }
}

/// Grows [child] in from no height as it is first built, fading it in, so
/// the list makes room for it over a moment instead of in one frame.
class _GrowIn extends StatelessWidget {
  const _GrowIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SingleMotionBuilder(
    from: 0,
    value: 1,
    motion: changeMotionOf(context),
    child: child,
    builder: (context, value, child) {
      final shown = value.clamp(0.0, 1.0);
      return ClipRect(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: shown,
          child: Opacity(opacity: shown, child: child),
        ),
      );
    },
  );
}
