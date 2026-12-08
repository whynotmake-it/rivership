import 'dart:async';
import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/shell/turns_keyboard.dart';
import 'package:turns_example/src/showcases/channel/channel_data.dart';
import 'package:turns_example/src/showcases/channel/channel_widgets.dart';

/// #night-shift: five months of an observatory's night crew, 5,000
/// messages, in one [TurnScrollView.sectioned].
///
/// It opens from a link at a message in the middle of the history, and
/// loads pages of older and newer messages as you near either edge of what
/// is loaded. Days stick to the top. Search finds a word anywhere in the
/// five months and flies from match to match. A search match, a reply's
/// quote, the unread pill and the jump-to-latest pill all load whatever lies
/// between first, then fly.
class ChannelShowcase extends StatefulWidget {
  const ChannelShowcase({super.key});

  @override
  State<ChannelShowcase> createState() => _ChannelShowcaseState();
}

class _ChannelShowcaseState extends State<ChannelShowcase> {
  static final _history = ChannelHistory.instance;

  /// Messages loaded around the link when the channel opens, each way.
  static const _initialReach = 40;

  /// Messages per page.
  static const _pageSize = 100;

  /// How near an edge of what is loaded, in pixels, the next page loads.
  static const _pageAhead = 1200.0;

  final _controller = TurnScrollController(debugLabel: 'ChannelShowcase');
  final _composer = TextEditingController();

  /// The loaded part of the history: messages [_first] to [_end].
  late int _first;
  late int _end;

  /// What you sent, after the history.
  final _sent = <ChannelMessage>[];

  /// Reactions you changed, by message id.
  final _reactions = <int, List<Reaction>>{};

  late List<ChannelMessage> _messages;

  var _unreadSeen = false;
  var _pageQueued = false;
  int? _highlighted;
  Timer? _highlightTimer;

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
    _end = math.min(ChannelHistory.count, linked + _initialReach);
    _messages = _window();
    _controller.visibleItems.addListener(_checkUnreadSeen);
    // The link's message lights up once, so you see where you landed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _highlight(linked);
    });
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _controller.visibleItems.removeListener(_checkUnreadSeen);
    _controller.dispose();
    _composer.dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  bool get _loadedToLatest => _end == ChannelHistory.count;

  List<ChannelMessage> _window() => [
    ..._history.messages.sublist(_first, _end),
    if (_loadedToLatest) ..._sent,
  ];

  ChannelMessage? _byId(int id) => id < ChannelHistory.count
      ? _history.messages[id]
      : _sent.where((m) => m.id == id).firstOrNull;

  /// Loads the history up to [id] (and a little past it), or to the latest
  /// message. What you read stays in place: what loads above grows upward,
  /// what loads below grows downward.
  void _load({int? id, bool toLatest = false}) {
    var first = _first;
    var end = _end;
    if (toLatest) end = ChannelHistory.count;
    if (id != null && id < ChannelHistory.count) {
      if (id < first) first = math.max(0, id - 20);
      if (id >= end) end = math.min(ChannelHistory.count, id + 20);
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
        if (newer) _end = math.min(ChannelHistory.count, _end + _pageSize);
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
    _load(id: id);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return false;
    final arrived = await _controller.scrollTo(id, alignment: alignment).ended;
    if (!arrived || !mounted) return false;
    if (highlight) _highlight(id);
    return true;
  }

  /// Every message with [term] in it, across the whole history, newest
  /// first.
  List<int> _find(String term) {
    if (term.length < 2) return const [];
    final needle = term.toLowerCase();
    return [
      for (final message in [..._history.messages, ..._sent].reversed)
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

  /// Flies to the next match: an older one, or with [newer] a newer one.
  /// The first step goes to the newest.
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

  void _highlight(int id) {
    _highlightTimer?.cancel();
    setState(() => _highlighted = id);
    _highlightTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted && _highlighted == id) setState(() => _highlighted = null);
    });
  }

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

  /// Hides the unread pill once the "New" line has been on screen.
  void _checkUnreadSeen() {
    if (_unreadSeen) return;
    final visible = _controller.visibleItems.value;
    if (visible == null) return;
    final (first, last) = (visible.first, visible.last);
    if (first is! int || last is! int) return;
    final unread = _history.firstUnread;
    if (first <= unread && unread <= last) {
      setState(() => _unreadSeen = true);
    }
  }

  void _send(String text) {
    final body = text.trim();
    if (body.isEmpty) return;
    dismissKeyboardOnMobile();
    final last = _history.messages.last;
    final now = DateTime.now();
    final message = ChannelMessage(
      id: ChannelHistory.count + _sent.length,
      author: Person.you,
      day: last.day,
      dayLabel: last.dayLabel,
      minute: math.max(last.minute + 1, now.hour * 60 + now.minute),
      text: body,
    );
    _composer.clear();
    setState(() {
      _sent.add(message);
      _end = ChannelHistory.count;
      _unreadSeen = true;
      _messages = _window();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_controller.scrollToBottom());
    });
  }

  void _react(ChannelMessage message, int index) {
    setState(() {
      final reactions = [...(_reactions[message.id] ?? message.reactions)];
      reactions[index] = reactions[index].toggled();
      _reactions[message.id] = [
        for (final reaction in reactions)
          if (reaction.count > 0) reaction,
      ];
    });
  }

  Widget _row(BuildContext context, int i) {
    final message = _messages[i];
    final previous = i > 0 ? _messages[i - 1] : null;
    final continues =
        previous != null &&
        previous.author == message.author &&
        previous.day == message.day &&
        message.minute - previous.minute <= 6 &&
        message.quotes == null &&
        message.id != _history.firstUnread &&
        message.id != _history.linked;
    final reactions = _reactions[message.id];
    final shown = reactions == null
        ? message
        : ChannelMessage(
            id: message.id,
            author: message.author,
            day: message.day,
            minute: message.minute,
            text: message.text,
            dayLabel: message.dayLabel,
            quotes: message.quotes,
            attachment: message.attachment,
            reactions: reactions,
          );
    final quotes = message.quotes;
    return MessageRow(
      key: ValueKey('channel.message.${message.id}'),
      message: shown,
      continues: continues,
      quoted: quotes == null ? null : _byId(quotes),
      highlighted: _highlighted == message.id || _current == message.id,
      term: _term.length < 2 ? null : _term,
      linked: message.id == _history.linked,
      unreadDivider: message.id == _history.firstUnread,
      onQuoteTap: () {
        if (quotes != null) unawaited(_flyTo(quotes));
      },
      onReact: (index) => _react(message, index),
    );
  }

  @override
  Widget build(BuildContext context) => CoilTheme.override(
    transform: (theme) => theme.copyWith(
      colors: CoilColors.fromSeed(
        brightness: theme.colors.brightness,
        selection: CoilSelection.brand,
        brand: const Color(0xFF0E7490),
        neutralHue: 225,
        neutralChroma: 0.012,
      ),
    ),
    child: Builder(builder: _buildChannel),
  );

  Widget _buildChannel(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final keyboard = keyboardInsetOf(context);
    final compact = MediaQuery.sizeOf(context).width < 600;
    const unreadCount = ChannelHistory.unread;
    return ColoredBox(
      color: colors.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ChannelHeader(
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
          Expanded(
            child: Stack(
              children: [
                NotificationListener<TurnScrollNotification>(
                  onNotification: _onScroll,
                  child: CoilScrollArea(
                    controller: _controller,
                    edgeFades: CoilEdgeFades.none,
                    semanticLabel: '#night-shift messages',
                    child: TurnScrollView<DateTime>.sectioned(
                      controller: _controller,
                      shiftWithBottomEdge: true,
                      initialItemId: _history.linked,
                      initialAlignment: 0.3,
                      itemCount: _messages.length,
                      itemId: (i) => _messages[i].id,
                      sectionId: (i) => _messages[i].day,
                      sectionHeaderBuilder: (context, day) =>
                          DayHeader(label: _history.dayLabel(day)),
                      // The inline header stays while its sticky copy
                      // floats, keeping a gap for the pill to slot back
                      // into.
                      stuckSectionHeaderBuilder: (context, day) =>
                          DayHeader(label: _history.dayLabel(day)),
                      itemSpacing: 0,
                      padding: const EdgeInsets.only(top: 4, bottom: 20),
                      leadingSlivers: [
                        if (_first == 0)
                          const SliverToBoxAdapter(child: _ChannelStart()),
                      ],
                      itemBuilder: _row,
                    ),
                  ),
                ),
                Positioned(
                  top: DayHeader.height + 32,
                  left: 16,
                  right: 16,
                  child: Center(
                    child: PillPresence(
                      // Search owns the top of the channel while it runs.
                      shown: !_unreadSeen && _term.isEmpty,
                      from: -10,
                      child: FloatingPill(
                        key: const Key('channel.unread_pill'),
                        icon: LucideIcons.arrowDown,
                        label: '$unreadCount new messages',
                        semanticLabel: 'Jump to $unreadCount new messages',
                        onPressed: () => unawaited(_jumpToUnread()),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: compact ? 12 : 20,
                  bottom: 14,
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      _controller.isAwayFromBottom,
                      _controller.isAutoScrolling,
                    ]),
                    builder: (context, _) => PillPresence(
                      shown:
                          (_controller.isAwayFromBottom.value ||
                              !_loadedToLatest) &&
                          !_controller.isAutoScrolling.value,
                      child: FloatingPill(
                        key: const Key('channel.jump_latest'),
                        icon: LucideIcons.arrowDownToLine,
                        label: 'Latest',
                        semanticLabel: 'Jump to the latest message',
                        onPressed: () => unawaited(_jumpToLatest()),
                      ),
                    ),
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
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  compact ? 10 : 20,
                  10,
                  compact ? 10 : 20,
                  10 + keyboard,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: CoilInputMessage(
                      key: const Key('channel.composer'),
                      controller: _composer,
                      placeholder: const Text('Message #night-shift'),
                      onSend: _send,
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
}

/// The channel's name and where it is, and search: beside it on a wide
/// screen, behind a button on a phone.
class _ChannelHeader extends StatelessWidget {
  const _ChannelHeader({
    required this.compact,
    required this.searchOpen,
    required this.onOpenSearch,
    required this.search,
  });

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
          DecoratedBox(
            decoration: ShapeDecoration(
              color: colors.brandFill.fill,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: SizedBox.square(
              dimension: 34,
              child: Icon(
                LucideIcons.telescope,
                size: 18,
                color: colors.brandFill.on,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    '#night-shift',
                    style: text.body.copyWith(fontWeight: text.emphasis),
                  ),
                ),
                Text(
                  compact
                      ? 'Cerro Alto Observatory · 5,000 messages'
                      : 'Cerro Alto Observatory · 5,000 messages · '
                            'search to jump',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.muted.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (compact)
            CoilTooltip(
              message: const Text('Search messages'),
              child: CoilButton.icon(
                key: const Key('channel.search_open'),
                variant: CoilButtonVariant.ghost,
                semanticLabel: 'Search messages',
                icon: const Icon(LucideIcons.search),
                onPressed: onOpenSearch,
              ),
            )
          else
            SizedBox(width: 340, child: search),
        ],
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          compact ? 12 : 20,
          10,
          compact ? 12 : 20,
          10,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: content,
          ),
        ),
      ),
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
/// are on, and buttons to step to an older or a newer one.
///
/// Enter or the down arrow steps to an older match, Shift+Enter or the up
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
          compact ? 'Search (try "moon")' : 'Search messages (try "moon")',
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
          SingleActivator(LogicalKeyboardKey.arrowDown): _OlderIntent(),
          SingleActivator(LogicalKeyboardKey.arrowUp): _NewerIntent(),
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
          step('Newer match', LucideIcons.chevronUp, onNewer),
          step('Older match', LucideIcons.chevronDown, onOlder),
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
  const _ChannelStart();

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.telescope, size: 28, color: colors.brandInk),
          const SizedBox(height: 10),
          Text('The start of #night-shift', style: text.title),
          const SizedBox(height: 4),
          Text(
            'Where the night crew hands over the sky: weather, the queue, '
            'the instrument and the coffee.',
            style: text.muted.body,
          ),
        ],
      ),
    );
  }
}
