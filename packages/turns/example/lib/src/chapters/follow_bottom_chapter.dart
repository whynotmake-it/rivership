import 'dart:async';

import 'package:coil/coil.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/course/chapter_page.dart';
import 'package:turns_example/src/course/chat.dart';
import 'package:turns_example/src/course/compare.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// Chapter 5: a group chat keeps getting new messages in a
/// `TurnScrollView(followBottom: true)`. A checklist ticks itself from what
/// the list really did: it followed the newest message, it let go when you
/// scrolled up and held the message you were reading still, and it
/// followed again once you came back.
class FollowBottomChapter extends StatefulWidget {
  const FollowBottomChapter({super.key});

  @override
  State<FollowBottomChapter> createState() => _FollowBottomChapterState();
}

/// Who wrote a message; each gets their own tint.
enum _Who { ada, ben, chloe, you }

/// One message of the launch watch party.
@immutable
class _Message {
  const _Message(this.who, this.text, {this.photo});

  final _Who who;
  final String text;

  /// A photo's caption, for a photo message.
  final String? photo;
}

/// Already in the chat when the chapter opens.
const _earlier = [
  _Message(_Who.ada, 'Stream is up, link in the channel description'),
  _Message(_Who.ben, 'Snacks secured'),
  _Message(_Who.you, 'Joining from the train, might drop out'),
  _Message(_Who.chloe, 'Weather looks clear at the pad'),
  _Message(_Who.ada, 'T minus 20 minutes'),
  _Message(_Who.ben, 'Is this the one with the reused booster?'),
  _Message(
    _Who.chloe,
    'Yes, its fourth flight. They caught it on a barge last time, which '
    'still feels like science fiction to me.',
  ),
  _Message(_Who.you, 'Fourth! Wild'),
];

/// What arrives, one about every 1.2 seconds, after Start.
const _incoming = [
  _Message(_Who.ada, 'Weather is go'),
  _Message(_Who.ben, 'Range is go'),
  _Message(_Who.chloe, 'Here is the view from the causeway', photo: 'causeway'),
  _Message(_Who.you, 'That light is unreal'),
  _Message(_Who.ada, 'T minus 10 minutes, fueling done'),
  _Message(
    _Who.ben,
    'Fun fact: the liquid oxygen is so cold that the vapor you see venting '
    'off the side is just frozen air from around the rocket.',
  ),
  _Message(_Who.chloe, 'Hold hold hold'),
  _Message(_Who.ada, 'Just a sensor check, they are resuming'),
  _Message(_Who.you, 'Phew'),
  _Message(_Who.ben, 'Terminal count'),
  _Message(_Who.chloe, 'T minus 60 seconds'),
  _Message(_Who.ada, '10'),
  _Message(_Who.ben, '5'),
  _Message(_Who.chloe, 'LIFTOFF'),
  _Message(_Who.you, 'Look at it go', photo: 'liftoff'),
  _Message(_Who.ada, 'Max Q, the point of most stress on the rocket'),
  _Message(_Who.ben, 'Engine cutoff, stage separation'),
  _Message(
    _Who.chloe,
    'Second stage is lit, and the booster is turning around to fly back. '
    'Watch the left side of the stream for the landing burn.',
  ),
  _Message(_Who.you, 'Booster coming home', photo: 'booster'),
  _Message(_Who.ada, 'Landing burn'),
  _Message(_Who.ben, 'TOUCHDOWN'),
  _Message(_Who.chloe, 'Five flights for that booster now'),
  _Message(_Who.you, 'Same time next month?'),
  _Message(_Who.ada, 'I will bring better snacks'),
];

const _interval = Duration(milliseconds: 1200);

/// How long after a message arrives to check whether it is in view: the
/// spring has landed by then, and the next one has not arrived yet.
const _settle = Duration(milliseconds: 800);

/// The three things to try, in order.
enum _Step {
  follow(
    'Watch it follow',
    'Press Start and let a few new messages arrive.',
  ),
  release(
    'Scroll up to release',
    'Scroll up to an older message. New ones arrive below without moving your '
        'spot.',
  ),
  rearm(
    'Return to the bottom',
    'Scroll back down or tap Jump to latest to start following again.',
  ),
  ;

  const _Step(this.title, this.hint);

  final String title;
  final String hint;
}

class _FollowBottomChapterState extends State<FollowBottomChapter> {
  var _generation = 0;
  final _probe = ReadingProbe();
  var _controller = TurnScrollController();

  /// How many of [_incoming] have arrived.
  var _arrived = 0;
  Timer? _feed;

  /// Checks whether the newest message was followed into view.
  Timer? _settleCheck;

  /// Whether the list is following the bottom, as the package describes
  /// it: any scroll of yours lets go, and coming to rest at the bottom (or
  /// Jump to latest) takes it up again.
  var _following = true;

  /// Messages that arrived since you let go.
  var _newBelow = 0;

  /// What the last message to arrive while you were away did to the one
  /// you were reading.
  ReadingMove? _lastMove;

  /// Messages followed into view in a row, measured.
  var _followed = 0;

  final _done = <_Step>{};

  bool get _running => _feed?.isActive ?? false;
  bool get _exhausted => _arrived >= _incoming.length;

  @override
  void dispose() {
    _feed?.cancel();
    _settleCheck?.cancel();
    _controller.dispose();
    super.dispose();
  }

  List<_Message> get _messages => [..._earlier, ..._incoming.take(_arrived)];

  int _idOf(int index) => index + 1;

  void _toggle() {
    if (_running) {
      _feed?.cancel();
      setState(() {});
      return;
    }
    _feed = Timer.periodic(_interval, (_) => unawaited(_arrive()));
    setState(() {});
    unawaited(_arrive());
  }

  Future<void> _arrive() async {
    if (!mounted) return;
    if (_exhausted) {
      _feed?.cancel();
      setState(() {});
      return;
    }
    final newest = _idOf(_earlier.length + _arrived);
    if (!_following) {
      final moves = await measureReadingMoves(
        [_probe],
        () => setState(() => _arrived++),
        reading: [_lastMove?.id],
      );
      if (!mounted) return;
      final move = moves.single;
      setState(() {
        _newBelow++;
        _followed = 0;
        _lastMove = move;
        if (move != null &&
            move.stayed &&
            !_probe.isOnScreen(newest) &&
            _done.contains(_Step.follow)) {
          _done.add(_Step.release);
        }
      });
      return;
    }
    setState(() => _arrived++);
    _settleCheck?.cancel();
    _settleCheck = Timer(_settle, () => _checkFollowed(newest));
  }

  /// Whether message [newest] was followed fully into view.
  void _checkFollowed(int newest) {
    if (!mounted || !_following) return;
    final rect = _probe.rectOf(newest);
    final inView =
        rect != null && rect.top >= 0 && rect.bottom <= _probe.height + 0.5;
    setState(() {
      _followed = inView ? _followed + 1 : 0;
      if (_followed >= 2) {
        if (!_done.contains(_Step.follow)) {
          _done.add(_Step.follow);
        } else if (_done.contains(_Step.release)) {
          _done.add(_Step.rearm);
        }
      }
    });
  }

  void _letGo() {
    if (!_following) return;
    setState(() {
      _following = false;
      _newBelow = 0;
      _followed = 0;
      _lastMove = null;
    });
  }

  void _takeUp() {
    if (_following) return;
    setState(() {
      _following = true;
      _newBelow = 0;
      _followed = 0;
      _lastMove = null;
    });
  }

  bool _onScrollEnd(ScrollEndNotification notification) {
    if (_controller.hasClients && _controller.distanceFromBottom.value < 1) {
      _takeUp();
    }
    return false;
  }

  Future<void> _jumpToLatest() async {
    await _controller.scrollToBottom().ended;
    if (mounted) _takeUp();
  }

  void _reset() {
    _feed?.cancel();
    _settleCheck?.cancel();
    final old = _controller;
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    setState(() {
      _generation++;
      _controller = TurnScrollController();
      _arrived = 0;
      _following = true;
      _newBelow = 0;
      _followed = 0;
      _lastMove = null;
      _done.clear();
      _probe.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = _messages;
    final current = _Step.values
        .where((step) => !_done.contains(step))
        .firstOrNull;
    final checklist = _Checklist(done: _done, current: current);
    return ChapterPage(
      routeName: turnsFollowRouteName,
      stageHeight: 500,
      actions: [
        CoilButton(
          key: const Key('chapter.follow.start'),
          size: CoilSize.compact,
          leading: Icon(
            _running ? LucideIcons.pause : LucideIcons.play,
            size: 14,
          ),
          onPressed: _exhausted ? null : _toggle,
          child: Text(
            _running
                ? 'Pause'
                : _exhausted
                ? 'Everyone has spoken'
                : _arrived > 0
                ? 'Resume'
                : 'Start',
          ),
        ),
        CoilButton(
          key: const Key('chapter.follow.reset'),
          variant: CoilButtonVariant.ghost,
          size: CoilSize.compact,
          leading: const Icon(LucideIcons.rotateCcw, size: 14),
          onPressed: _reset,
          child: const Text('Reset'),
        ),
      ],
      stage: LayoutBuilder(
        builder: (context, constraints) {
          final pane = ComparePane(
            title: 'TurnScrollView',
            detail: 'followBottom: true',
            turns: true,
            verdict: _arrived == 0
                ? null
                : _Status(following: _following, lastMove: _lastMove),
            onUserScroll: _letGo,
            child: NotificationListener<ScrollEndNotification>(
              onNotification: _onScrollEnd,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  KeyedSubtree(
                    key: _probe.viewportKey,
                    child: TurnScrollView<int>(
                      key: ValueKey(_generation),
                      controller: _controller,
                      followBottom: true,
                      itemCount: messages.length,
                      itemId: _idOf,
                      itemSpacing: 8,
                      padding: PaneScale.compactOf(context)
                          ? const EdgeInsets.fromLTRB(8, 10, 8, 12)
                          : const EdgeInsets.fromLTRB(14, 12, 14, 14),
                      scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                      itemBuilder: (context, i) => KeyedSubtree(
                        key: _probe.keyFor(_idOf(i)),
                        child: _MessageBubble(
                          id: _idOf(i),
                          message: messages[i],
                          reading: _lastMove?.id == _idOf(i),
                        ),
                      ),
                    ),
                  ),
                  _JumpToLatest(
                    controller: _controller,
                    newBelow: _newBelow,
                    onPressed: () => unawaited(_jumpToLatest()),
                  ),
                ],
              ),
            ),
          );
          if (constraints.maxWidth < _sideBySideWidth) return pane;
          final colors = CoilTheme.of(context).colors;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: pane),
              SizedBox(width: 1, child: ColoredBox(color: colors.border)),
              SizedBox(
                width: 280,
                child: ColoredBox(
                  color: colors.background,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: checklist,
                  ),
                ),
              ),
            ],
          );
        },
      ),
      result: LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxWidth < _sideBySideWidth
            ? checklist
            : const SizedBox.shrink(),
      ),
      why: const ChapterWhy(
        text:
            'With reverse: true, ListView only sticks at offset 0 and pushes '
            'your spot once you scroll away.\n\n'
            'With followBottom enabled, TurnScrollView springs to each new '
            "message while you're at the bottom. The moment you scroll up it "
            'lets go, then picks up again when you come back.',
      ),
      code: ValueNotifier(_code),
    );
  }
}

/// The stage shows the checklist beside the chat from this width.
const _sideBySideWidth = 640.0;

const _code = '''
final controller = TurnScrollController();

TurnScrollView<int>(
  controller: controller,
  followBottom: true,   // follows while you are at the bottom
  itemCount: messages.length,
  itemId: (i) => messages[i].id,
  itemBuilder: (context, i) => Bubble(messages[i]),
);

// Jump to latest: shown while you are away and nothing is flying.
ListenableBuilder(
  listenable: Listenable.merge([
    controller.isAwayFromBottom,
    controller.isAutoScrolling,
  ]),
  builder: (context, _) => controller.isAwayFromBottom.value &&
          !controller.isAutoScrolling.value
      ? JumpButton(onPressed: controller.scrollToBottom)
      : const SizedBox.shrink(),
);''';

/// What the list is doing, in the pane's header: following or let go. How
/// many arrived meanwhile is the Jump to latest pill's to say.
class _Status extends StatelessWidget {
  const _Status({required this.following, required this.lastMove});

  final bool following;
  final ReadingMove? lastMove;

  @override
  Widget build(BuildContext context) {
    if (following) return const VerdictBadge(good: true, label: 'Following');
    // Let go, a message you read should not have moved; if one did, say so.
    if (lastMove case final move? when !move.stayed) {
      return MoveVerdict(move: move);
    }
    return const CoilBadge(
      variant: CoilBadgeVariant.dot,
      color: CoilBadgeColor.amber,
      shape: CoilBadgeShape.pill,
      size: CoilSize.compact,
      child: Text('Let go'),
    );
  }
}

/// A pill at the bottom of the chat, shown while you are away from the
/// bottom and nothing is flying.
class _JumpToLatest extends StatelessWidget {
  const _JumpToLatest({
    required this.controller,
    required this.newBelow,
    required this.onPressed,
  });

  final TurnScrollController controller;
  final int newBelow;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      controller.isAwayFromBottom,
      controller.isAutoScrolling,
    ]),
    builder: (context, _) {
      final shown =
          controller.isAwayFromBottom.value &&
          !controller.isAutoScrolling.value;
      return Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: CoilSizeSwitcher(
            alignment: Alignment.bottomCenter,
            child: shown
                ? CoilButton(
                    key: const Key('chapter.follow.jump'),
                    size: CoilSize.compact,
                    leading: const Icon(LucideIcons.arrowDown, size: 14),
                    onPressed: onPressed,
                    child: Text(
                      newBelow == 0
                          ? 'Jump to latest'
                          : 'Jump to latest · $newBelow',
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      );
    },
  );
}

/// The three steps, each ticking itself once the list has really done it.
class _Checklist extends StatelessWidget {
  const _Checklist({required this.done, required this.current});

  final Set<_Step> done;
  final _Step? current;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    return Semantics(
      container: true,
      label: 'Try it',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Try it',
            style: text.caption.copyWith(fontWeight: text.emphasis),
          ),
          const SizedBox(height: 12),
          for (final (i, step) in _Step.values.indexed) ...[
            if (i > 0) const SizedBox(height: 14),
            _StepRow(
              number: i + 1,
              step: step,
              done: done.contains(step),
              current: step == current,
            ),
          ],
          if (current == null) ...[
            const SizedBox(height: 16),
            Text(
              "That's all it takes. Follow at the bottom, stay out of the way "
              'when you scroll up.',
              style: text.caption.copyWith(color: colors.brandInk),
            ),
          ],
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.step,
    required this.done,
    required this.current,
  });

  final int number;
  final _Step step;
  final bool done;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    final ink = done || current ? colors.foreground : colors.mutedForeground;
    return Semantics(
      label: '${step.title}${done ? ', done' : ''}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox.square(
            dimension: 22,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: CircleBorder(
                  side: BorderSide(
                    color: done
                        ? colors.brandInk
                        : current
                        ? colors.foreground
                        : colors.border,
                    width: 1.5,
                  ),
                ),
                color: done ? colors.brandInk : null,
              ),
              child: Center(
                child: done
                    ? Icon(
                        LucideIcons.check,
                        size: 13,
                        color: colors.background,
                      )
                    : Text(
                        '$number',
                        style: text.micro.tabular.copyWith(
                          color: ink,
                          fontWeight: text.emphasis,
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.title,
                  style: text.body.copyWith(
                    color: ink,
                    fontWeight: current ? text.emphasis : null,
                  ),
                ),
                const SizedBox(height: 2),
                Text(step.hint, style: text.muted.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A chat message, tinted by who wrote it; photo messages carry a tall
/// picture.
class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.id,
    required this.message,
    required this.reading,
  });

  final int id;
  final _Message message;
  final bool reading;

  @override
  Widget build(BuildContext context) {
    final who = message.who;
    final photo = message.photo;
    return ChatBubble(
      line: ChatLine(
        id: id,
        text: message.text,
        mine: who == _Who.you,
        day: who.index,
      ),
      reading: reading,
      child: photo == null ? null : _Photo(caption: photo, tint: who.index),
    );
  }
}

/// A placeholder photo: a gradient sky with a caption.
class _Photo extends StatelessWidget {
  const _Photo({required this.caption, required this.tint});

  final String caption;
  final int tint;

  @override
  Widget build(BuildContext context) {
    final compact = PaneScale.compactOf(context);
    final text = CoilTheme.textOf(context);
    final ink = chatDayInk(context, tint);
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: compact ? 130 : 220,
        height: compact ? 96 : 150,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                ink.withValues(alpha: 0.9),
                ink.withValues(alpha: 0.35),
              ],
            ),
          ),
          child: Stack(
            children: [
              const Center(
                child: Icon(
                  LucideIcons.image,
                  size: 28,
                  color: Color(0xCCFFFFFF),
                ),
              ),
              Positioned(
                left: 8,
                bottom: 6,
                child: Text(
                  '$caption.jpg',
                  style: text.micro.copyWith(color: const Color(0xFFFFFFFF)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
