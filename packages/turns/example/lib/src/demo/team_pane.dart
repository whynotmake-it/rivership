import 'dart:async';
import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/demo/demo_composer.dart';
import 'package:turns_example/src/demo/demo_copy.dart';
import 'package:turns_example/src/demo/demo_data.dart';
import 'package:turns_example/src/demo/demo_day_header.dart';
import 'package:turns_example/src/demo/demo_theme.dart';
import 'package:turns_example/src/demo/latest_button.dart';
import 'package:turns_example/src/demo/morph.dart';

/// A busy team chat: three channels with thousands of messages each, and
/// #launch-day filling up live.
///
/// It builds itself in when it mounts: the sidebar slides in, then the
/// channel's panel, then the messages stack up from the bottom.
///
/// Typing into the composer ghost-types [teamQuestion]. Once it is sent,
/// the live feed stops and everybody answers at once, then [onFinale] is
/// called.
class TeamPane extends StatefulWidget {
  const TeamPane({required this.onFinale, super.key});

  /// Called once the team has answered [teamQuestion].
  final VoidCallback onFinale;

  static const sidebarWidth = 252.0;

  @override
  State<TeamPane> createState() => _TeamPaneState();
}

class _TeamPaneState extends State<TeamPane> {
  final _random = math.Random(3);
  final _composer = TextEditingController();
  final _composerFocus = FocusNode(debugLabel: 'Demo.team.composer');
  var _controller = TurnScrollController(debugLabel: 'Demo.team');

  var _channel = 0;

  /// What came in live in #launch-day, and what you sent, by channel.
  final _live = <int, List<TeamMessage>>{0: [], 1: [], 2: []};

  /// The next line of the live script.
  var _next = 0;
  var _minute = TeamChannel.lastMinute + 1;

  /// Who is typing in #launch-day.
  final _typing = <Teammate>{};
  Timer? _timer;

  /// Whether you have asked [teamQuestion], and how much of it the
  /// composer shows until then.
  var _asked = false;
  var _ghost = 0;
  var _settingGhost = false;

  /// Unread live messages in #launch-day while another channel is open.
  var _unread = 0;

  int? _highlighted;
  Timer? _highlightTimer;

  /// When the pane mounted: rows built soon after enter, bottom first.
  final _mountedAt = DateTime.now();

  /// Ids that just came in, so they rise in.
  final _fresh = <int>{};

  late List<TeamMessage> _messages = _window();

  List<TeamMessage> _window() => [
    ...TeamChannel.channels[_channel].messages,
    ...?_live[_channel],
  ];

  TeamMessage? _byId(int id) => id < _messages.length ? _messages[id] : null;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1600), _type);
    _composer.addListener(_onComposerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _composerFocus.requestFocus();
    });
  }

  /// Turns whatever is typed in #launch-day into the next characters of
  /// [teamQuestion].
  void _onComposerChanged() {
    if (_settingGhost || _asked || _channel != 0) return;
    final shown = teamQuestion.substring(0, _ghost);
    final typed = _composer.text;
    if (typed == shown) return;
    final grew = typed.length - shown.length;
    _ghost = (_ghost + grew).clamp(0, teamQuestion.length);
    final text = teamQuestion.substring(0, _ghost);
    _settingGhost = true;
    _composer.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _settingGhost = false;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _highlightTimer?.cancel();
    _controller.dispose();
    _composer
      ..removeListener(_onComposerChanged)
      ..dispose();
    _composerFocus.dispose();
    super.dispose();
  }

  /// Someone starts typing the next live line, then sends it.
  void _type() {
    if (!mounted) return;
    final (author, text) = _nextLine();
    setState(
      () => _typing
        ..clear()
        ..add(author),
    );
    _timer = Timer(Duration(milliseconds: 700 + _random.nextInt(600)), () {
      if (!mounted) return;
      _post(
        author,
        text,
        quotes: _next == launchLive.length + 1 ? TeamChannel.planId : null,
      );
      _timer = Timer(
        Duration(milliseconds: 900 + _random.nextInt(1800)),
        _type,
      );
    });
  }

  (Teammate, String) _nextLine() {
    final i = _next++;
    if (i < launchLive.length) return launchLive[i];
    final after = i - launchLive.length;
    if (after < launchAfter.length) return launchAfter[after];
    final people = Teammate.values.where((p) => p != Teammate.you).toList();
    final author = people[_random.nextInt(people.length)];
    final pool = launchDayCopy.lines[author]!;
    return (author, pool[_random.nextInt(pool.length)]);
  }

  int _post(
    Teammate author,
    String text, {
    int? quotes,
    int channel = 0,
    bool unfurl = false,
  }) {
    final base = TeamChannel.channels[channel].messages.length;
    final live = _live[channel]!;
    final message = TeamMessage(
      id: base + live.length,
      author: author,
      day: demoToday,
      minute: _minute,
      text: text,
      quotes: quotes,
      unfurl: unfurl,
      reactions:
          author != Teammate.you && !_asked && _random.nextDouble() < 0.25
          ? [
              (
                ['🎉', '🚀', '👀', '😂'][_random.nextInt(4)],
                1 + _random.nextInt(4),
              ),
            ]
          : const [],
    );
    if (_random.nextBool()) _minute++;
    setState(() {
      live.add(message);
      _typing.remove(author);
      if (channel == _channel) {
        _fresh.add(message.id);
        // Only on arrival: scrolled away and back, it is simply there.
        Timer(const Duration(seconds: 1), () => _fresh.remove(message.id));
        _messages = _window();
      } else {
        _unread++;
      }
    });
    return message.id;
  }

  void _send(String text) {
    var body = text.trim();
    if (body.isEmpty) return;
    final asks = !_asked && _channel == 0;
    if (asks) {
      body = teamQuestion;
      _asked = true;
      // The room goes quiet for the answer.
      _timer?.cancel();
      _typing.clear();
    }
    _settingGhost = true;
    _composer.clear();
    _settingGhost = false;
    _post(Teammate.you, body, channel: _channel);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_controller.scrollToBottom());
    });
    if (asks) unawaited(_answer());
  }

  /// Everybody answers [teamQuestion] at once, then the finale comes in.
  Future<void> _answer() async {
    int? first;
    for (final beat in teamAnswer) {
      await Future<void>.delayed(beat.after);
      if (!mounted) return;
      switch (beat) {
        case StartsTyping(:final people):
          setState(() => _typing.addAll(people));
        case Answers(:final person, :final text, :final unfurl):
          final id = _post(person, text, unfurl: unfurl);
          first ??= id;
        case Reacts(:final emoji):
          final id = first;
          if (id == null) break;
          final live = _live[0]!;
          final at = live.indexWhere((m) => m.id == id);
          setState(() {
            live[at] = live[at].withReaction(emoji);
            if (_channel == 0) _messages = _window();
          });
      }
    }
    await Future<void>.delayed(finaleAfterAnswers);
    if (mounted) widget.onFinale();
  }

  void _open(int channel) {
    if (channel == _channel) return;
    final old = _controller;
    setState(() {
      _channel = channel;
      if (channel == 0) _unread = 0;
      _controller = TurnScrollController(debugLabel: 'Demo.team.$channel');
      _fresh.clear();
      _messages = _window();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  /// Flies to [id] and lights it up once it looks arrived.
  Future<void> _flyTo(int id) async {
    final flight = _controller.scrollTo(id, alignment: 0.3);
    if (!await flight.ended || !mounted) return;
    _highlightTimer?.cancel();
    setState(() => _highlighted = id);
    _highlightTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted && _highlighted == id) setState(() => _highlighted = null);
    });
  }

  /// Whether rows built now are part of the entrance.
  bool get _entering =>
      DateTime.now().difference(_mountedAt) < const Duration(milliseconds: 700);

  @override
  Widget build(BuildContext context) {
    final copy = TeamChannel.channels[_channel].copy;
    return Stack(
      children: [
        Positioned(
          top: 0,
          bottom: 0,
          left: 0,
          width: TeamPane.sidebarWidth,
          child: DelayedValue(
            value: 1,
            from: 0,
            motion: const Motion.smoothSpring(
              duration: Duration(milliseconds: 520),
            ),
            builder: (context, t, child) => Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(-(1 - t) * 24, 0),
                child: child,
              ),
            ),
            child: _Sidebar(
              channel: _channel,
              unread: _unread,
              onOpen: _open,
            ),
          ),
        ),
        // The channel sits on a raised panel, inset from the window's
        // edges, so the sidebar reads as the room around it.
        Positioned.fill(
          left: TeamPane.sidebarWidth,
          top: 8,
          right: 8,
          bottom: 8,
          child: Stagger(
            shown: true,
            enter: true,
            delay: const Duration(milliseconds: 40),
            offset: const Offset(0, 12),
            child: CoilSurface(
              offset: 1,
              shadowLevel: 2,
              borderRadius: BorderRadius.circular(14),
              child: ClipRSuperellipse(
                borderRadius: BorderRadius.circular(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Header(copy: copy),
                    Expanded(child: _list(context)),
                    Stagger(
                      shown: true,
                      enter: true,
                      delay: const Duration(milliseconds: 60),
                      offset: const Offset(0, 24),
                      child: _composerArea(context, copy),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _list(BuildContext context) {
    final copy = TeamChannel.channels[_channel].copy;
    final colors = CoilTheme.of(context).colors;
    return Stack(
      children: [
        CoilScrollArea(
          controller: _controller,
          semanticLabel: '#${copy.name} messages',
          style: CoilScrollAreaStyle(
            fadeColor: colors.surface(2),
            fadeStartExtent: 20,
            fadeEndExtent: 28,
          ),
          child: TurnScrollView<DateTime>.sectioned(
            key: ValueKey('team.$_channel'),
            controller: _controller,
            itemCount: _messages.length,
            itemId: (i) => _messages[i].id,
            sectionId: (i) => _messages[i].day,
            sectionHeaderBuilder: _day,
            stuckSectionHeaderBuilder: _day,
            // New messages keep the view at the bottom, until you scroll
            // away.
            followBottom: true,
            itemSpacing: 0,
            padding: const EdgeInsets.only(top: 4, bottom: 16),
            itemBuilder: _row,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 12,
          child: Center(
            child: LatestButton(
              key: const Key('demo.team.latest'),
              controller: _controller,
            ),
          ),
        ),
      ],
    );
  }

  Widget _day(BuildContext context, DateTime day) => Stagger(
    shown: true,
    enter: _entering,
    delay: const Duration(milliseconds: 360),
    offset: const Offset(0, -6),
    child: DemoDayHeader(label: dayLabel(day)),
  );

  Widget _row(BuildContext context, int i) {
    final message = _messages[i];
    final previous = i > 0 ? _messages[i - 1] : null;
    final continues =
        previous != null &&
        previous.author == message.author &&
        previous.day == message.day &&
        message.minute - previous.minute <= 5 &&
        message.quotes == null;
    final quotes = message.quotes;
    final rank = _messages.length - 1 - i;
    final fresh = _fresh.contains(message.id);
    final entering = _entering && rank < 18;
    return Stagger(
      key: ValueKey('demo.team.${message.id}'),
      shown: true,
      enter: fresh || entering,
      delay: entering ? staggerDelay(rank, step: 32, base: 60) : Duration.zero,
      offset: Offset(0, fresh ? 10 : 18),
      child: _TeamRow(
        message: message,
        continues: continues,
        quoted: quotes == null ? null : _byId(quotes),
        highlighted: _highlighted == message.id,
        onQuoteTap: () {
          if (quotes != null) unawaited(_flyTo(quotes));
        },
      ),
    );
  }

  Widget _composerArea(BuildContext context, ChannelCopy copy) {
    final typing = _channel == 0 ? _typing.toList() : const <Teammate>[];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          DemoComposer(
            key: const Key('demo.team.composer'),
            controller: _composer,
            focusNode: _composerFocus,
            placeholder: 'Message #${copy.name}',
            onSend: _send,
          ),
          SizedBox(
            height: 26,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: _Typing(people: typing),
            ),
          ),
        ],
      ),
    );
  }
}

/// The colors of [person]: a quiet tint to sit on, and an ink to write in.
({Color fill, Color ink}) _tint(BuildContext context, Teammate person) {
  final dark = CoilTheme.of(context).brightness == Brightness.dark;
  return (
    fill: HSLColor.fromAHSL(
      1,
      person.hue,
      dark ? 0.2 : 0.42,
      dark ? 0.24 : 0.9,
    ).toColor(),
    ink: HSLColor.fromAHSL(
      1,
      person.hue,
      dark ? 0.5 : 0.38,
      dark ? 0.8 : 0.34,
    ).toColor(),
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.person, required this.size});

  final Teammate person;
  final double size;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    final tint = _tint(context, person);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: tint.fill,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(size * 0.3),
            side: BorderSide(color: colors.borderFaint),
          ),
        ),
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child: Text(
              person.initials,
              style: text.micro.copyWith(
                fontSize: size * 0.36,
                height: 1,
                letterSpacing: 0.2,
                color: tint.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.channel,
    required this.unread,
    required this.onOpen,
  });

  final int channel;
  final int unread;
  final ValueChanged<int> onOpen;

  /// Who is around: a dot for here, a ring for away.
  static bool _here(Teammate person) => person.index.isEven;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    return Padding(
      // Room for the window's traffic lights.
      padding: const EdgeInsets.only(top: 36),
      child: CoilSidebar(
        semanticLabel: 'Workspace',
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 10),
              child: Row(
                spacing: 10,
                children: [
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: colors.foreground,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                    child: SizedBox.square(
                      dimension: 24,
                      child: Center(
                        child: Text(
                          'K',
                          style: text.caption.copyWith(
                            color: colors.background,
                            fontWeight: FontWeight.w700,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'Kite',
                      style: text.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Icon(
                    LucideIcons.squarePen,
                    size: 16,
                    color: colors.mutedForeground,
                  ),
                ],
              ),
            ),
            CoilSidebarMenu(
              items: [
                CoilSidebarItem(
                  label: const Text('Search'),
                  leading: const Icon(LucideIcons.search),
                  trailing: CoilKbd('⌘K'),
                  onPressed: () {},
                ),
                CoilSidebarItem(
                  label: const Text('Activity'),
                  leading: const Icon(LucideIcons.bell),
                  onPressed: () {},
                ),
              ],
            ),
          ],
        ),
        footer: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
          child: Row(
            spacing: 10,
            children: [
              const _Avatar(person: Teammate.you, size: 28),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'You',
                      style: text.caption.copyWith(fontWeight: text.emphasis),
                    ),
                    Text('Shipping today', style: text.muted.micro),
                  ],
                ),
              ),
              Icon(
                LucideIcons.settings2,
                size: 16,
                color: colors.mutedForeground,
              ),
            ],
          ),
        ),
        children: [
          CoilSidebarGroup(
            label: const Text('Channels'),
            child: CoilSidebarMenu(
              items: [
                for (final (i, c) in TeamChannel.channels.indexed)
                  CoilSidebarItem(
                    label: Text(c.copy.name),
                    leading: const Icon(LucideIcons.hash),
                    selected: i == channel,
                    onPressed: () => onOpen(i),
                    trailing: i == 0 && unread > 0
                        ? CoilBadge(child: Text('$unread'))
                        : null,
                  ),
              ],
            ),
          ),
          CoilSidebarGroup(
            label: const Text('Direct messages'),
            child: CoilSidebarMenu(
              items: [
                for (final person in Teammate.values)
                  if (person != Teammate.you)
                    CoilSidebarItem(
                      label: Text(person.name),
                      leading: CoilSidebarDot(
                        _here(person)
                            ? CoilSidebarDotStyle.filled
                            : CoilSidebarDotStyle.ring,
                      ),
                      onPressed: () {},
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.copy});

  final ChannelCopy copy;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    const people = [
      Teammate.maya,
      Teammate.devon,
      Teammate.priya,
      Teammate.sam,
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.borderFaint)),
      ),
      child: SizedBox(
        height: 52,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 10),
          child: Row(
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '# ',
                      style: TextStyle(color: colors.mutedForeground),
                    ),
                    TextSpan(text: copy.name),
                  ],
                ),
                style: text.body.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 14),
              Flexible(
                child: Text(
                  copy.topic,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.muted.caption,
                ),
              ),
              const Spacer(),
              CoilButton(
                size: CoilSize.compact,
                variant: CoilButtonVariant.ghost,
                onPressed: () {},
                leading: SizedBox(
                  width: 16.0 * people.length + 6,
                  height: 22,
                  child: Stack(
                    children: [
                      for (final (i, person) in people.indexed)
                        Positioned(
                          left: i * 16.0,
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: BorderSide(
                                  color: colors.surface(2),
                                  width: 2,
                                ),
                              ),
                            ),
                            child: _Avatar(person: person, size: 22),
                          ),
                        ),
                    ],
                  ),
                ),
                child: Text('6', style: text.caption.tabular),
              ),
              CoilButton.icon(
                size: CoilSize.compact,
                variant: CoilButtonVariant.ghost,
                onPressed: () {},
                semanticLabel: 'Pinned',
                icon: const Icon(LucideIcons.pin),
              ),
              CoilButton.icon(
                size: CoilSize.compact,
                variant: CoilButtonVariant.ghost,
                onPressed: () {},
                semanticLabel: 'More',
                icon: const Icon(LucideIcons.ellipsis),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Maya is typing", or who else is, with three dots that rise and fall in
/// turn.
class _Typing extends StatefulWidget {
  const _Typing({required this.people});

  final List<Teammate> people;

  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> {
  /// What it last said, kept while it fades out.
  var _said = const <Teammate>[];

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final typing = widget.people.isNotEmpty;
    if (typing) _said = widget.people;
    final names = [for (final p in _said) p.firstName];
    final strong = TextStyle(
      fontWeight: text.emphasis,
      color: colors.foreground,
    );
    final spans = switch (names.length) {
      0 => const <InlineSpan>[],
      1 => [
        TextSpan(text: names[0], style: strong),
        const TextSpan(text: ' is typing…'),
      ],
      2 => [
        TextSpan(text: names[0], style: strong),
        const TextSpan(text: ' and '),
        TextSpan(text: names[1], style: strong),
        const TextSpan(text: ' are typing…'),
      ],
      _ => [
        TextSpan(text: 'Several people', style: strong),
        const TextSpan(text: ' are typing…'),
      ],
    };
    return SingleMotionBuilder(
      value: typing ? 1 : 0,
      motion: CoilTheme.motionOf(context).standard,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 4 * (1 - t)),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            CoilPulse(
              active: typing,
              halfPeriod: const Duration(milliseconds: 520),
              builder: (context, t) => Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 3,
                children: [
                  for (var i = 0; i < 3; i++)
                    Opacity(
                      opacity:
                          0.3 +
                          0.7 *
                              (1 - ((t * 1.6 - i * 0.3) - 0.5).abs() * 2).clamp(
                                0.0,
                                1.0,
                              ),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: colors.mutedForeground,
                          shape: const CircleBorder(),
                        ),
                        child: const SizedBox.square(dimension: 4),
                      ),
                    ),
                ],
              ),
            ),
            Text.rich(
              TextSpan(children: spans),
              style: text.micro.copyWith(color: colors.mutedForeground),
            ),
          ],
        ),
      ),
    );
  }
}

class _TeamRow extends StatefulWidget {
  const _TeamRow({
    required this.message,
    required this.continues,
    required this.quoted,
    required this.highlighted,
    required this.onQuoteTap,
  });

  final TeamMessage message;
  final bool continues;
  final TeamMessage? quoted;
  final bool highlighted;
  final VoidCallback onQuoteTap;

  @override
  State<_TeamRow> createState() => _TeamRowState();
}

class _TeamRowState extends State<_TeamRow> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final message = widget.message;
    final continues = widget.continues;
    final person = message.author;
    final quoted = widget.quoted;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!continues)
          Padding(
            padding: const EdgeInsets.only(bottom: 1),
            child: Row(
              spacing: 8,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  person.name,
                  style: text.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(message.time, style: text.muted.micro.tabular),
              ],
            ),
          ),
        if (quoted != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: _Quote(quoted: quoted, onTap: widget.onQuoteTap),
            ),
          ),
        _MessageText(text: message.text),
        if (message.unfurl)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: _Unfurl(),
          ),
        if (message.reactions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final (emoji, count) in message.reactions)
                  _Reaction(emoji: emoji, count: count),
              ],
            ),
          ),
      ],
    );

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Glow(
        on: widget.highlighted,
        color: landedLight(context),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: _hovered ? colors.hover : const Color(0x00000000),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, continues ? 2 : 10, 24, 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 36,
                    child: continues
                        ? Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Visibility.maintain(
                              visible: _hovered,
                              child: Text(
                                message.time,
                                textAlign: TextAlign.right,
                                style: text.muted.micro.tabular.copyWith(
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: _Avatar(person: person, size: 36),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: body),
                ],
              ),
            ),
            if (_hovered)
              const Positioned(top: -14, right: 20, child: _RowActions()),
          ],
        ),
      ),
    );
  }
}

/// A message's text, with [turnsLink] set as a link.
class _MessageText extends StatelessWidget {
  const _MessageText({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final style = CoilTheme.textOf(context).body.copyWith(height: 1.45);
    final at = text.indexOf(turnsLink);
    if (at < 0) return Text(text, style: style);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text.substring(0, at)),
          TextSpan(
            text: turnsLink,
            style: TextStyle(
              color: colors.foreground,
              decoration: TextDecoration.underline,
              decorationColor: colors.mutedForeground,
            ),
          ),
          TextSpan(text: text.substring(at + turnsLink.length)),
        ],
      ),
      style: style,
    );
  }
}

/// The preview under a message that sends [turnsLink].
class _Unfurl extends StatelessWidget {
  const _Unfurl();

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: colors.fill,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colors.borderFaint),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            spacing: 12,
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: colors.foreground,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: SizedBox.square(
                  dimension: 44,
                  child: Center(
                    child: Text(
                      't',
                      style: text.title.copyWith(
                        color: colors.background,
                        fontWeight: FontWeight.w700,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text('pub.dev', style: text.muted.micro),
                    Text(
                      'turns $turnsVersion',
                      style: text.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'The hard parts of chat, already done.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.muted.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// React, reply, more: what a hovered message offers.
class _RowActions extends StatelessWidget {
  const _RowActions();

  @override
  Widget build(BuildContext context) => CoilSurface(
    offset: 1,
    shadowLevel: 2,
    borderRadius: BorderRadius.circular(9),
    child: Padding(
      padding: const EdgeInsets.all(2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (icon, label) in const [
            (LucideIcons.smilePlus, 'React'),
            (LucideIcons.reply, 'Reply'),
            (LucideIcons.forward, 'Share'),
            (LucideIcons.ellipsisVertical, 'More'),
          ])
            CoilButton.icon(
              size: CoilSize.compact,
              variant: CoilButtonVariant.ghost,
              onPressed: () {},
              semanticLabel: label,
              icon: Icon(icon),
            ),
        ],
      ),
    ),
  );
}

class _Reaction extends StatelessWidget {
  const _Reaction({required this.emoji, required this.count});

  final String emoji;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    return CoilInteraction(
      onPressed: () {},
      builder: (context, states, child) => DecoratedBox(
        decoration: ShapeDecoration(
          color: states.contains(WidgetState.hovered)
              ? colors.fillStrong
              : colors.fill,
          shape: StadiumBorder(side: BorderSide(color: colors.borderFaint)),
        ),
        child: child,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(7, 2, 9, 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 13, height: 1.3)),
            Text(
              '$count',
              style: text.micro.tabular.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.mutedForeground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What a message replies to; tapping it flies to the original.
class _Quote extends StatelessWidget {
  const _Quote({required this.quoted, required this.onTap});

  final TeamMessage quoted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final tint = _tint(context, quoted.author);
    final radius = BorderRadius.circular(10);
    return Semantics(
      button: true,
      label: 'Reply to ${quoted.author.name}. Show the original.',
      child: CoilInteraction(
        onPressed: onTap,
        excludeFromSemantics: true,
        builder: (context, states, child) => DecoratedBox(
          decoration: ShapeDecoration(
            color: states.contains(WidgetState.pressed)
                ? colors.pressed
                : states.contains(WidgetState.hovered)
                ? colors.fillStrong
                : colors.fill,
            shape: RoundedSuperellipseBorder(
              borderRadius: radius,
              side: BorderSide(color: colors.borderFaint),
            ),
          ),
          child: child,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 12, 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              _Avatar(person: quoted.author, size: 18),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 1,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: quoted.author.name,
                            style: TextStyle(
                              color: tint.ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          TextSpan(
                            text: '  ${dayLabel(quoted.day)} at ${quoted.time}',
                            style: TextStyle(color: colors.mutedForeground),
                          ),
                        ],
                      ),
                      style: text.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      quoted.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.caption.copyWith(
                        color: colors.foreground.withValues(alpha: 0.82),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  LucideIcons.cornerRightUp,
                  size: 14,
                  color: colors.mutedForeground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
