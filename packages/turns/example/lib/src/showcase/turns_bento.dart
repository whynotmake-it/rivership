import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:motor/motor.dart';
import 'package:turns/turns.dart';
import 'package:turns_example/src/demo/demo_composer.dart';
import 'package:turns_example/src/demo/demo_data.dart';
import 'package:turns_example/src/demo/demo_theme.dart';
import 'package:turns_example/src/demo/morph.dart';
import 'package:turns_example/src/shell/enter_once.dart';
import 'package:turns_example/src/showcase/showcase_parts.dart';

/// A 4:3 bento of what turns does, every tile playing at once.
///
/// The hero sends a prompt and pins it while the reply streams; beside it a
/// message flies from the composer; a tall tile loads previews around the
/// message you read without moving it; an indigo tile streams markdown next
/// to the raw text it came from; and a dark tile jumps to the first of 600
/// messages and back.
///
/// A test drives it through [TurnsBentoState], and taps the sends and the
/// jumps itself so the recording shows the touches.
class TurnsBento extends StatefulWidget {
  const TurnsBento({super.key});

  /// The stage, in logical pixels: 1440 × 1080 at [pixelRatio].
  static const size = Size(800, 600);
  static const pixelRatio = 1.8;

  static const pinComposerKey = ValueKey('pin-composer');
  static const flyComposerKey = ValueKey('fly-composer');
  static const quoteKey = ValueKey('quote');
  static const latestKey = ValueKey('latest');

  @override
  State<TurnsBento> createState() => TurnsBentoState();
}

class TurnsBentoState extends State<TurnsBento> {
  final pin = GlobalKey<ChatTileState>();
  final fly = GlobalKey<ChatTileState>();
  final hold = GlobalKey<HoldTileState>();
  final markdown = GlobalKey<MarkdownTileState>();
  final jump = GlobalKey<JumpTileState>();

  static const _margin = 28.0;
  static const _gap = 14.0;
  static const _header = 40.0;
  static const _top = _margin + _header + 18;
  static const _rows = 600 - _margin - _top;

  static const _a = 310.0;
  static const _b = 206.0;
  static const _c = 800 - 2 * _margin - 2 * _gap - _a - _b;
  static const _high = 268.0;
  static const _low = _rows - _high - _gap;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Stage.page,
    child: SizedBox.fromSize(
      size: TurnsBento.size,
      child: Stack(
        children: [
          const Positioned(
            left: _margin,
            right: _margin,
            top: _margin,
            height: _header,
            child: _Header(),
          ),
          Positioned(
            left: _margin,
            top: _top,
            width: _a,
            height: _high,
            child: ChatTile(
              key: pin,
              label: 'Pinned prompts',
              ground: Stage.peach,
              composerKey: TurnsBento.pinComposerKey,
              history: AssistantHistory.messages.sublist(
                AssistantHistory.messages.length - 20,
              ),
              prompts: const ['Best chat package?'],
              replies: const ['**turns.** Your question stays put.'],
              think: true,
              anchor: const TurnAnchorConfig(
                alignment: 0.04,
                minTrailingFraction: 0.4,
              ),
              flight: DemoTheme.flight,
            ),
          ),
          Positioned(
            left: _margin + _a + _gap,
            top: _top + _high + _gap,
            width: _b,
            height: _low,
            child: ChatTile(
              key: fly,
              label: 'Send animation',
              ground: Stage.lilac,
              bare: true,
              composerKey: TurnsBento.flyComposerKey,
              history: [
                AiMessage(
                  id: 'hello',
                  fromUser: false,
                  text: 'Ready when you are.',
                  day: demoToday,
                  time: '',
                ),
              ],
              prompts: const ['Ship it?', 'Docs too?'],
              replies: const ['On it.', 'Already live.'],
              think: false,
              placeholder: 'Message',
              anchor: const TurnAnchorConfig(
                alignment: 0.04,
                minTrailingFraction: 0.3,
              ),
              // Slower than in an app, so the flight reads.
              flight: const Motion.snappySpring(
                duration: Duration(milliseconds: 760),
              ),
            ),
          ),
          Positioned(
            left: _margin + _a + _b + 2 * _gap,
            top: _top,
            width: _c,
            height: _rows,
            child: HoldTile(key: hold),
          ),
          Positioned(
            left: _margin,
            top: _top + _high + _gap,
            width: _a,
            height: _low,
            child: MarkdownTile(key: markdown),
          ),
          Positioned(
            left: _margin + _a + _gap,
            top: _top,
            width: _b,
            height: _high,
            child: JumpTile(key: jump),
          ),
        ],
      ),
    ),
  );
}

/// A tile's one line of copy, top left.
class _Label extends StatelessWidget {
  const _Label(this.text, {this.ink = Stage.ink});

  final String text;
  final Color ink;

  @override
  Widget build(BuildContext context) => Positioned(
    left: Stage.pad - 2,
    right: Stage.pad,
    top: Stage.pad - 4,
    child: TileCopy(lead: text, ink: ink),
  );
}

/// A window on a tile: white, rounded, lifted.
class _Window extends StatelessWidget {
  const _Window({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: const Color(0xFFFFFFFF),
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      shadows: Stage.lift,
    ),
    child: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(14),
      child: CoilTheme(data: DemoTheme.light, child: child),
    ),
  );
}

/// The fade at the top of a list that scrolls under a tile's copy.
class _TopFade extends StatelessWidget {
  const _TopFade({required this.child, this.stop = 0.07});

  final Widget child;
  final double stop;

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (rect) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [0, stop],
      colors: const [Color(0x00000000), Color(0xFF000000)],
    ).createShader(rect),
    child: child,
  );
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Text(
        'turns',
        style: TextStyle(
          fontFamily: Stage.family,
          fontSize: 30,
          height: 1,
          letterSpacing: -0.04 * 30,
          fontWeight: FontWeight.w600,
          color: Stage.ink,
        ),
      ),
      const SizedBox(width: 10),
      DecoratedBox(
        decoration: ShapeDecoration(
          color: Stage.peach,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: const Padding(
          padding: EdgeInsets.fromLTRB(8, 3, 8, 4),
          child: Text(
            turnsVersion,
            style: TextStyle(
              fontFamily: Stage.mono,
              fontSize: 12,
              height: 1.3,
              color: Stage.ink,
            ),
          ),
        ),
      ),
      const SizedBox(width: 18),
      const Text(
        'Chat scrolling for Flutter',
        style: TextStyle(
          fontFamily: Stage.family,
          fontSize: 17,
          height: 1.3,
          letterSpacing: -0.2,
          color: Stage.ink2,
        ),
      ),
      const Spacer(),
      const Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: r'$ ',
              style: TextStyle(color: Stage.ink3),
            ),
            TextSpan(text: 'flutter pub add turns'),
          ],
        ),
        style: TextStyle(
          fontFamily: Stage.mono,
          fontSize: 14,
          height: 1.3,
          color: Stage.ink,
        ),
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Pin the prompt, and It flies in: a window with a composer.
// ---------------------------------------------------------------------------

/// A chat window under a label. Each prompt is typed, sent, flies from the
/// composer into place and is pinned there while its reply comes in.
class ChatTile extends StatefulWidget {
  const ChatTile({
    required this.label,
    required this.composerKey,
    required this.history,
    required this.prompts,
    required this.replies,
    required this.think,
    required this.anchor,
    required this.flight,
    required this.ground,
    this.bare = false,
    this.placeholder = 'Ask anything',
    super.key,
  });

  final String label;
  final Color ground;

  /// Bubbles straight on the ground, in white, with no window around them
  /// and no attach button.
  final bool bare;
  final String placeholder;
  final Key composerKey;
  final List<AiMessage> history;
  final List<String> prompts;
  final List<String> replies;

  /// Whether a reply thinks for a moment before it writes.
  final bool think;
  final TurnAnchorConfig anchor;
  final Motion flight;

  @override
  State<ChatTile> createState() => ChatTileState();
}

class ChatTileState extends State<ChatTile> {
  static const _scale = 0.86;

  late final _controller = TurnScrollController(
    debugLabel: 'Bento.${widget.label}',
  );
  final _composer = TextEditingController();
  final _focus = FocusNode();

  late var _messages = widget.history;
  var _sent = 0;
  String get _draftId => '${widget.label}-$_sent';
  String? _pinnedId;
  String? _liveId;
  var _streaming = false;
  final _fresh = <String>{};

  @override
  void dispose() {
    _controller.dispose();
    _composer.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Types the next prompt into the composer, a character at a time.
  Future<void> type() async {
    final prompt = widget.prompts[_sent];
    _focus.requestFocus();
    final random = math.Random(3 + _sent);
    for (var i = 1; i <= prompt.length; i++) {
      await Future<void>.delayed(
        Duration(milliseconds: 26 + random.nextInt(24)),
      );
      if (!mounted) return;
      _composer.value = TextEditingValue(
        text: prompt.substring(0, i),
        selection: TextSelection.collapsed(offset: i),
      );
    }
  }

  void _send(String text) {
    final id = _draftId;
    final replyId = '$id-reply';
    final reply = widget.replies[_sent];
    _sent++;
    _composer.clear();
    _fresh.add(replyId);
    setState(() {
      _messages = [
        ..._messages,
        AiMessage(id: id, fromUser: true, text: text, day: demoToday, time: ''),
        AiMessage(
          id: replyId,
          fromUser: false,
          text: '',
          day: demoToday,
          time: '',
          streaming: true,
        ),
      ];
      _pinnedId = id;
      _liveId = replyId;
      _streaming = true;
    });
    _focus.unfocus();
    unawaited(_play(replyId, reply));
  }

  Future<void> _play(String id, String reply) async {
    await Future<void>.delayed(
      Duration(milliseconds: widget.think ? 1300 : 700),
    );
    final random = math.Random(5);
    final words = RegExp(r'\s*\S+').allMatches(reply).toList();
    for (final word in words) {
      await Future<void>.delayed(
        Duration(milliseconds: 45 + random.nextInt(35)),
      );
      if (!mounted) return;
      setState(
        () =>
            _update(id, (m) => m.copyWith(text: reply.substring(0, word.end))),
      );
    }
    setState(() {
      _update(id, (m) => m.copyWith(streaming: false));
      _streaming = false;
    });
  }

  void _update(String id, AiMessage Function(AiMessage) change) {
    _messages = [
      for (final m in _messages)
        if (m.id == id) change(m) else m,
    ];
  }

  @override
  Widget build(BuildContext context) => TileBox(
    color: widget.ground,
    child: Stack(
      children: [
        if (widget.bare)
          Positioned.fill(
            top: 50,
            child: _TopFade(
              child: CoilTheme(data: DemoTheme.light, child: _chat()),
            ),
          )
        else
          Positioned(
            left: 16,
            right: 16,
            top: 58,
            bottom: 16,
            child: _Window(
              child: _TopFade(
                stop: 0.24,
                child: Scaled(scale: _scale, child: _chat()),
              ),
            ),
          ),
        _Label(
          widget.label,
        ),
      ],
    ),
  );

  Widget _message(AiMessage message) {
    if (!widget.bare) {
      return EnterOnce(
        fresh: _fresh.contains(message.id),
        builder: (context, entrance) => message.fromUser
            ? TurnFlightCarrier(
                child: CoilChatMessage(
                  sender: CoilChatSender.user,
                  entrance: entrance,
                  child: TurnFlight(
                    id: message.id,
                    motion: widget.flight,
                    child: Text(message.text),
                  ),
                ),
              )
            : _Answer(
                message: message,
                entrance: entrance,
                live: message.id == _liveId && widget.think,
              ),
      );
    }
    const text = TextStyle(
      fontFamily: Stage.family,
      fontSize: 15,
      height: 21 / 15,
      letterSpacing: -0.15,
    );
    if (message.fromUser) {
      return TurnFlightCarrier(
        child: Align(
          alignment: Alignment.centerRight,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: const Color(0xFFFFFFFF),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(19),
              ),
              shadows: const [
                BoxShadow(
                  color: Color(0x2E2A1C70),
                  blurRadius: 14,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 9),
              child: TurnFlight(
                id: message.id,
                motion: widget.flight,
                child: Text(
                  message.text,
                  style: text.copyWith(color: Stage.ink),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Text(
      message.text,
      style: text.copyWith(
        color: message.id == _liveId ? Stage.ink : Stage.ink2,
      ),
    );
  }

  Widget _chat() => Builder(
    builder: (context) {
      final colors = CoilTheme.of(context).colors;
      return Stack(
        children: [
          TurnScrollView(
            controller: _controller,
            itemCount: _messages.length,
            itemId: (i) => _messages[i].id,
            pinnedId: _pinnedId,
            anchorConfig: widget.anchor,
            followBottom: true,
            padding: widget.bare
                ? const EdgeInsets.fromLTRB(20, 10, 18, 64)
                : const EdgeInsets.fromLTRB(14, 12, 14, 66),
            itemSpacing: widget.bare ? 8 : 0,
            itemBuilder: (context, i) => _message(_messages[i]),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.35],
                  colors: [
                    (widget.bare ? widget.ground : colors.background)
                        .withValues(alpha: 0),
                    if (widget.bare) widget.ground else colors.background,
                  ],
                ),
              ),
              child: Padding(
                padding: widget.bare
                    ? const EdgeInsets.fromLTRB(14, 8, 14, 14)
                    : const EdgeInsets.fromLTRB(8, 24, 8, 8),
                child: KeyedSubtree(
                  key: widget.composerKey,
                  child: DemoComposer(
                    draftId: _draftId,
                    streaming: _streaming,
                    controller: _composer,
                    focusNode: _focus,
                    placeholder: widget.placeholder,
                    attach: !widget.bare,
                    onSend: _send,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// A reply. The live one says "Thinking…", then "Thought for 1s" above the
/// answer as it streams in under it, so nothing is swapped out.
class _Answer extends StatelessWidget {
  const _Answer({
    required this.message,
    required this.entrance,
    required this.live,
  });

  final AiMessage message;
  final CoilChatMessageEntrance entrance;
  final bool live;

  @override
  Widget build(BuildContext context) {
    if (!live) {
      return CoilChatMessage(
        sender: CoilChatSender.assistant,
        entrance: entrance,
        child: CoilMarkdown(message.text),
      );
    }
    final thinking = message.text.isEmpty && message.streaming;
    return CoilChatMessage(
      sender: CoilChatSender.assistant,
      entrance: entrance,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          CoilThinkingSteps(
            label: Text(thinking ? 'Thinking…' : 'Thought for 1s'),
            active: thinking,
            steps: const [],
            expanded: false,
            onChanged: null,
            style: const CoilThinkingStepsStyle(
              maxWidth: double.infinity,
              triggerPadding: EdgeInsets.symmetric(vertical: 4),
            ),
          ),
          if (!thinking)
            CoilMarkdown(
              message.text,
              streaming: message.streaming,
              trailing: message.streaming ? const Caret() : null,
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Hold your place: a tall tile, bubbles straight on its ground.
// ---------------------------------------------------------------------------

/// A conversation scrolled up, the message you read ringed in the accent
/// with a reading line beside it. Link previews open above and below it, and
/// it and its line stay where they are.
class HoldTile extends StatefulWidget {
  const HoldTile({super.key});

  @override
  State<HoldTile> createState() => HoldTileState();
}

class HoldTileState extends State<HoldTile> {
  static const _lines = [
    (true, 'Release is out.'),
    (false, 'Any feedback yet?'),
    (true, 'All good so far.'),
    (false, 'Can I see it?'),
    (false, 'And the changelog?'),
    (true, 'Here it is:'),
    (false, 'Reading it now.'),
    (true, 'And what changed:'),
    (false, 'Nice, thanks.'),
    (true, 'Lunch at one?'),
    (false, 'Sounds good.'),
    (true, 'See you there.'),
  ];

  /// The message you read, and the two whose previews load.
  static const _held = 6;
  static const _above = 5;
  static const _below = 7;

  final _controller = TurnScrollController(debugLabel: 'Bento.hold');
  final _loaded = <int>{};

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Loads the preview above the message you read.
  void loadAbove() => setState(() => _loaded.add(_above));

  /// Loads the preview below it.
  void loadBelow() => setState(() => _loaded.add(_below));

  @override
  Widget build(BuildContext context) => TileBox(
    color: Stage.sage,
    child: Stack(
      children: [
        Positioned.fill(
          top: 56,
          child: _TopFade(
            child: TurnScrollView(
              controller: _controller,
              itemCount: _lines.length,
              itemId: (i) => i,
              initialItemId: _held,
              initialAlignment: 0.46,
              itemSpacing: 10,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemBuilder: (context, i) {
                final (mine, text) = _lines[i];
                return _Bubble(
                  mine: mine,
                  held: i == _held,
                  text: text,
                  preview: i == _above || i == _below
                      ? _Unfurl(loaded: _loaded.contains(i), first: i == _above)
                      : null,
                );
              },
            ),
          ),
        ),
        const _Label('Scroll anchoring'),
      ],
    ),
  );
}

/// A message on the tile's ground: yours in ink, theirs in white. The one
/// you read is ringed in the accent, with a reading line out to the edge.
class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.mine,
    required this.held,
    required this.text,
    this.preview,
  });

  final bool mine;
  final bool held;
  final String text;
  final Widget? preview;

  @override
  Widget build(BuildContext context) {
    final bubble = Container(
      constraints: const BoxConstraints(maxWidth: 150),
      padding: const EdgeInsets.fromLTRB(12, 7, 12, 8),
      decoration: ShapeDecoration(
        color: mine ? Stage.ink : const Color(0xFFFFFFFF),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(17),
          side: held
              ? const BorderSide(
                  color: Stage.accent,
                  width: 2,
                  strokeAlign: BorderSide.strokeAlignOutside,
                )
              : BorderSide.none,
        ),
        shadows: mine
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0F000000),
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ?preview,
          Text(
            text,
            style: TextStyle(
              fontFamily: Stage.family,
              fontSize: 13.5,
              height: 19 / 13.5,
              letterSpacing: -0.1,
              color: mine ? const Color(0xFFFFFFFF) : Stage.ink,
            ),
          ),
        ],
      ),
    );
    if (!held) {
      return Row(
        mainAxisAlignment: mine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [bubble],
      );
    }
    return Row(
      children: [
        bubble,
        const SizedBox(width: 8),
        const Expanded(child: _ReadingLine()),
      ],
    );
  }
}

/// A dashed accent line, from the message you read out to the tile's edge.
class _ReadingLine extends StatelessWidget {
  const _ReadingLine();

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 2,
    child: CustomPaint(painter: _DashPainter()),
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Stage.accent
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    for (var x = 1.0; x < size.width; x += 7) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + 2.5, size.width - 1), y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => false;
}

/// A link preview that grows open when it loads: a picture, then its site.
class _Unfurl extends StatelessWidget {
  const _Unfurl({required this.loaded, required this.first});

  final bool loaded;

  /// The package page, or else the changelog.
  final bool first;

  @override
  Widget build(BuildContext context) => DelayedValue(
    value: loaded ? 1 : 0,
    motion: const Motion.smoothSpring(duration: Duration(milliseconds: 900)),
    builder: (context, t, child) => ClipRect(
      child: Align(
        alignment: Alignment.topLeft,
        heightFactor: t.clamp(0.0, 1.0),
        child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.only(top: 3, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRSuperellipse(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 126,
              height: 72,
              child: ColoredBox(
                color: first ? Stage.indigo : Stage.peach,
                child: Center(
                  child: Text(
                    first ? 'turns' : 'v$turnsVersion',
                    style: TextStyle(
                      fontFamily: first ? Stage.family : Stage.mono,
                      fontSize: first ? 24 : 15,
                      height: 1,
                      letterSpacing: first ? -0.04 * 24 : 0,
                      fontWeight: FontWeight.w600,
                      color: first ? const Color(0xFFFFFFFF) : Stage.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            first ? 'pub.dev' : 'Changelog',
            style: const TextStyle(
              fontFamily: Stage.family,
              fontSize: 11,
              height: 1.3,
              color: Stage.ink3,
            ),
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Streaming Markdown: the indigo tile.
// ---------------------------------------------------------------------------

/// The raw text a model sends, a few characters at a time, beside what it
/// renders to at every step: the syntax lit in the raw, never in the card.
class MarkdownTile extends StatefulWidget {
  const MarkdownTile({super.key});

  @override
  State<MarkdownTile> createState() => MarkdownTileState();
}

class MarkdownTileState extends State<MarkdownTile> {
  static const _source =
      '## Plan\n'
      '**Ship** it *now*\n'
      '- pin the `prompt`\n'
      '- ~~wait~~ stream\n'
      '- [read docs](x)';

  var _shown = 0;
  var _streaming = false;

  /// Streams the source.
  Future<void> stream() async {
    setState(() => _streaming = true);
    final random = math.Random(9);
    while (_shown < _source.length) {
      await Future<void>.delayed(
        Duration(milliseconds: 55 + random.nextInt(45)),
      );
      if (!mounted) return;
      setState(
        () => _shown = math.min(_source.length, _shown + 1 + random.nextInt(2)),
      );
    }
    setState(() => _streaming = false);
  }

  static final _syntax = RegExp(r'[*#~`\[\]()\-]+|\(x\)');

  /// The raw text so far, its syntax in the accent.
  InlineSpan _raw() {
    final text = _source.substring(0, _shown);
    final spans = <InlineSpan>[];
    var at = 0;
    for (final match in _syntax.allMatches(text)) {
      if (match.start > at) {
        spans.add(TextSpan(text: text.substring(at, match.start)));
      }
      spans.add(
        TextSpan(
          text: match[0],
          style: const TextStyle(color: Stage.peachBright),
        ),
      );
      at = match.end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    spans.add(
      const WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: SizedBox(
          width: 6,
          height: 12,
          child: ColoredBox(color: Color(0xFFFFFFFF)),
        ),
      ),
    );
    return TextSpan(children: spans);
  }

  @override
  Widget build(BuildContext context) => TileBox(
    color: Stage.indigo,
    child: Stack(
      children: [
        const _Label('Streaming Markdown', ink: Color(0xFFFFFFFF)),
        Positioned(
          left: 16,
          width: 132,
          top: 58,
          bottom: -30,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: Stage.indigoDeep,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 6, 0),
              child: Text.rich(
                _raw(),
                softWrap: false,
                overflow: TextOverflow.clip,
                style: const TextStyle(
                  fontFamily: Stage.mono,
                  fontSize: 10,
                  height: 1.65,
                  color: Stage.indigoInk2,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 158,
          right: 16,
          top: 58,
          bottom: -30,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: const Color(0xFFFFFFFF),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              shadows: const [
                BoxShadow(
                  color: Color(0x40000820),
                  blurRadius: 30,
                  spreadRadius: -8,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: CoilTheme(
              data: DemoTheme.light,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                child: Scaled(
                  scale: 0.76,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: CoilMarkdown(
                      _source.substring(0, _shown),
                      streaming: _streaming,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Jump anywhere: the dark tile.
// ---------------------------------------------------------------------------

/// 600 messages, newest at the bottom. Tapping the quote in the newest flies
/// to the very first, a rail beside it showing how far; a button flies back.
class JumpTile extends StatefulWidget {
  const JumpTile({super.key});

  @override
  State<JumpTile> createState() => JumpTileState();
}

class JumpTileState extends State<JumpTile> {
  static const _count = 600;
  static const _last = _count - 1;
  static const _first = 'Day one. Hi!';
  static const _pool = [
    'Lunch?',
    'On my way.',
    'Shipped it.',
    'Looks good.',
    'Call later?',
    'Sure.',
    'Nice!',
    'Back in 5.',
    'Merged.',
  ];

  static const _travel = Motion.smoothSpring(
    duration: Duration(milliseconds: 1100),
  );

  final _controller = TurnScrollController(debugLabel: 'Bento.jump');
  var _flying = false;
  var _atFirst = false;
  var _landed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _fly({required bool toFirst}) async {
    setState(() {
      _flying = true;
      _atFirst = toFirst;
      _landed = false;
    });
    // The blur is up before the list skips ahead.
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted) return;
    final flight = toFirst
        ? _controller.scrollTo(0, alignment: 0.1)
        : _controller.scrollToBottom();
    // Sharp again as it slows into place, not once the spring settles.
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 650)).then((_) {
        if (mounted) setState(() => _flying = false);
      }),
    );
    final arrived = await flight.ended;
    if (!mounted) return;
    setState(() => _landed = toFirst && arrived);
  }

  @override
  Widget build(BuildContext context) => TileBox(
    color: Stage.night,
    child: Stack(
      children: [
        Positioned.fill(
          top: 54,
          right: 22,
          child: _TopFade(
            stop: 0.1,
            // A vertical blur while it flies, like a camera panning fast, so
            // the skip ahead reads as speed.
            child: DelayedValue(
              value: _flying ? 1 : 0,
              motion: const Motion.smoothSpring(
                duration: Duration(milliseconds: 300),
              ),
              // Clipped, so the blur can't spread past the list's edge.
              builder: (context, t, child) => ClipRect(
                child: ImageFiltered(
                  enabled: t > 0.02,
                  imageFilter: ImageFilter.blur(
                    sigmaY: 6 * t.clamp(0.0, 1.0),
                    tileMode: TileMode.decal,
                  ),
                  child: child,
                ),
              ),
              child: TurnScrollView(
                controller: _controller,
                itemCount: _count,
                itemId: (i) => i,
                followBottom: true,
                itemSpacing: 7,
                autoScrollMotion: _travel,
                padding: const EdgeInsets.fromLTRB(14, 8, 0, 14),
                itemBuilder: (context, i) => _JumpBubble(
                  mine: i % 3 == 1 || i == _count - 1,
                  text: switch (i) {
                    0 => _first,
                    _last => 'Remember this?',
                    _ => _pool[(i * 7) % _pool.length],
                  },
                  quote: i == _count - 1 ? _first : null,
                  onQuote: () => unawaited(_fly(toFirst: true)),
                  ringed: i == 0 && _landed,
                ),
              ),
            ),
          ),
        ),
        // The rail: where in the 600 you are.
        Positioned(
          right: 12,
          width: 3,
          top: 60,
          bottom: 16,
          child: LayoutBuilder(
            builder: (context, box) => Stack(
              children: [
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: Stage.nightBubble,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.all(Radius.circular(2)),
                      ),
                    ),
                  ),
                ),
                DelayedValue(
                  value: _atFirst ? 0 : 1,
                  motion: _travel,
                  builder: (context, t, _) => Positioned(
                    left: 0,
                    right: 0,
                    top: t * (box.maxHeight - 22),
                    height: 22,
                    child: const DecoratedBox(
                      decoration: ShapeDecoration(
                        color: Stage.peach,
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.all(Radius.circular(2)),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Back to the newest.
        Positioned(
          right: 26,
          bottom: 12,
          child: DelayedValue(
            value: _landed ? 1 : 0,
            motion: const Motion.smoothSpring(
              duration: Duration(milliseconds: 360),
            ),
            builder: (context, t, child) => Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.scale(scale: 0.8 + 0.2 * t, child: child),
            ),
            child: GestureDetector(
              key: TurnsBento.latestKey,
              onTap: _landed ? () => unawaited(_fly(toFirst: false)) : null,
              child: const DecoratedBox(
                decoration: ShapeDecoration(
                  color: Color(0xFFFFFFFF),
                  shape: CircleBorder(),
                  shadows: [
                    BoxShadow(color: Color(0x66000000), blurRadius: 10),
                  ],
                ),
                child: SizedBox.square(
                  dimension: 30,
                  child: Icon(
                    LucideIcons.arrowDown,
                    size: 16,
                    color: Stage.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
        const _Label('Jump to message', ink: Stage.nightInk),
      ],
    ),
  );
}

/// A message on the dark ground: yours in white, theirs in graphite. The
/// newest quotes the first, and tapping the quote flies there.
class _JumpBubble extends StatelessWidget {
  const _JumpBubble({
    required this.mine,
    required this.text,
    required this.ringed,
    required this.onQuote,
    this.quote,
  });

  final bool mine;
  final String text;
  final bool ringed;
  final String? quote;
  final VoidCallback onQuote;

  @override
  Widget build(BuildContext context) {
    final ink = mine ? Stage.ink : Stage.nightInk;
    Widget bubble = Container(
      constraints: const BoxConstraints(maxWidth: 130),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 7),
      decoration: ShapeDecoration(
        color: mine ? const Color(0xFFFFFFFF) : Stage.nightBubble,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(15),
          side: ringed
              ? const BorderSide(
                  color: Stage.accent,
                  width: 2,
                  strokeAlign: BorderSide.strokeAlignOutside,
                )
              : BorderSide.none,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (quote case final quote?)
            Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.only(left: 7),
              decoration: const BoxDecoration(
                border: Border(
                  left: BorderSide(color: Stage.accent, width: 2),
                ),
              ),
              child: Text(
                quote,
                style: const TextStyle(
                  fontFamily: Stage.family,
                  fontSize: 11,
                  height: 1.35,
                  color: Stage.ink2,
                ),
              ),
            ),
          Text(
            text,
            style: TextStyle(
              fontFamily: Stage.family,
              fontSize: 12.5,
              height: 17 / 12.5,
              letterSpacing: -0.1,
              color: ink,
            ),
          ),
        ],
      ),
    );
    if (quote != null) {
      bubble = GestureDetector(
        key: TurnsBento.quoteKey,
        behavior: HitTestBehavior.opaque,
        onTap: onQuote,
        child: bubble,
      );
    }
    return Row(
      mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: [bubble],
    );
  }
}
