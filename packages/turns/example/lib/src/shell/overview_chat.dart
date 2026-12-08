import 'dart:async';
import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:motor/motor.dart';
import 'package:turns/turns.dart';
import 'package:turns_example/src/shell/enter_once.dart';
import 'package:turns_example/src/shell/overview_chat_copy.dart';

/// A small AI chat on the overview that explains turns by being built with
/// it: tap a prompt, and its reply streams in while the prompt rests a
/// fifth of the way down and the view follows the reply once it outgrows
/// the window.
class OverviewChat extends StatefulWidget {
  const OverviewChat({super.key});

  @override
  State<OverviewChat> createState() => _OverviewChatState();
}

@immutable
class _Message {
  const _Message({
    required this.id,
    required this.text,
    required this.mine,
    this.streaming = false,
  });

  final int id;
  final String text;
  final bool mine;
  final bool streaming;
}

class _OverviewChatState extends State<OverviewChat> {
  final _controller = TurnScrollController();
  final _messages = <_Message>[
    const _Message(id: 0, text: overviewGreeting, mine: false),
  ];

  /// Messages just sent, not built yet: they animate in when they are.
  final _fresh = <int>{};

  var _nextId = 1;
  int? _pinnedId;
  Timer? _stream;

  /// How often the next word arrives.
  static const _tick = Duration(milliseconds: 28);

  bool get _streaming => _stream?.isActive ?? false;

  @override
  void dispose() {
    _stream?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _ask(OverviewPrompt prompt) {
    if (_streaming) return;
    final promptId = _nextId++;
    final replyId = _nextId++;
    // Word by word, keeping the spaces and line breaks with each word.
    final tokens = RegExp(r'\S+\s*|\s+').allMatches(prompt.reply).toList();
    var written = 0;
    setState(() {
      _pinnedId = promptId;
      _fresh.addAll([promptId, replyId]);
      _messages.addAll([
        _Message(id: promptId, text: prompt.prompt, mine: true),
        _Message(id: replyId, text: '', mine: false, streaming: true),
      ]);
    });
    // Built once, they are no longer new.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _fresh.removeAll([promptId, replyId]),
    );
    _stream = Timer.periodic(_tick, (timer) {
      if (!mounted) return timer.cancel();
      written = math.min(tokens.length, written + 1);
      final done = written == tokens.length;
      final text = done
          ? prompt.reply
          : prompt.reply.substring(0, tokens[written - 1].end);
      setState(() {
        _messages[_messages.length - 1] = _Message(
          id: replyId,
          text: text,
          mine: false,
          streaming: !done,
        );
      });
      if (done) timer.cancel();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final radius = BorderRadius.circular(CoilTheme.radiiOf(context).container);
    return Semantics(
      label: 'A chat built with turns',
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(
          shape: RoundedSuperellipseBorder(
            borderRadius: radius,
            side: BorderSide(color: colors.border),
          ),
        ),
        child: ClipRSuperellipse(
          borderRadius: radius,
          child: ColoredBox(
            color: colors.surfaces[1],
            child: CoilAdaptiveScope(
              tier: CoilTier.touch,
              child: Column(
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        TurnScrollView<Object>(
                          controller: _controller,
                          itemCount: _messages.length,
                          itemId: (i) => _messages[i].id,
                          // Your prompt rests a fifth of the way down...
                          pinnedId: _pinnedId,
                          anchorConfig: const TurnAnchorConfig(
                            alignment: 0.2,
                          ),
                          // ...and once the reply outgrows the window, the
                          // view follows it until you scroll away.
                          followBottom: true,
                          itemSpacing: 16,
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                          itemBuilder: (context, i) =>
                              _message(context, _messages[i]),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 10,
                          child: Center(
                            child: _LatestPill(controller: _controller),
                          ),
                        ),
                      ],
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.background,
                      border: Border(top: BorderSide(color: colors.border)),
                    ),
                    child: CoilScrollEdgeFade(
                      axis: Axis.horizontal,
                      extent: 20,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        primary: false,
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          spacing: 8,
                          children: [
                            for (final (i, prompt) in overviewPrompts.indexed)
                              CoilButton(
                                key: Key('overview.chat.prompt$i'),
                                variant: CoilButtonVariant.secondary,
                                size: CoilSize.compact,
                                onPressed: _streaming
                                    ? null
                                    : () => _ask(prompt),
                                child: Text(prompt.label),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Animates a message in only when it was just sent, not each time the
  /// list builds it again after it scrolled away.
  Widget _message(BuildContext context, _Message message) => EnterOnce(
    fresh: _fresh.contains(message.id),
    builder: (context, entrance) => CoilChatMessage(
      sender: message.mine ? CoilChatSender.user : CoilChatSender.assistant,
      entrance: entrance,
      child: message.mine
          ? Text(message.text)
          : CoilMarkdown(message.text, streaming: message.streaming),
    ),
  );
}

/// "Latest", while you have scrolled away from the bottom.
class _LatestPill extends StatelessWidget {
  const _LatestPill({required this.controller});

  final TurnScrollController controller;

  @override
  Widget build(BuildContext context) {
    final motion = CoilTheme.motionOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller.isAwayFromBottom,
        controller.isAutoScrolling,
      ]),
      builder: (context, child) {
        final visible =
            controller.isAwayFromBottom.value &&
            !controller.isAutoScrolling.value;
        return SingleMotionBuilder(
          value: visible ? 1 : 0,
          motion: visible ? motion.standard : motion.fadeExit,
          child: child,
          builder: (context, t, child) => IgnorePointer(
            ignoring: !visible,
            child: ExcludeSemantics(
              excluding: !visible,
              child: Opacity(
                opacity: t.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, (1 - t) * 12),
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
      child: CoilButton(
        key: const Key('overview.chat.latest'),
        size: CoilSize.compact,
        style: const CoilButtonStyle(radius: 999),
        leading: const Icon(LucideIcons.arrowDown, size: 14),
        onPressed: () => unawaited(controller.scrollToBottom()),
        child: const Text('Latest'),
      ),
    );
  }
}
