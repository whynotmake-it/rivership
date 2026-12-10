import 'dart:async';
import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/shell/turns_keyboard.dart';
import 'package:turns_example/src/showcases/channel/channel_copy.dart';
import 'package:turns_example/src/showcases/channel/channel_data.dart';
import 'package:turns_example/src/showcases/channel/channel_motion.dart';
import 'package:turns_example/src/showcases/channel/channel_widgets.dart';

/// Kite, a busy team chat: three channels with thousands of messages each,
/// in one [TurnScrollView.sectioned] at a time.
///
/// #launch-day opens from a link at a message in the middle of its history,
/// and loads pages of older and newer messages as you near either edge of
/// what is loaded. Days stick to the top. Meanwhile the team keeps talking
/// at the bottom. Search finds a word anywhere in the channel and flies
/// from match to match. A search match, a reply's quote, the unread button
/// and the Latest button all load whatever lies between first, then fly.
///
/// Whatever you type first in #launch-day comes out as [teamQuestion], and
/// the whole team answers at once.
class ChannelShowcase extends StatefulWidget {
  const ChannelShowcase({super.key});

  @override
  State<ChannelShowcase> createState() => _ChannelShowcaseState();
}

class _ChannelShowcaseState extends State<ChannelShowcase> {
  /// Messages loaded around where a channel opens, each way.
  static const _initialReach = 40;

  /// Messages per page.
  static const _pageSize = 100;

  /// How near an edge of what is loaded, in pixels, the next page loads.
  static const _pageAhead = 1200.0;

  /// Wide enough, for the page, for Kite's sidebar beside the channel.
  static const _sidebarBreakpoint = 900.0;

  final _random = math.Random(3);
  var _controller = TurnScrollController(debugLabel: 'ChannelShowcase');
  final _composer = TextEditingController();
  final _composerFocus = FocusNode(debugLabel: 'ChannelShowcase.composer');

  /// The open channel's index in [TeamChannel.channels].
  var _channel = 0;

  /// Whether the open channel opened at #launch-day's link.
  var _atLink = true;

  TeamChannel get _history => TeamChannel.channels[_channel];

  /// The loaded part of the open channel's history: messages [_first] to
  /// [_end].
  late int _first;
  late int _end;

  /// What came in live, and what you sent, after each channel's history.
  final _live = <int, List<TeamMessage>>{0: [], 1: [], 2: []};

  /// Reactions you changed, by channel and message id.
  final _reactions = <(int, int), List<Reaction>>{};

  late List<TeamMessage> _messages;

  var _unreadSeen = false;
  var _pageQueued = false;
  int? _highlighted;
  Timer? _highlightTimer;

  /// Ids that just came in, so they rise in. Cleared after the frame they
  /// arrive in.
  final _fresh = <int>{};

  /// The next line of the live script, and the clock it is sent at.
  var _next = 0;
  var _minute = TeamChannel.lastMinute + 1;

  /// Who is typing in #launch-day.
  final _typing = <Teammate>{};
  Timer? _liveTimer;

  /// Messages that came into #launch-day while another channel was open.
  var _missed = 0;

  /// Whether you have asked [teamQuestion], and how much of it the
  /// composer shows until then.
  var _asked = false;
  var _ghost = 0;
  var _settingGhost = false;

  /// The team's answer to [teamQuestion], a beat at a time.
  Timer? _answerTimer;
  var _beat = 0;
  int? _firstAnswer;

  final _search = TextEditingController();
  final _searchFocus = FocusNode(debugLabel: 'ChannelShowcase.search');

  /// Whether the search field is open on a phone; on wide screens it always
  /// is.
  var _searchOpen = false;

  /// What you searched for, and the messages that have it, newest first.
  var _term = '';
  var _matches = const <int>[];

  /// Which match you are on, or -1 before the first step.
  var _matchIndex = -1;

  /// The match a flight has landed on, lit up while it is current.
  int? _current;

  /// Counts flights, so one that lands after a newer one started does not
  /// light anything up.
  var _flights = 0;

  @override
  void initState() {
    super.initState();
    final linked = _history.linked;
    _first = math.max(0, linked - _initialReach);
    _end = math.min(_history.count, linked + _initialReach);
    _messages = _window();
    _controller.visibleItems.addListener(_checkUnreadSeen);
    _composer.addListener(_onComposerChanged);
    _liveTimer = Timer(const Duration(milliseconds: 1600), _type);
    // The link's message lights up once, so you see where you landed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _highlight(linked);
    });
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    _answerTimer?.cancel();
    _highlightTimer?.cancel();
    _controller.visibleItems.removeListener(_checkUnreadSeen);
    _controller.dispose();
    _composer
      ..removeListener(_onComposerChanged)
      ..dispose();
    _composerFocus.dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  bool get _loadedToLatest => _end == _history.count;

  List<TeamMessage> _window() => [
    ..._history.messages.sublist(_first, _end),
    if (_loadedToLatest) ...?_live[_channel],
  ];

  TeamMessage? _byId(int id) {
    if (id < _history.count) return _history.messages[id];
    return _live[_channel]!.where((m) => m.id == id).firstOrNull;
  }

  /// Loads the history up to [id] (and a little past it), or to the latest
  /// message. What you read stays in place: what loads above grows upward,
  /// what loads below grows downward.
  void _load({int? id, bool toLatest = false}) {
    var first = _first;
    var end = _end;
    final count = _history.count;
    if (toLatest) end = count;
    if (id != null && id < count) {
      if (id < first) first = math.max(0, id - 20);
      if (id >= end) end = math.min(count, id + 20);
    }
    if (first == _first && end == _end) return;
    setState(() {
      _first = first;
      _end = end;
      _messages = _window();
    });
  }

  /// Loads the next page at whichever edge you are scrolling near.
  bool _onScroll(TurnScrollNotification notification) {
    if (notification.isProgrammatic || _pageQueued) return false;
    final older = notification.leadingExtent < _pageAhead && _first > 0;
    final newer = notification.trailingExtent < _pageAhead && !_loadedToLatest;
    if (!older && !newer) return false;
    _pageQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pageQueued = false;
      if (!mounted) return;
      setState(() {
        if (older) _first = math.max(0, _first - _pageSize);
        if (newer) _end = math.min(_history.count, _end + _pageSize);
        _messages = _window();
      });
    });
    return false;
  }

  /// Loads [id], flies to it, and lights it up once it looks arrived.
  Future<bool> _flyTo(
    int id, {
    double alignment = 0.12,
    bool highlight = true,
  }) async {
    _load(id: id, toLatest: id >= _history.count);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return false;
    final arrived = await _controller.scrollTo(id, alignment: alignment).ended;
    if (!arrived || !mounted) return false;
    if (highlight) _highlight(id);
    return true;
  }

  void _highlight(int id) {
    _highlightTimer?.cancel();
    setState(() => _highlighted = id);
    _highlightTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted && _highlighted == id) setState(() => _highlighted = null);
    });
  }

  // ---------------------------------------------------------------------
  // The team, live.

  /// Someone starts typing the next live line, then sends it.
  void _type() {
    if (!mounted) return;
    final (author, text) = _nextLine();
    setState(
      () => _typing
        ..clear()
        ..add(author),
    );
    _liveTimer = Timer(Duration(milliseconds: 700 + _random.nextInt(600)), () {
      if (!mounted) return;
      _post(
        author,
        text,
        // The first line after the script quotes the plan from long ago.
        quotes: _next == launchLive.length + 1 ? TeamChannel.planId : null,
      );
      _liveTimer = Timer(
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

  /// Sends [text] as [author] into [channel], #launch-day by default.
  int _post(
    Teammate author,
    String text, {
    int? quotes,
    int channel = 0,
    bool unfurl = false,
  }) {
    final history = TeamChannel.channels[channel];
    final live = _live[channel]!;
    final message = TeamMessage(
      id: history.count + live.length,
      author: author,
      day: today,
      minute: _minute,
      text: text,
      quotes: quotes,
      unfurl: unfurl,
      reactions: author != Teammate.you && _random.nextDouble() < 0.25
          ? [
              Reaction(
                kind: const [
                  ReactionKind.party,
                  ReactionKind.rocket,
                  ReactionKind.eyes,
                  ReactionKind.laugh,
                ][_random.nextInt(4)],
                count: 1 + _random.nextInt(4),
              ),
            ]
          : const [],
    );
    if (_random.nextBool()) _minute++;
    setState(() {
      live.add(message);
      _typing.remove(author);
      if (channel != _channel) {
        _missed++;
      } else if (_loadedToLatest) {
        _fresh.add(message.id);
        _messages = _window();
      }
    });
    // Only on arrival: scrolled away and back, it is simply there.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _fresh.remove(message.id),
    );
    return message.id;
  }

  /// Turns whatever is typed in #launch-day into the next characters of
  /// [teamQuestion].
  void _onComposerChanged() {
    if (_settingGhost || _asked || _channel != 0) return;
    final shown = teamQuestion.substring(0, _ghost);
    final typed = _composer.text;
    if (typed == shown) return;
    _ghost = (_ghost + typed.length - shown.length).clamp(
      0,
      teamQuestion.length,
    );
    final text = teamQuestion.substring(0, _ghost);
    _settingGhost = true;
    _composer.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _settingGhost = false;
  }

  void _send(String text) {
    var body = text.trim();
    if (body.isEmpty) return;
    dismissKeyboardOnMobile();
    final asks = !_asked && _channel == 0;
    if (asks) {
      body = teamQuestion;
      _asked = true;
      // The room goes quiet for the answer.
      _liveTimer?.cancel();
      _typing.clear();
    }
    _settingGhost = true;
    _composer.clear();
    _settingGhost = false;
    setState(() {
      _end = _history.count;
      _unreadSeen = true;
      _messages = _window();
    });
    _post(Teammate.you, body, channel: _channel);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_controller.scrollToBottom());
    });
    if (asks) {
      _beat = 0;
      _answerTimer = Timer(teamAnswer.first.after, _answer);
    }
  }

  /// The next beat of everybody answering [teamQuestion] at once. After the
  /// last, the room picks up again.
  void _answer() {
    if (!mounted) return;
    switch (teamAnswer[_beat]) {
      case StartsTyping(:final people):
        setState(() => _typing.addAll(people));
      case Answers(:final person, :final text, :final unfurl):
        final id = _post(person, text, unfurl: unfurl);
        _firstAnswer ??= id;
      case Reacts(:final kind):
        final id = _firstAnswer;
        if (id == null) break;
        final live = _live[0]!;
        final at = live.indexWhere((m) => m.id == id);
        setState(() {
          live[at] = live[at].withReaction(kind);
          if (_channel == 0 && _loadedToLatest) _messages = _window();
        });
    }
    if (++_beat < teamAnswer.length) {
      _answerTimer = Timer(teamAnswer[_beat].after, _answer);
    } else {
      _liveTimer = Timer(const Duration(seconds: 4), _type);
    }
  }

  // ---------------------------------------------------------------------
  // Channels.

  void _open(int channel) {
    if (channel == _channel) return;
    final old = _controller;
    old.visibleItems.removeListener(_checkUnreadSeen);
    _flights++;
    _search.clear();
    setState(() {
      _channel = channel;
      _atLink = false;
      if (channel == 0) _missed = 0;
      _first = math.max(0, _history.count - _initialReach * 2);
      _end = _history.count;
      _controller = TurnScrollController(
        debugLabel: 'ChannelShowcase.$channel',
      );
      _fresh.clear();
      _highlighted = null;
      _term = '';
      _matches = const [];
      _matchIndex = -1;
      _current = null;
      _messages = _window();
    });
    _controller.visibleItems.addListener(_checkUnreadSeen);
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  // ---------------------------------------------------------------------
  // Search.

  /// Every message in the open channel with [term] in it, newest first.
  List<int> _find(String term) {
    if (term.length < 2) return const [];
    final needle = term.toLowerCase();
    return [
      for (final message in [
        ..._history.messages,
        ...?_live[_channel],
      ].reversed)
        if (message.text.toLowerCase().contains(needle)) message.id,
    ];
  }

  void _onQuery(String query) {
    final term = query.trim();
    if (term == _term) return;
    _flights++;
    setState(() {
      _term = term;
      _matches = _find(term);
      _matchIndex = -1;
      _current = null;
    });
  }

  /// Flies to the next match: an older one, further up, or with [newer] a
  /// newer one, further down. The first step goes to the newest.
  Future<void> _step({bool newer = false}) async {
    if (_matches.isEmpty) return;
    final index = _matchIndex < 0
        ? 0
        : (_matchIndex + (newer ? -1 : 1)) % _matches.length;
    final id = _matches[index];
    final flight = ++_flights;
    setState(() {
      _matchIndex = index;
      _current = null;
    });
    final arrived = await _flyTo(id, alignment: 0.3, highlight: false);
    if (arrived && mounted && flight == _flights) {
      setState(() => _current = id);
    }
  }

  void _openSearch() {
    setState(() => _searchOpen = true);
    _searchFocus.requestFocus();
  }

  void _closeSearch() {
    _flights++;
    _search.clear();
    _searchFocus.unfocus();
    setState(() {
      _searchOpen = false;
      _term = '';
      _matches = const [];
      _matchIndex = -1;
      _current = null;
    });
  }

  // ---------------------------------------------------------------------
  // Unread and latest.

  /// What you have not read in #launch-day: the end of its history, and
  /// everything that came in since.
  int get _unreadCount => TeamChannel.unread + _live[0]!.length;

  Future<void> _jumpToUnread() async {
    if (await _flyTo(_history.firstUnread) && mounted) {
      setState(() => _unreadSeen = true);
    }
  }

  Future<void> _jumpToLatest() async {
    _load(toLatest: true);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await _controller.scrollToBottom();
  }

  /// Hides the unread button once the "New" line has been on screen.
  void _checkUnreadSeen() {
    if (_unreadSeen || _channel != 0) return;
    final visible = _controller.visibleItems.value;
    if (visible == null) return;
    final (first, last) = (visible.first, visible.last);
    if (first is! int || last is! int) return;
    final unread = _history.firstUnread;
    if (first <= unread && unread <= last) {
      setState(() => _unreadSeen = true);
    }
  }

  // ---------------------------------------------------------------------
  // Building.

  void _react(TeamMessage message, int index) {
    setState(() {
      final key = (_channel, message.id);
      final reactions = [...(_reactions[key] ?? message.reactions)];
      reactions[index] = reactions[index].toggled();
      _reactions[key] = [
        for (final reaction in reactions)
          if (reaction.count > 0) reaction,
      ];
    });
  }

  Widget _row(BuildContext context, int i) {
    final message = _messages[i];
    final previous = i > 0 ? _messages[i - 1] : null;
    final launch = _channel == 0;
    final linked = launch && _atLink && message.id == _history.linked;
    final unread = launch && message.id == _history.firstUnread;
    final continues =
        previous != null &&
        previous.author == message.author &&
        previous.day == message.day &&
        message.minute - previous.minute <= 5 &&
        message.quotes == null &&
        !linked &&
        !unread;
    final reactions = _reactions[(_channel, message.id)];
    final quotes = message.quotes;
    return MessageRow(
      key: ValueKey('channel.message.${message.id}'),
      message: reactions == null ? message : message.withReactions(reactions),
      continues: continues,
      quoted: quotes == null ? null : _byId(quotes),
      highlighted: _highlighted == message.id || _current == message.id,
      term: _term.length < 2 ? null : _term,
      linked: linked,
      unreadDivider: unread,
      fresh: _fresh.contains(message.id),
      onQuoteTap: () {
        if (quotes != null) unawaited(_flyTo(quotes, alignment: 0.3));
      },
      onReact: (index) => _react(message, index),
    );
  }

  @override
  Widget build(BuildContext context) => CoilTheme.override(
    transform: kiteTheme,
    child: LayoutBuilder(
      builder: (context, constraints) =>
          _buildWorkspace(context, constraints.maxWidth),
    ),
  );

  Widget _buildWorkspace(BuildContext context, double width) {
    final colors = CoilTheme.of(context).colors;
    final sidebar = width >= _sidebarBreakpoint;
    final compact = isCompact(context);
    final channel = _channelPanel(context, compact: compact);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _openSearch,
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _openSearch,
      },
      child: ColoredBox(
        color: colors.background,
        child: sidebar
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: ChannelSidebar.width,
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
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: ChannelSidebar(
                          channel: _channel,
                          unread: _missed,
                          onOpen: _open,
                          onSearch: _openSearch,
                        ),
                      ),
                    ),
                  ),
                  // The channel sits on a raised panel, inset from the
                  // page's edges, so the sidebar reads as the room around
                  // it.
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(0, 8, 8, 8),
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
                            child: channel,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : CoilSurface(offset: 1, child: channel),
      ),
    );
  }

  Widget _channelPanel(BuildContext context, {required bool compact}) {
    final copy = _history.copy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ChannelHeader(
          copy: copy,
          compact: compact,
          searchOpen: _searchOpen,
          onOpenSearch: _openSearch,
          search: _SearchField(
            controller: _search,
            focusNode: _searchFocus,
            compact: compact,
            term: _term,
            matches: _matches.length,
            index: _matchIndex,
            onChanged: _onQuery,
            onOlder: () => unawaited(_step()),
            onNewer: () => unawaited(_step(newer: true)),
            onClose: _closeSearch,
          ),
        ),
        Expanded(child: _list(context, copy)),
        _composerArea(context, copy, compact: compact),
      ],
    );
  }

  Widget _list(BuildContext context, ChannelCopy copy) {
    final colors = CoilTheme.of(context).colors;
    final launch = _channel == 0;
    return Stack(
      children: [
        NotificationListener<TurnScrollNotification>(
          onNotification: _onScroll,
          child: CoilScrollArea(
            controller: _controller,
            semanticLabel: '#${copy.name} messages',
            style: CoilScrollAreaStyle(
              fadeColor: colors.surface(1),
              fadeStartExtent: 20,
              fadeEndExtent: 28,
            ),
            child: TurnScrollView<DateTime>.sectioned(
              key: ValueKey('channel.$_channel'),
              controller: _controller,
              shiftWithBottomEdge: true,
              // New messages keep the view at the bottom, until you scroll
              // away.
              followBottom: true,
              initialItemId: launch && _atLink ? _history.linked : null,
              initialAlignment: 0.3,
              itemCount: _messages.length,
              itemId: (i) => _messages[i].id,
              sectionId: (i) => _messages[i].day,
              sectionHeaderBuilder: _day,
              // The inline header stays while its sticky copy floats,
              // keeping a gap for the label to slot back into.
              stuckSectionHeaderBuilder: _day,
              itemSpacing: 0,
              padding: const EdgeInsets.only(top: 4, bottom: 16),
              leadingSlivers: [
                if (_first == 0)
                  SliverToBoxAdapter(child: _ChannelStart(copy: copy)),
              ],
              itemBuilder: _row,
            ),
          ),
        ),
        Positioned(
          top: DayHeader.height + 16,
          left: 16,
          right: 16,
          child: Center(
            child: FloatingButton(
              key: const Key('channel.unread_pill'),
              // Search owns the top of the channel while it runs.
              shown: launch && !_unreadSeen && _term.isEmpty,
              icon: LucideIcons.arrowDown,
              label: '$_unreadCount new messages',
              semanticLabel: 'Jump to $_unreadCount new messages',
              onPressed: () => unawaited(_jumpToUnread()),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 12,
          child: Center(
            child: ListenableBuilder(
              listenable: Listenable.merge([
                _controller.isAwayFromBottom,
                _controller.isAutoScrolling,
              ]),
              builder: (context, _) => FloatingButton(
                key: const Key('channel.jump_latest'),
                shown:
                    (_controller.isAwayFromBottom.value || !_loadedToLatest) &&
                    !_controller.isAutoScrolling.value,
                icon: LucideIcons.arrowDownToLine,
                label: 'Latest',
                semanticLabel: 'Jump to the latest message',
                onPressed: () => unawaited(_jumpToLatest()),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _day(BuildContext context, DateTime day) =>
      DayHeader(label: dayLabel(day));

  Widget _composerArea(
    BuildContext context,
    ChannelCopy copy, {
    required bool compact,
  }) {
    final typing = _channel == 0 ? _typing.toList() : const <Teammate>[];
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 10 : 16,
        0,
        compact ? 10 : 16,
        6 + keyboardInsetOf(context),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                ChannelComposer(
                  key: const Key('channel.composer'),
                  controller: _composer,
                  focusNode: _composerFocus,
                  placeholder: 'Message #${copy.name}',
                  onSend: _send,
                ),
                SizedBox(
                  height: 26,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TypingLine(people: typing),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The channel's name and topic, who is in it, and search: beside them on
/// a wide screen, behind a button on a phone.
class _ChannelHeader extends StatelessWidget {
  const _ChannelHeader({
    required this.copy,
    required this.compact,
    required this.searchOpen,
    required this.onOpenSearch,
    required this.search,
  });

  final ChannelCopy copy;
  final bool compact;
  final bool searchOpen;
  final VoidCallback onOpenSearch;
  final Widget search;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final Widget content;
    if (compact && searchOpen) {
      content = search;
    } else {
      content = Row(
        children: [
          Semantics(
            header: true,
            child: Text.rich(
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
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              compact ? copy.topic : '${copy.topic} · search to jump',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.muted.caption,
            ),
          ),
          if (compact)
            CoilTooltip(
              message: const Text('Search messages'),
              child: CoilButton.icon(
                key: const Key('channel.search_open'),
                size: CoilSize.compact,
                variant: CoilButtonVariant.ghost,
                semanticLabel: 'Search messages',
                icon: const Icon(LucideIcons.search),
                onPressed: onOpenSearch,
              ),
            )
          else ...[
            const SizedBox(width: 12),
            const _People(),
            const SizedBox(width: 8),
            SizedBox(width: 300, child: search),
          ],
        ],
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.borderFaint)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: EdgeInsets.fromLTRB(compact ? 14 : 20, 8, 10, 8),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: content,
          ),
        ),
      ),
    );
  }
}

/// Who is in the channel: four faces and the count.
class _People extends StatelessWidget {
  const _People();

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
    return CoilButton(
      size: CoilSize.compact,
      variant: CoilButtonVariant.ghost,
      semanticLabel: '6 members',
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
                      side: BorderSide(color: colors.surface(1), width: 2),
                    ),
                  ),
                  child: Avatar(person: person, size: 22),
                ),
              ),
          ],
        ),
      ),
      child: Text('6', style: text.caption.tabular),
    );
  }
}

class _OlderIntent extends Intent {
  const _OlderIntent();
}

class _NewerIntent extends Intent {
  const _NewerIntent();
}

class _CloseIntent extends Intent {
  const _CloseIntent();
}

/// The search field: the word, how many messages have it and which one you
/// are on, and buttons to step to an older match, further up the channel,
/// or a newer one, further down.
///
/// Enter or the up arrow steps to an older match, Shift+Enter or the down
/// arrow to a newer one, and Escape closes the search.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.compact,
    required this.term,
    required this.matches,
    required this.index,
    required this.onChanged,
    required this.onOlder,
    required this.onNewer,
    required this.onClose,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool compact;
  final String term;
  final int matches;
  final int index;
  final ValueChanged<String> onChanged;
  final VoidCallback onOlder;
  final VoidCallback onNewer;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final searching = term.length >= 2;
    final count = !searching
        ? null
        : matches == 0
        ? 'No matches'
        : index < 0
        ? '$matches found'
        : '${index + 1} of $matches';
    Widget step(String label, IconData icon, VoidCallback onPressed) =>
        CoilTooltip(
          message: Text(label),
          child: CoilButton.icon(
            key: Key('channel.search_${label.split(' ').first.toLowerCase()}'),
            variant: CoilButtonVariant.ghost,
            size: CoilSize.compact,
            semanticLabel: label,
            icon: Icon(icon),
            onPressed: matches == 0 ? null : onPressed,
          ),
        );
    final field = Actions(
      actions: {
        _OlderIntent: CallbackAction<_OlderIntent>(onInvoke: (_) => onOlder()),
        _NewerIntent: CallbackAction<_NewerIntent>(onInvoke: (_) => onNewer()),
        _CloseIntent: CallbackAction<_CloseIntent>(onInvoke: (_) => onClose()),
      },
      child: CoilInput(
        key: const Key('channel.search'),
        controller: controller,
        focusNode: focusNode,
        size: CoilSize.compact,
        placeholder: Text(
          compact ? 'Search (try "leak")' : 'Search messages (try "leak")',
        ),
        leading: const Icon(LucideIcons.search),
        textInputAction: TextInputAction.search,
        autocorrect: false,
        onChanged: onChanged,
        onSubmitted: (_) => onOlder(),
        // Keeps the field focused, so Enter steps again.
        onEditingComplete: () {},
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter, shift: true):
              _NewerIntent(),
          // The arrows point where the match is: older ones are above.
          SingleActivator(LogicalKeyboardKey.arrowUp): _OlderIntent(),
          SingleActivator(LogicalKeyboardKey.arrowDown): _NewerIntent(),
          SingleActivator(LogicalKeyboardKey.escape): _CloseIntent(),
        },
        trailing: count == null
            ? null
            : Text(
                count,
                key: const Key('channel.search_count'),
                style: text.muted.caption.tabular,
              ),
      ),
    );
    return Row(
      children: [
        Expanded(child: field),
        if (searching && matches > 0) ...[
          const SizedBox(width: 4),
          step('Older match', LucideIcons.chevronUp, onOlder),
          step('Newer match', LucideIcons.chevronDown, onNewer),
        ],
        if (compact)
          CoilTooltip(
            message: const Text('Close search'),
            child: CoilButton.icon(
              key: const Key('channel.search_close'),
              variant: CoilButtonVariant.ghost,
              size: CoilSize.compact,
              semanticLabel: 'Close search',
              icon: const Icon(LucideIcons.x),
              onPressed: onClose,
            ),
          ),
      ],
    );
  }
}

/// Above the very first message, once it has loaded.
class _ChannelStart extends StatelessWidget {
  const _ChannelStart({required this.copy});

  final ChannelCopy copy;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            decoration: ShapeDecoration(
              color: colors.fill,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: colors.borderFaint),
              ),
            ),
            child: SizedBox.square(
              dimension: 44,
              child: Icon(LucideIcons.hash, size: 22, color: colors.foreground),
            ),
          ),
          const SizedBox(height: 12),
          Text('The start of #${copy.name}', style: text.title),
          const SizedBox(height: 4),
          Text(copy.topic, style: text.muted.body),
        ],
      ),
    );
  }
}
