import 'dart:async';
import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:motor/motor.dart';
import 'package:turns/turns.dart';
import 'package:turns_example/src/course/settings_panel.dart';
import 'package:turns_example/src/shell/enter_once.dart';
import 'package:turns_example/src/shell/turns_action_strip.dart';
import 'package:turns_example/src/shell/turns_keyboard.dart';
import 'package:turns_example/src/showcases/assistant/assistant_content.dart';
import 'package:turns_example/src/showcases/assistant/stage_overlay.dart';
import 'package:turns_example/src/showcases/prompt_field.dart';

/// An AI assistant with every live-edge idea at once:
///
/// - the prompt you send is the `pinnedId`, so it rests at the top while its
///   reply streams into the room reserved below it;
/// - `followBottom` takes over once the reply outgrows the screen, until you
///   scroll away, and a "Latest" pill brings you back;
/// - replies stream as markdown through [CoilMarkdown], which keeps a
///   [MarkdownSession] so only the last block is parsed again per token;
/// - `shiftWithBottomEdge` keeps the messages above the keyboard while the
///   composer rides on top of it.
///
/// A settings panel, docked on wide screens and a slide-over on narrow
/// ones, changes each of these live.
class AssistantShowcase extends StatefulWidget {
  const AssistantShowcase({super.key});

  @override
  State<AssistantShowcase> createState() => _AssistantShowcaseState();
}

enum _Role { user, assistant }

/// What happens to a new turn: the view's `pinnedId` and `followBottom`.
enum _NewTurn {
  pin('Pin', pins: true, follows: false),
  pinThenFollow('Pin + follow', pins: true, follows: true),
  follow('Follow', pins: false, follows: true);

  const _NewTurn(this.label, {required this.pins, required this.follows});

  final String label;
  final bool pins;
  final bool follows;

  String get hint => switch (this) {
    pin => 'The prompt rests at the top; a long reply runs past the bottom.',
    pinThenFollow =>
      'The prompt rests at the top; once the reply outgrows the screen, the '
          'view follows it.',
    follow => 'No pin: the view follows the newest line, like a log.',
  };
}

/// Starting points for the two [TurnAnchorConfig] sliders.
enum _AnchorPreset {
  standard('Standard', TurnAnchorConfig.standard),
  top('Top', TurnAnchorConfig.top);

  const _AnchorPreset(this.label, this.config);

  final String label;
  final TurnAnchorConfig config;
}

/// Starting points for the scroll spring's two sliders.
enum _MotionPreset {
  smooth('Smooth', 360, 0),
  snappy('Snappy', 240, 0.12),
  bouncy('Bouncy', 520, 0.32);

  const _MotionPreset(this.label, this.milliseconds, this.bounce);

  final String label;
  final double milliseconds;
  final double bounce;
}

/// How fast a reply streams: characters per tick, and the tick.
enum _StreamSpeed {
  slow('Slow', 3, Duration(milliseconds: 40)),
  normal('Normal', 7, Duration(milliseconds: 24)),
  fast('Fast', 28, Duration(milliseconds: 16));

  const _StreamSpeed(this.label, this.chunk, this.tick);

  final String label;
  final int chunk;
  final Duration tick;
}

/// Starting points for the prompt flight's two sliders.
enum _FlightPreset {
  smooth('Smooth', 500, 0),
  snappy('Snappy', 320, 0.12),
  bouncy('Bouncy', 600, 0.3);

  const _FlightPreset(this.label, this.milliseconds, this.bounce);

  final String label;
  final double milliseconds;
  final double bounce;
}

/// How the typed text turns into the prompt as it flies.
enum _Crossfade {
  even(
    'Even',
    'The draft fades out over the whole flight while the prompt fades in.',
    TurnFlight.defaultShuttleBuilder,
  ),
  quick(
    'Quick',
    'The draft is gone by 40% of the flight, the prompt in by half way.',
    _quickShuttle,
  );

  const _Crossfade(this.label, this.hint, this.builder);

  final String label;
  final String hint;
  final TurnFlightShuttleBuilder builder;
}

/// A crossfade that hands the text over early in the flight, so the two
/// layouts overlap only briefly.
Widget _quickShuttle(
  BuildContext context,
  Animation<double> animation,
  Widget from,
  Widget to,
) {
  // Clamped first: a bouncy flight takes the progress past 1.
  Animation<double> window(double begin, double end) => animation.drive(
    Animatable.fromCallback(
      (t) => Curves.easeInOut.transform(
        ((t - begin) / (end - begin)).clamp(0.0, 1.0),
      ),
    ),
  );
  return ClipRect(
    child: Stack(
      children: [
        FadeTransition(opacity: ReverseAnimation(window(0, .4)), child: from),
        FadeTransition(opacity: window(.1, .5), child: to),
      ],
    ),
  );
}

@immutable
class _Message {
  const _Message({
    required this.id,
    required this.role,
    required this.text,
    required this.time,
    this.thinking = const [],
    this.thinkingDone = 0,
    this.streaming = false,
  });

  final String id;
  final _Role role;
  final String text;
  final String time;

  /// What the assistant looked at before answering.
  final List<AssistantStep> thinking;

  /// How many of [thinking] are done.
  final int thinkingDone;

  /// Whether [text] is still arriving.
  final bool streaming;

  _Message copyWith({String? text, int? thinkingDone, bool? streaming}) =>
      _Message(
        id: id,
        role: role,
        text: text ?? this.text,
        time: time,
        thinking: thinking,
        thinkingDone: thinkingDone ?? this.thinkingDone,
        streaming: streaming ?? this.streaming,
      );
}

class _AssistantShowcaseState extends State<AssistantShowcase> {
  final _controller = TurnScrollController();
  final _scrollViewKey = GlobalKey(debugLabel: 'Assistant.scrollView');
  final _composer = TextEditingController();
  final _composerFocus = FocusNode();

  /// Each message is listened to by its own row, so a reply that streams
  /// builds that row again and nothing else: not the list, not the other
  /// messages, not the composer.
  var _messages = <ValueNotifier<_Message>>[
    for (final (i, turn) in assistantHistory.indexed) ...[
      ValueNotifier(
        _Message(
          id: 'history-$i-q',
          role: _Role.user,
          text: turn.prompt,
          time: turn.time,
        ),
      ),
      ValueNotifier(
        _Message(
          id: 'history-$i-a',
          role: _Role.assistant,
          text: turn.reply,
          time: turn.time,
        ),
      ),
    ],
  ];

  /// The prompt resting at the top while its reply streams.
  String? _pinnedId;
  String? _streamingId;
  Timer? _timer;
  var _turn = 0;

  /// The id the composer's draft is sent as, so its text flies into the
  /// prompt it becomes.
  var _draft = 0;
  String get _draftId => 'draft-$_draft';
  var _fallback = 0;
  final _fresh = <String>{};
  final _freshTimers = <Timer>[];
  final _expanded = <String, bool>{};
  final _copies = <String, CoilCopyController>{};
  double _composerHeight = 120;

  static const _thinkingStep = Duration(milliseconds: 420);

  // Settings.
  var _newTurn = _NewTurn.pinThenFollow;
  var _anchor = TurnAnchorConfig.standard;
  var _motionMilliseconds = _MotionPreset.smooth.milliseconds;
  var _motionBounce = _MotionPreset.smooth.bounce;
  var _speed = _StreamSpeed.normal;
  var _thinking = true;
  double _itemSpacing = 24;
  var _showStage = false;
  var _flies = true;
  var _flightMilliseconds = _FlightPreset.smooth.milliseconds;
  var _flightBounce = _FlightPreset.smooth.bounce;
  var _crossfade = _Crossfade.even;
  var _slowMotion = false;

  /// The motion a typed prompt lands with, from the two flight sliders.
  Motion get _flightMotion => Motion.cupertino(
    duration: Duration(milliseconds: _flightMilliseconds.round()),
    bounce: _flightBounce,
  );

  _FlightPreset? get _matchingFlight => _FlightPreset.values
      .where(
        (p) =>
            (p.milliseconds - _flightMilliseconds).abs() < 1 &&
            (p.bounce - _flightBounce).abs() < 0.005,
      )
      .firstOrNull;

  /// The view's autoScrollMotion, from the two sliders; zero jumps.
  Motion get _motion => _motionMilliseconds < 1
      ? const Motion.instant()
      : Motion.cupertino(
          duration: Duration(milliseconds: _motionMilliseconds.round()),
          bounce: _motionBounce,
        );

  _MotionPreset? get _matchingMotion => _MotionPreset.values
      .where(
        (p) =>
            (p.milliseconds - _motionMilliseconds).abs() < 1 &&
            (p.bounce - _motionBounce).abs() < 0.005,
      )
      .firstOrNull;

  bool get _streaming => _streamingId != null;

  @override
  void dispose() {
    _timer?.cancel();
    for (final timer in _freshTimers) {
      timer.cancel();
    }
    for (final copy in _copies.values) {
      copy.dispose();
    }
    for (final message in _messages) {
      message.dispose();
    }
    if (_slowMotion) timeDilation = 1;
    _controller.dispose();
    _composer.dispose();
    _composerFocus.dispose();
    super.dispose();
  }

  void _sendSuggestion(AssistantSuggestion suggestion) =>
      _startTurn(suggestion.prompt, suggestion.reply, suggestion.steps);

  void _sendTyped(String text) {
    final prompt = text.trim();
    if (prompt.isEmpty) return;
    dismissKeyboardOnMobile();
    final reply = assistantFallbacks[_fallback++ % assistantFallbacks.length]
        .replaceAll('{prompt}', prompt.replaceAll('\n', ' '));
    final id = _draftId;
    _draft++;
    _startTurn(
      prompt,
      reply,
      assistantFallbackSteps,
      // Without the flight, the prompt rises in like a suggestion's.
      draftId: _flies ? id : null,
    );
  }

  /// Animates [id] in when it first builds.
  void _markFresh(String id) {
    _fresh.add(id);
    late final Timer timer;
    timer = Timer(const Duration(milliseconds: 900), () {
      _freshTimers.remove(timer);
      _fresh.remove(id);
    });
    _freshTimers.add(timer);
  }

  /// Starts a turn. A typed prompt passes the [draftId] it was drafted as:
  /// its text flies in from the composer instead of the bubble rising in.
  void _startTurn(
    String prompt,
    String reply,
    List<AssistantStep> given, {
    String? draftId,
  }) {
    _stop();
    final steps = _thinking ? given : const <AssistantStep>[];
    final turn = _turn++;
    final time = _clock(turn);
    final replyId = 'turn-$turn-a';
    final promptId = draftId ?? 'turn-$turn-q';
    if (draftId == null) _markFresh(promptId);
    _markFresh(replyId);
    _expanded[replyId] = true;
    setState(() {
      _messages = [
        ..._messages,
        ValueNotifier(
          _Message(id: promptId, role: _Role.user, text: prompt, time: time),
        ),
        ValueNotifier(
          _Message(
            id: replyId,
            role: _Role.assistant,
            text: '',
            time: time,
            thinking: steps,
            streaming: true,
          ),
        ),
      ];
      _pinnedId = promptId;
      _streamingId = replyId;
    });

    if (steps.isEmpty) {
      _stream(replyId, reply);
      return;
    }
    // Think step by step, then stream the reply.
    var done = 0;
    _timer = Timer.periodic(_thinkingStep, (timer) {
      if (!mounted) return timer.cancel();
      done++;
      _update(replyId, (m) => m.copyWith(thinkingDone: done));
      if (done < steps.length) return;
      setState(() => _expanded[replyId] = false);
      timer.cancel();
      _stream(replyId, reply);
    });
  }

  void _stream(String id, String reply) {
    var cursor = 0;
    final speed = _speed;
    _timer = Timer.periodic(speed.tick, (timer) {
      if (!mounted) return timer.cancel();
      cursor = math.min(reply.length, cursor + speed.chunk);
      final done = cursor >= reply.length;
      _update(
        id,
        (m) => m.copyWith(text: reply.substring(0, cursor), streaming: !done),
      );
      if (done) {
        timer.cancel();
        _timer = null;
        setState(() => _streamingId = null);
      }
    });
  }

  /// Stops the reply where it is.
  void _stop() {
    _timer?.cancel();
    _timer = null;
    final id = _streamingId;
    if (id == null) return;
    setState(() {
      _update(
        id,
        (m) => m.copyWith(
          streaming: false,
          thinkingDone: m.thinking.length,
          text: m.text.isEmpty ? '_Stopped before the answer began._' : m.text,
        ),
      );
      _expanded[id] = false;
      _streamingId = null;
    });
  }

  void _update(String id, _Message Function(_Message) change) {
    final message = _messages.firstWhere((m) => m.value.id == id);
    message.value = change(message.value);
  }

  void _onComposerHeight(double height) {
    if ((height - _composerHeight).abs() <= 0.5) return;
    setState(() => _composerHeight = height);
  }

  @override
  Widget build(BuildContext context) => SettingsLayout(
    settingsKey: const Key('assistant.settings'),
    body: _chat(context),
    settings: _settings(),
  );

  List<Widget> _settings() => [
    SettingsSection(
      title: 'New turns',
      children: [
        SettingChoice<_NewTurn>(
          key: const Key('assistant.new_turn'),
          label: 'When you send',
          hint: _newTurn.hint,
          value: _newTurn,
          options: {for (final t in _NewTurn.values) t: t.label},
          onChanged: (v) => setState(() => _newTurn = v),
        ),
        if (_newTurn.pins) ...[
          SettingPresets<_AnchorPreset>(
            presets: {for (final p in _AnchorPreset.values) p: p.label},
            selected: _AnchorPreset.values
                .where((p) => p.config == _anchor)
                .firstOrNull,
            onPick: (p) => setState(() => _anchor = p.config),
          ),
          SettingSlider(
            key: const Key('assistant.alignment'),
            label: 'alignment',
            hint: 'Where the prompt rests: 0 at the top.',
            value: _anchor.alignment,
            min: 0,
            max: 0.6,
            divisions: 12,
            format: (v) => v.toStringAsFixed(2),
            onChanged: (v) =>
                setState(() => _anchor = _anchor.copyWith(alignment: v)),
          ),
          SettingSlider(
            key: const Key('assistant.trailing'),
            label: 'minTrailingFraction',
            hint: 'Room kept below a tall prompt for the reply.',
            value: _anchor.minTrailingFraction ?? 0,
            min: 0,
            max: 0.8,
            divisions: 16,
            format: (v) => v == 0 ? 'null' : v.toStringAsFixed(2),
            onChanged: (v) => setState(
              () => _anchor = _anchor.copyWith(
                minTrailingFraction: v == 0 ? null : v,
              ),
            ),
          ),
          SettingToggle(
            key: const Key('assistant.show_stage'),
            label: 'Show the reserved space',
            value: _showStage,
            onChanged: (v) => setState(() => _showStage = v),
          ),
        ],
      ],
    ),
    SettingsSection(
      title: 'Scroll motion',
      children: [
        SettingPresets<_MotionPreset>(
          presets: {for (final p in _MotionPreset.values) p: p.label},
          selected: _matchingMotion,
          onPick: (p) => setState(() {
            _motionMilliseconds = p.milliseconds;
            _motionBounce = p.bounce;
          }),
        ),
        SettingSlider(
          label: 'Duration',
          value: _motionMilliseconds,
          min: 0,
          max: 900,
          divisions: 36,
          format: (v) => v < 1 ? 'Instant' : '${v.round()} ms',
          onChanged: (v) => setState(() => _motionMilliseconds = v),
        ),
        SettingSlider(
          label: 'Bounce',
          hint: 'The autoScrollMotion spring, for pins, following and jumps.',
          value: _motionBounce,
          min: 0,
          max: 0.5,
          divisions: 20,
          format: (v) => v.toStringAsFixed(2),
          onChanged: (v) => setState(() => _motionBounce = v),
        ),
      ],
    ),
    SettingsSection(
      title: 'Prompt flight',
      children: [
        SettingToggle(
          key: const Key('assistant.flies'),
          label: 'Fly typed prompts',
          hint: 'The draft flies from the composer into its bubble.',
          value: _flies,
          onChanged: (v) => setState(() => _flies = v),
        ),
        if (_flies) ...[
          SettingPresets<_FlightPreset>(
            presets: {for (final p in _FlightPreset.values) p: p.label},
            selected: _matchingFlight,
            onPick: (p) => setState(() {
              _flightMilliseconds = p.milliseconds;
              _flightBounce = p.bounce;
            }),
          ),
          SettingSlider(
            label: 'Duration',
            value: _flightMilliseconds,
            min: 100,
            max: 1200,
            divisions: 22,
            format: (v) => '${v.round()} ms',
            onChanged: (v) => setState(() => _flightMilliseconds = v),
          ),
          SettingSlider(
            label: 'Bounce',
            hint: 'The TurnFlight.motion spring the prompt lands with.',
            value: _flightBounce,
            min: 0,
            max: 0.5,
            divisions: 20,
            format: (v) => v.toStringAsFixed(2),
            onChanged: (v) => setState(() => _flightBounce = v),
          ),
          SettingChoice<_Crossfade>(
            key: const Key('assistant.crossfade'),
            label: 'Crossfade',
            hint: _crossfade.hint,
            value: _crossfade,
            options: {for (final c in _Crossfade.values) c: c.label},
            onChanged: (v) => setState(() => _crossfade = v),
          ),
        ],
        SettingToggle(
          key: const Key('assistant.slow_motion'),
          label: 'Slow motion',
          hint: 'Plays every animation five times slower.',
          value: _slowMotion,
          onChanged: (v) => setState(() {
            _slowMotion = v;
            timeDilation = v ? 5 : 1;
          }),
        ),
      ],
    ),
    SettingsSection(
      title: 'Reply',
      children: [
        SettingChoice<_StreamSpeed>(
          label: 'Stream speed',
          value: _speed,
          options: {for (final s in _StreamSpeed.values) s: s.label},
          onChanged: (v) => setState(() => _speed = v),
        ),
        SettingToggle(
          label: 'Thinking steps',
          value: _thinking,
          onChanged: (v) => setState(() => _thinking = v),
        ),
      ],
    ),
    SettingsSection(
      title: 'Layout',
      children: [
        SettingSlider(
          label: 'itemSpacing',
          value: _itemSpacing,
          min: 8,
          max: 48,
          divisions: 10,
          format: (v) => '${v.round()} px',
          onChanged: (v) => setState(() => _itemSpacing = v),
        ),
      ],
    ),
  ];

  Widget _chat(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    return ColoredBox(
      color: colors.background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gutter = math.max<double>(16, (constraints.maxWidth - 720) / 2);
          // The view keeps the keyboard clear below the messages by itself;
          // the composer is lifted above it here.
          final keyboard = keyboardInsetOf(context);
          return Stack(
            children: [
              CoilScrollArea(
                controller: _controller,
                edgeFades: CoilEdgeFades.none,
                keyboard: false,
                child: TurnScrollView<Object>(
                  key: _scrollViewKey,
                  controller: _controller,
                  itemCount: _messages.length,
                  itemId: (i) => _messages[i].value.id,
                  // Your prompt rests at the top while its reply streams.
                  pinnedId: _newTurn.pins ? _pinnedId : null,
                  anchorConfig: _anchor,
                  // Once the reply outgrows the screen, follow it, until you
                  // scroll away.
                  followBottom: _newTurn.follows,
                  autoScrollMotion: _motion,
                  itemSpacing: _itemSpacing,
                  // The messages stay above the keyboard.
                  shiftWithBottomEdge: true,
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    20,
                    gutter,
                    _composerHeight + 24,
                  ),
                  leadingSlivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: Center(
                          child: Text(
                            'Today',
                            style: text.muted.caption.copyWith(
                              fontWeight: text.emphasis,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  itemBuilder: (context, i) => _item(context, _messages[i]),
                ),
              ),
              if (_showStage && _newTurn.pins && _pinnedId != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: StageOverlay(scrollViewKey: _scrollViewKey),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: keyboard + _composerHeight + 8,
                child: Center(
                  child: _LatestPill(
                    awayFromBottom: _controller.isAwayFromBottom,
                    autoScrolling: _controller.isAutoScrolling,
                    onPressed: _controller.scrollToBottom,
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: keyboard,
                child: _HeightObserver(
                  onHeight: _onComposerHeight,
                  child: _Composer(
                    draftId: _draftId,
                    gutter: gutter,
                    streaming: _streaming,
                    controller: _composer,
                    focusNode: _composerFocus,
                    onSuggestion: _sendSuggestion,
                    onSend: _sendTyped,
                    onStop: _stop,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Animates a message in only when it was just sent, not each time the
  /// list builds it again after it scrolled away.
  Widget _item(BuildContext context, ValueNotifier<_Message> message) =>
      EnterOnce(
        fresh: _fresh.contains(message.value.id),
        builder: (context, entrance) => ValueListenableBuilder(
          valueListenable: message,
          builder: (context, message, _) =>
              _message(context, message, entrance),
        ),
      );

  Widget _message(
    BuildContext context,
    _Message message,
    CoilChatMessageEntrance entrance,
  ) {
    if (message.role == _Role.user) {
      // A typed prompt's words fly in from the composer, and its bubble
      // grows around them on the way.
      return TurnFlightCarrier(
        child: CoilChatMessage(
          sender: CoilChatSender.user,
          entrance: entrance,
          time: Text(message.time),
          timeLabel: message.time,
          child: TurnFlight(
            id: message.id,
            motion: _flightMotion,
            shuttleBuilder: _crossfade.builder,
            // A pasted code block reads as code; plain words stay plain.
            child: message.text.contains('```')
                ? CoilMarkdown(message.text)
                : Text(message.text),
          ),
        ),
      );
    }

    final colors = CoilTheme.of(context).colors;
    final copy = _copies.putIfAbsent(message.id, CoilCopyController.new);
    final thinking = message.thinking;
    final thought = message.thinkingDone >= thinking.length;
    return CoilChatMessage(
      sender: CoilChatSender.assistant,
      entrance: entrance,
      time: Text(message.streaming ? 'Writing…' : message.time),
      timeLabel: message.streaming ? 'Writing' : message.time,
      actions: [
        if (!message.streaming && message.text.isNotEmpty)
          CoilChatMessageAction(
            label: const Text('Copy'),
            icon: Semantics(
              label: 'Copy reply',
              child: CoilCopyGlyph.listening(controller: copy),
            ),
            onPressed: () => copy.copy(message.text, context: context),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (thinking.isNotEmpty) ...[
            CoilThinkingSteps(
              label: Text(
                thought
                    ? 'Thought for ${_seconds(thinking.length)}'
                    : 'Thinking…',
              ),
              expanded: _expanded[message.id] ?? false,
              onChanged: (open) {
                // The steps open and close below what was tapped, even while
                // the view follows the reply.
                _controller.hold(message.id);
                setState(() => _expanded[message.id] = open);
              },
              steps: [
                for (final (i, step) in thinking.indexed)
                  if (i <= message.thinkingDone)
                    CoilThinkingStep(
                      key: ValueKey('${message.id}.$i'),
                      title: Text(step.title),
                      detail: Text(step.detail),
                      status: i < message.thinkingDone
                          ? CoilThinkingStepStatus.done
                          : CoilThinkingStepStatus.running,
                    ),
              ],
            ),
            if (message.text.isNotEmpty) const SizedBox(height: 12),
          ],
          if (message.text.isNotEmpty)
            CoilMarkdown(
              message.text,
              streaming: message.streaming,
              trailing: message.streaming
                  ? Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: colors.brand,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        child: const SizedBox(width: 6, height: 14),
                      ),
                    )
                  : null,
            ),
        ],
      ),
    );
  }

  String _seconds(int steps) =>
      '${(steps * _thinkingStep.inMilliseconds / 1000).toStringAsFixed(1)} s';

  String _clock(int turn) {
    final minutes = 42 + turn * 3;
    return '${10 + minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}';
  }
}

/// The suggestions and the message field, docked to the bottom.
class _Composer extends StatelessWidget {
  const _Composer({
    required this.draftId,
    required this.gutter,
    required this.streaming,
    required this.controller,
    required this.focusNode,
    required this.onSuggestion,
    required this.onSend,
    required this.onStop,
  });

  /// The id of the prompt the draft becomes once sent.
  final Object draftId;
  final double gutter;
  final bool streaming;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<AssistantSuggestion> onSuggestion;
  final ValueChanged<String> onSend;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final motion = CoilTheme.motionOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colors.background.withValues(alpha: 0),
                  colors.background,
                ],
              ),
            ),
            child: const SizedBox(height: 20),
          ),
        ),
        ColoredBox(
          color: colors.background,
          child: SingleMotionBuilder(
            value: streaming ? 0 : 1,
            motion: streaming ? motion.fadeExit : motion.standard,
            // Hidden suggestions keep their room, so the composer, and the
            // room the messages keep for it, never move when they fade.
            builder: (context, t, child) => Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: IgnorePointer(
                ignoring: streaming,
                child: ExcludeSemantics(excluding: streaming, child: child),
              ),
            ),
            child: TurnsActionStrip(
              padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 8),
              children: [
                for (final suggestion in assistantSuggestions)
                  CoilButton(
                    key: Key('assistant.suggestion.${suggestion.id}'),
                    variant: CoilButtonVariant.secondary,
                    size: CoilSize.compact,
                    style: const CoilButtonStyle(radius: 999),
                    leading: Icon(suggestion.icon, size: 14),
                    onPressed: () => onSuggestion(suggestion),
                    child: Text(suggestion.label),
                  ),
              ],
            ),
          ),
        ),
        ColoredBox(
          color: colors.background,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              gutter,
              0,
              gutter,
              12 + MediaQuery.paddingOf(context).bottom,
            ),
            child: TurnFlight(
              id: draftId,
              child: PromptField(
                controller: controller,
                focusNode: focusNode,
                placeholder: 'Ask anything',
                onSend: onSend,
                onStop: streaming ? onStop : null,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// "Latest", while you are away from the bottom and nothing is flying
/// there already.
class _LatestPill extends StatelessWidget {
  const _LatestPill({
    required this.awayFromBottom,
    required this.autoScrolling,
    required this.onPressed,
  });

  final ValueListenable<bool> awayFromBottom;
  final ValueListenable<bool> autoScrolling;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final motion = CoilTheme.motionOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([awayFromBottom, autoScrolling]),
      builder: (context, child) {
        final visible = awayFromBottom.value && !autoScrolling.value;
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
        key: const Key('assistant.latest'),
        size: CoilSize.compact,
        style: const CoilButtonStyle(radius: 999),
        leading: const Icon(LucideIcons.arrowDown, size: 14),
        onPressed: onPressed,
        child: const Text('Latest'),
      ),
    );
  }
}

class _HeightObserver extends SingleChildRenderObjectWidget {
  const _HeightObserver({required this.onHeight, required super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHeightObserver(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderHeightObserver renderObject,
  ) {
    renderObject.onHeight = onHeight;
  }
}

class _RenderHeightObserver extends RenderProxyBox {
  _RenderHeightObserver(this.onHeight);

  ValueChanged<double> onHeight;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (_last == null || (height - _last!).abs() > 0.5) {
      _last = height;
      WidgetsBinding.instance.addPostFrameCallback((_) => onHeight(height));
    }
  }
}
