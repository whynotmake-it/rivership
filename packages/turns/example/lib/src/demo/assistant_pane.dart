import 'dart:async';
import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:motor/motor.dart';
import 'package:turns/turns.dart';
import 'package:turns_example/src/demo/demo_composer.dart';
import 'package:turns_example/src/demo/demo_copy.dart';
import 'package:turns_example/src/demo/demo_data.dart';
import 'package:turns_example/src/demo/demo_day_header.dart';
import 'package:turns_example/src/demo/demo_theme.dart';
import 'package:turns_example/src/demo/latest_button.dart';
import 'package:turns_example/src/demo/morph.dart';
import 'package:turns_example/src/shell/enter_once.dart';

/// The assistant chat: eight months of history, and three scripted turns
/// the presenter ghost-types.
///
/// Each key typed into the composer types the next few characters of the
/// next scripted prompt, so any typing comes out as the script.
class AssistantPane extends StatefulWidget {
  const AssistantPane({
    required this.leaving,
    required this.onSwitch,
    super.key,
  });

  /// Whether the chat is giving way to the team chat: its pieces leave,
  /// newest messages first.
  final bool leaving;

  /// Called by the button under the last scripted reply.
  final VoidCallback onSwitch;

  @override
  State<AssistantPane> createState() => _AssistantPaneState();
}

class _AssistantPaneState extends State<AssistantPane> {
  static const _anchor = TurnAnchorConfig(
    alignment: 0.2,
    minTrailingFraction: 0.5,
  );
  static const _thinkingStep = Duration(milliseconds: 650);

  /// A word with the whitespace before it, and the list marker or heading
  /// hashes it opens a line with.
  static final _words = RegExp(r'\s*(?:(?:[-*>]|#{1,6}|\d+\.)\s+)?\S+');

  final _controller = TurnScrollController(debugLabel: 'Demo.assistant');
  final _composer = TextEditingController();
  final _composerFocus = FocusNode(debugLabel: 'Demo.composer');

  late var _messages = [...AssistantHistory.messages];

  /// The next scripted prompt, and how much of it the composer shows.
  var _prompt = 0;
  var _ghost = 0;
  var _settingGhost = false;

  /// The id the composer's draft is sent as, so its text flies into the
  /// prompt it becomes.
  var _draft = 0;
  String get _draftId => 'draft-$_draft';

  String? _pinnedId;
  String? _streamingId;

  /// Counts replies, so one that was overtaken stops.
  var _run = 0;

  final _fresh = <String>{};
  final _expanded = <String, bool>{};
  String? _highlighted;
  Timer? _highlightTimer;
  double _composerHeight = 96;

  String? get _script =>
      _prompt < demoPrompts.length ? demoPrompts[_prompt] : null;

  @override
  void initState() {
    super.initState();
    _composer.addListener(_onComposerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _composerFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _run++;
    _highlightTimer?.cancel();
    _controller.dispose();
    _composer
      ..removeListener(_onComposerChanged)
      ..dispose();
    _composerFocus.dispose();
    super.dispose();
  }

  /// Turns whatever was typed into the next characters of the script.
  void _onComposerChanged() {
    if (_settingGhost) return;
    final script = _script;
    if (script == null) return;
    final shown = script.substring(0, _ghost);
    final typed = _composer.text;
    if (typed == shown) return;
    final grew = typed.length - shown.length;
    _ghost = grew > 0
        ? math.min(script.length, _ghost + grew)
        : math.max(0, _ghost + grew);
    final text = script.substring(0, _ghost);
    _settingGhost = true;
    _composer.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _settingGhost = false;
  }

  void _send(String typed) {
    if (_streamingId != null) return;
    final script = _script;
    final prompt = script ?? typed.trim();
    if (prompt.isEmpty) return;
    final reply = script == null ? null : demoReplies[_prompt];
    if (script != null) {
      _prompt++;
      _ghost = 0;
    }
    final id = _draftId;
    _draft++;
    // Cleared in the frame the draft is sent, so its text flies.
    _settingGhost = true;
    _composer.clear();
    _settingGhost = false;
    final replyId = '$id-reply';
    final now = DateTime.now();
    final time = clockOf(now.hour * 60 + now.minute);
    final today = demoToday;
    _fresh.add(replyId);
    _expanded[replyId] = true;
    setState(() {
      _messages = [
        ..._messages,
        AiMessage(
          id: id,
          fromUser: true,
          text: prompt,
          day: today,
          time: time,
        ),
        if (reply != null)
          AiMessage(
            id: replyId,
            fromUser: false,
            text: '',
            day: today,
            time: time,
            steps: reply.steps,
            streaming: true,
            action: reply.action,
          ),
      ];
      _pinnedId = id;
      _streamingId = reply == null ? null : replyId;
    });
    if (reply != null) unawaited(_play(replyId, reply));
  }

  /// Thinks, then streams [reply] part by part.
  Future<void> _play(String id, DemoReply reply) async {
    final run = ++_run;
    bool alive() => mounted && run == _run;
    final random = math.Random(run);

    for (var i = 0; i < reply.steps.length; i++) {
      await Future<void>.delayed(_thinkingStep);
      if (!alive()) return;
      setState(() {
        _update(id, (m) => m.copyWith(stepsDone: i + 1));
        if (i == reply.steps.length - 1) _expanded[id] = false;
      });
    }
    if (reply.steps.isNotEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }

    var written = '';
    for (final part in reply.parts) {
      switch (part) {
        case PausePart(:final duration):
          await Future<void>.delayed(duration);
          if (!alive()) return;
        case StreamPart(:final text, :final pace):
          final full = text.replaceAll(
            '{count}',
            _thousands(_messages.length - 1),
          );
          // A word at a time, with the list marker or heading hashes it
          // starts a line with, so a block never shows a bare marker.
          final words = _words.allMatches(full).toList();
          for (var i = 0; i < words.length; i += pace.words) {
            final jitter = pace.jitter.inMilliseconds;
            await Future<void>.delayed(
              pace.tick +
                  Duration(
                    milliseconds: jitter == 0 ? 0 : random.nextInt(jitter),
                  ),
            );
            if (!alive()) return;
            final end = words[math.min(words.length, i + pace.words) - 1].end;
            final shown = written + full.substring(0, end);
            setState(() => _update(id, (m) => m.copyWith(text: shown)));
          }
          written += full;
      }
    }
    setState(() {
      _update(id, (m) => m.copyWith(streaming: false));
      _streamingId = null;
    });
  }

  void _update(String id, AiMessage Function(AiMessage) change) {
    _messages = [
      for (final message in _messages)
        if (message.id == id) change(message) else message,
    ];
  }

  void _stop() {
    _run++;
    final id = _streamingId;
    if (id == null) return;
    setState(() {
      _update(id, (m) => m.copyWith(streaming: false));
      _streamingId = null;
    });
  }

  Future<void> _onLink(String destination) async {
    if (destination != firstMessageLink) return;
    final flight = _controller.scrollTo(
      AssistantHistory.firstId,
      alignment: 0.2,
    );
    if (await flight.ended && mounted) _highlight(AssistantHistory.firstId);
  }

  void _highlight(String id) {
    _highlightTimer?.cancel();
    setState(() => _highlighted = id);
    _highlightTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted && _highlighted == id) setState(() => _highlighted = null);
    });
  }

  void _onComposerHeight(double height) {
    if ((height - _composerHeight).abs() <= 0.5) return;
    setState(() => _composerHeight = height);
  }

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final leaving = widget.leaving;
    return _Leaving(
      leaving: leaving,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stagger(
            shown: !leaving,
            offset: const Offset(0, -8),
            child: SizedBox(
              height: 52,
              child: Center(
                child: Text(
                  'Assistant',
                  style: text.caption.copyWith(fontWeight: text.emphasis),
                ),
              ),
            ),
          ),
          Expanded(
            child: IgnorePointer(
              ignoring: leaving,
              child: LayoutBuilder(builder: _body),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, BoxConstraints constraints) {
    final gutter = math.max<double>(24, (constraints.maxWidth - 720) / 2);
    final leaving = widget.leaving;
    final colors = CoilTheme.of(context).colors;
    return Stack(
      children: [
        CoilScrollArea(
          controller: _controller,
          keyboard: false,
          edgeFades: CoilEdgeFades.none,
          child: TurnScrollView<DateTime>.sectioned(
            controller: _controller,
            itemCount: _messages.length,
            itemId: (i) => _messages[i].id,
            sectionId: (i) => _messages[i].day,
            sectionHeaderBuilder: (context, day) => _LeavingStagger(
              child: DemoDayHeader(label: dayLabel(day)),
            ),
            stuckSectionHeaderBuilder: (context, day) => _LeavingStagger(
              child: DemoDayHeader(label: dayLabel(day)),
            ),
            sectionHeaderSpacing: 8,
            // Your prompt rests a fifth of the way down while its reply
            // streams in below it, and once the reply outgrows the screen
            // the view follows it, until you scroll away.
            pinnedId: _pinnedId,
            anchorConfig: _anchor,
            followBottom: true,
            padding: EdgeInsets.fromLTRB(
              gutter,
              8,
              gutter,
              _composerHeight - 8,
            ),
            itemBuilder: _item,
          ),
        ),
        Positioned(
          left: gutter - 12,
          right: gutter - 12,
          bottom: 0,
          child: Stagger(
            shown: !leaving,
            offset: const Offset(0, 24),
            motion: const Motion.smoothSpring(
              duration: Duration(milliseconds: 180),
            ),
            child: _HeightObserver(
              onHeight: _onComposerHeight,
              // What scrolls under the composer fades into the page, so
              // the card floats over the chat without a hard edge.
              child: _Scrim(
                color: colors.background,
                child: DemoComposer(
                  draftId: _draftId,
                  streaming: _streamingId != null,
                  controller: _composer,
                  focusNode: _composerFocus,
                  placeholder: 'Ask anything',
                  onSend: _send,
                  onStop: _stop,
                ),
              ),
            ),
          ),
        ),
        // Above the composer's scrim, which would take its taps.
        Positioned(
          left: 0,
          right: 0,
          bottom: _composerHeight - 28,
          child: Center(
            child: LatestButton(
              key: const Key('demo.latest'),
              controller: _controller,
            ),
          ),
        ),
      ],
    );
  }

  Widget _item(BuildContext context, int i) {
    final message = _messages[i];
    final rank = _messages.length - 1 - i;
    return _LeavingStagger(
      delay: staggerDelay(rank, step: 30, cap: 12),
      child: Glow(
        on: _highlighted == message.id,
        color: landedLight(context),
        outset: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        radius: 18,
        child: EnterOnce(
          fresh: _fresh.contains(message.id),
          builder: (context, entrance) => message.fromUser
              ? _promptRow(message, entrance)
              : _AssistantMessage(
                  message: message,
                  entrance: entrance,
                  expanded: _expanded[message.id] ?? false,
                  onExpandedChanged: (open) =>
                      setState(() => _expanded[message.id] = open),
                  onLink: (destination) => unawaited(_onLink(destination)),
                  onAction: widget.onSwitch,
                ),
        ),
      ),
    );
  }

  /// A typed prompt: its words fly in from the composer, and its bubble
  /// grows around them on the way.
  Widget _promptRow(AiMessage message, CoilChatMessageEntrance entrance) =>
      TurnFlightCarrier(
        child: CoilChatMessage(
          sender: CoilChatSender.user,
          entrance: entrance,
          child: TurnFlight(
            id: message.id,
            motion: DemoTheme.flight,
            child: Text(message.text),
          ),
        ),
      );

  static String _thousands(int n) => n.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
}

/// A reply: what it thought, in one line that opens into the steps, then
/// the answer, with a caret while it writes.
class _AssistantMessage extends StatefulWidget {
  const _AssistantMessage({
    required this.message,
    required this.entrance,
    required this.expanded,
    required this.onExpandedChanged,
    required this.onLink,
    required this.onAction,
  });

  final AiMessage message;
  final CoilChatMessageEntrance entrance;
  final bool expanded;
  final ValueChanged<bool> onExpandedChanged;
  final ValueChanged<String> onLink;
  final VoidCallback onAction;

  @override
  State<_AssistantMessage> createState() => _AssistantMessageState();
}

class _AssistantMessageState extends State<_AssistantMessage> {
  final _copy = CoilCopyController();

  static const _stepsStyle = CoilThinkingStepsStyle(
    maxWidth: double.infinity,
    triggerPadding: EdgeInsets.symmetric(vertical: 4),
    panelPadding: EdgeInsetsDirectional.only(top: 2, bottom: 4),
    stepPadding: EdgeInsets.symmetric(vertical: 5),
  );

  @override
  void dispose() {
    _copy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    final steps = message.steps;
    final thought = message.stepsDone >= steps.length;
    final waiting = message.streaming && message.text.isEmpty && thought;
    final action = message.action;
    final children = <Widget>[
      if (steps.isNotEmpty)
        CoilThinkingSteps(
          label: Text(
            !thought
                ? '${steps[message.stepsDone].title}…'
                : waiting
                ? 'Thinking…'
                : _summary(steps),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          active: !thought || waiting,
          expanded: widget.expanded,
          onChanged: widget.onExpandedChanged,
          style: _stepsStyle,
          steps: [
            for (final (i, step) in steps.indexed)
              if (i <= message.stepsDone)
                CoilThinkingStep(
                  key: ValueKey('${message.id}.$i'),
                  title: Text(
                    i < message.stepsDone ? step.done : '${step.title}…',
                  ),
                  detail: Text(step.detail),
                  status: i < message.stepsDone
                      ? CoilThinkingStepStatus.done
                      : CoilThinkingStepStatus.running,
                ),
          ],
        )
      else if (waiting)
        const CoilThinkingSteps(
          label: Text('Thinking…'),
          active: true,
          steps: [],
          expanded: false,
          onChanged: null,
          style: _stepsStyle,
        ),
      if (message.text.isNotEmpty)
        CoilMarkdown(
          message.text,
          streaming: message.streaming,
          onTapLink: widget.onLink,
          trailing: message.streaming ? const _Caret() : null,
        ),
      if (action != null && !message.streaming)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Stagger(
            shown: true,
            enter: true,
            delay: const Duration(milliseconds: 250),
            offset: const Offset(0, 8),
            child: CoilButton(
              key: const Key('demo.switch'),
              variant: CoilButtonVariant.secondary,
              trailing: const Icon(LucideIcons.arrowRight),
              onPressed: widget.onAction,
              child: Text(action),
            ),
          ),
        ),
    ];
    final copyable = message.text.trim();
    return CoilChatMessage(
      sender: CoilChatSender.assistant,
      entrance: widget.entrance,
      actions: [
        if (!message.streaming && copyable.isNotEmpty)
          CoilChatMessageAction(
            label: const Text('Copy'),
            icon: CoilCopyGlyph.listening(controller: _copy),
            onPressed: () => unawaited(_copy.copy(copyable, context: context)),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: children,
      ),
    );
  }

  /// "Searched packages, read open issues, checked scroll behaviour".
  static String _summary(List<DemoStep> steps) => [
    for (final (i, step) in steps.indexed)
      if (i == 0)
        step.done
      else
        '${step.done[0].toLowerCase()}${step.done.substring(1)}',
  ].join(', ');
}

/// Fades the chat into [color] above [child], and hides it below.
class _Scrim extends StatelessWidget {
  const _Scrim({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      // Paint only: taps on the fade go through to the chat.
      Positioned.fill(
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.42],
                colors: [color.withValues(alpha: 0), color],
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(0, 40, 0, 20),
        child: child,
      ),
    ],
  );
}

/// The caret at the end of a reply that is still writing: a thin bar in
/// the text's own color that breathes.
class _Caret extends StatelessWidget {
  const _Caret();

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    final size = MediaQuery.textScalerOf(context).scale(style.fontSize ?? 15);
    final color = style.color ?? CoilTheme.of(context).colors.foreground;
    return Semantics(
      label: 'Writing',
      child: CoilPulse(
        halfPeriod: const Duration(milliseconds: 1100),
        builder: (context, t) => Opacity(
          opacity: 0.25 + 0.75 * t,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 2),
            child: SizedBox(
              width: 2,
              height: size * 1.05,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: color,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Whether the chat is leaving, for the rows the list keeps without
/// building them again.
class _Leaving extends InheritedWidget {
  const _Leaving({required this.leaving, required super.child});

  final bool leaving;

  @override
  bool updateShouldNotify(_Leaving oldWidget) => leaving != oldWidget.leaving;
}

/// A row or day header that leaves with the rest of the chat.
class _LeavingStagger extends StatelessWidget {
  const _LeavingStagger({required this.child, this.delay = Duration.zero});

  final Duration delay;
  final Widget child;

  static const _exitMotion = Motion.smoothSpring(
    duration: Duration(milliseconds: 320),
  );

  @override
  Widget build(BuildContext context) => Stagger(
    shown: !context.dependOnInheritedWidgetOfExactType<_Leaving>()!.leaving,
    delay: delay,
    offset: const Offset(0, -16),
    motion: _exitMotion,
    child: child,
  );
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
