import 'dart:async';
import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:motor_widgets/motor_widgets.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/course/chapter_page.dart';
import 'package:turns_example/src/course/chat.dart';
import 'package:turns_example/src/course/compare.dart';
import 'package:turns_example/src/course/settings_panel.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// Chapter 2: the same chat in a `ListView(reverse: true)` and a
/// `TurnScrollView`. Photos in the messages above and below the one you
/// read finish loading and grow, and each pane draws how far that moved
/// the message you were reading.
class HoldPlaceChapter extends StatefulWidget {
  const HoldPlaceChapter({super.key});

  @override
  State<HoldPlaceChapter> createState() => _HoldPlaceChapterState();
}

/// A weekend hike, told in messages; the ones with a [_Photo] carry a
/// photo that is still loading when the chapter opens.
const _chat = <(String, bool, _Photo?)>[
  ('Everyone made it down the mountain?', false, null),
  ('Barely. My knees are done', true, null),
  ('Sharing photos now', false, null),
  ('The ridge at sunrise', false, _Photo('ridge.jpg', 18, 0)),
  ('Who took the one with the goat?', true, null),
  ('Me! He followed us for an hour', false, _Photo('goat.jpg', 95, 1)),
  ('Best hiking buddy so far', true, null),
  ('Next year: the north route?', false, null),
  ('Only if we start before six', true, null),
  ('The lake was freezing', false, _Photo('lake.jpg', 195, 2)),
  ('You still jumped in though', true, null),
  ('Summit selfie', false, _Photo('summit.jpg', 260, 3)),
  ('We look so tired', true, null),
  ('Dinner at the hut', false, _Photo('hut.jpg', 28, 4)),
  ('That soup was perfect', true, null),
  ('Night sky from the tent', false, _Photo('stars.jpg', 235, 5)),
  ('I fell asleep at nine', true, null),
];

/// The message you start out reading: "Next year: the north route?".
const _startReading = 8;

/// What a photo shows once loaded: its name, its hue, and the shapes in
/// it, so no two look alike.
@immutable
class _Photo {
  const _Photo(this.name, this.hue, this.seed);

  final String name;
  final double hue;
  final int seed;
}

class _HoldPlaceChapterState extends State<HoldPlaceChapter> {
  var _loaded = false;
  var _busy = false;

  /// Where on screen turns holds what you read: `holdReadingAt`.
  var _readingAt = 0.5;

  final _probes = [ReadingProbe(), ReadingProbe()];
  final _moves = <ReadingMove?>[null, null];
  var _chats = [GlobalKey<_PhotoChatState>(), GlobalKey<_PhotoChatState>()];

  /// The message you are reading in each pane: the one it opened on, until
  /// you scroll it; then the one in the middle of the screen, which is what
  /// turns holds, or the newest one while the pane rests at the bottom.
  final _reading = <int>[_startReading, _startReading];

  late final List<ChatLine> _messages = [
    for (final (i, (text, mine, _)) in _chat.indexed)
      ChatLine(id: i + 1, text: text, mine: mine, day: 1),
  ];

  Future<void> _loadPhotos() async {
    if (_busy || _loaded) return;
    _busy = true;
    for (final (i, chat) in _chats.indexed) {
      if (chat.currentState?.atBottom ?? false) {
        _reading[i] = _messages.last.id;
      }
    }
    final moves = await measureReadingMoves(
      reading: _reading,
      _probes,
      untilSettled: true,
      () => setState(() => _loaded = true),
    );
    _busy = false;
    if (!mounted) return;
    setState(() {
      for (var i = 0; i < moves.length; i++) {
        _moves[i] = moves[i];
      }
    });
  }

  /// Moves the reading line. turns lets go of the message it held and holds
  /// the one at the new line, and each pane outlines that one.
  void _setReadingAt(double value) {
    setState(() {
      _readingAt = value;
      _moves.fillRange(0, _moves.length, null);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _busy) return;
      setState(() {
        for (final (i, chat) in _chats.indexed) {
          final reading = chat.currentState?.readingCandidate(_messages);
          if (reading != null) _reading[i] = reading;
        }
      });
    });
  }

  void _onUserScroll(int pane) {
    final reading = _chats[pane].currentState?.readingCandidate(_messages);
    setState(() {
      _moves[pane] = null;
      if (reading != null) _reading[pane] = reading;
    });
  }

  void _reset() => setState(() {
    _loaded = false;
    _moves.fillRange(0, _moves.length, null);
    _reading.fillRange(0, _reading.length, _startReading);
    _chats = [GlobalKey<_PhotoChatState>(), GlobalKey<_PhotoChatState>()];
    for (final probe in _probes) {
      probe.clear();
    }
  });

  @override
  Widget build(BuildContext context) {
    return ChapterPage(
      routeName: turnsHoldRouteName,
      actions: [
        CoilButton(
          key: const Key('chapter.hold.photos'),
          size: CoilSize.compact,
          leading: const Icon(LucideIcons.image, size: 14),
          onPressed: _loaded ? null : () => unawaited(_loadPhotos()),
          child: Text(_loaded ? 'Photos loaded' : 'Photos finish loading'),
        ),
        CoilButton(
          key: const Key('chapter.hold.reset'),
          variant: CoilButtonVariant.ghost,
          size: CoilSize.compact,
          leading: const Icon(LucideIcons.rotateCcw, size: 14),
          onPressed: _reset,
          child: const Text('Reset'),
        ),
        SizedBox(
          width: 240,
          child: SettingSlider(
            key: const Key('chapter.hold.line'),
            label: 'holdReadingAt',
            marker: _lineColor(context),
            value: _readingAt,
            min: 0,
            max: 1,
            divisions: 10,
            format: (v) => v.toStringAsFixed(1),
            onChanged: _setReadingAt,
          ),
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
              onUserScroll: () => _onUserScroll(i),
              child: _PhotoChat(
                key: _chats[i],
                kind: kind,
                probe: _probes[i],
                messages: _messages,
                loaded: _loaded,
                reading: _reading[i],
                readingAt: _readingAt,
              ),
            ),
        ],
      ),
      why: const ChapterWhy(
        text:
            'With reverse: true, ListView measures from the newest message '
            'and pushes your spot upward whenever anything below it grows.\n\n'
            'TurnScrollView holds the message at the reading line, the middle '
            'of the screen by default (holdReadingAt: 0.5): photos above it '
            'grow upward and photos below it grow downward. Move the line to '
            'where your readers read. At the very bottom, it holds the newest '
            'message instead and lets photos above grow upward.',
      ),
      code: ValueNotifier(_codeFor(_readingAt)),
    );
  }
}

/// The color of the reading line, on the stage and on its slider.
Color _lineColor(BuildContext context) => CoilTheme.of(context).colors.brandInk;

String _codeFor(double readingAt) =>
    '''
// A photo finishes loading, and its message grows:
setState(() => photos[id] = image);

// Measures from the last message: anything that grows below
// the message you read pushes it up.
ListView.builder(reverse: true, ...);

TurnScrollView<int>(
  itemCount: messages.length,
  itemId: (i) => messages[i].id,
  // At rest, the message at this line (0 top, 1 bottom) stays
  // put while the messages around it change size. null holds
  // nothing.
  holdReadingAt: ${readingAt.toStringAsFixed(1)},
  itemBuilder: (context, i) => Bubble(messages[i]),
);''';

enum _ListKind {
  reversed('ListView', 'reverse: true'),
  turns('TurnScrollView', null);

  const _ListKind(this.title, this.detail);

  final String title;
  final String? detail;
}

/// One pane's chat, opened at the latest message and scrolled back up to
/// the one you are reading, so photos load both above and below it.
class _PhotoChat extends StatefulWidget {
  const _PhotoChat({
    required this.kind,
    required this.probe,
    required this.messages,
    required this.loaded,
    required this.reading,
    required this.readingAt,
    super.key,
  });

  final _ListKind kind;
  final ReadingProbe probe;
  final List<ChatLine> messages;
  final bool loaded;
  final int reading;

  /// Where on screen the message you read is: `holdReadingAt`.
  final double readingAt;

  @override
  State<_PhotoChat> createState() => _PhotoChatState();
}

class _PhotoChatState extends State<_PhotoChat> {
  static const _alignment = 0.4;
  static const _cacheExtent = 1500.0;

  final _controller = TurnScrollController();
  final _scroll = ScrollController();

  /// Whether the list rests at its newest message.
  bool get atBottom => switch (widget.kind) {
    _ListKind.reversed => _scroll.hasClients && _scroll.position.pixels <= 1,
    _ListKind.turns =>
      _controller.hasClients &&
          _controller.position.maxScrollExtent - _controller.position.pixels <=
              1,
  };

  /// The message you read now: the newest one at the bottom, otherwise the
  /// one turns holds: of those whose top is on screen, the one across the
  /// reading line, or else the nearest to it.
  int? readingCandidate(List<ChatLine> messages) {
    if (atBottom) return messages.last.id;
    final padding = _padding;
    final clearance = padding.top;
    final bottom = widget.probe.height - padding.bottom;
    final middle = clearance + (bottom - clearance) * widget.readingAt;
    int? reading;
    var readingDistance = double.infinity;
    for (final line in messages) {
      final rect = widget.probe.rectOf(line.id);
      if (rect == null || rect.top < clearance - 0.5 || rect.top >= bottom) {
        continue;
      }
      final distance = rect.top > middle
          ? rect.top - middle
          : rect.bottom > middle
          ? 0.0
          : middle - rect.bottom;
      if (distance < readingDistance) {
        reading = line.id;
        readingDistance = distance;
      }
    }
    return reading;
  }

  EdgeInsets get _padding => PaneScale.compactOf(context)
      ? const EdgeInsets.fromLTRB(6, 10, 6, 10)
      : const EdgeInsets.fromLTRB(10, 12, 10, 12);

  @override
  void initState() {
    super.initState();
    // Both open at the latest message, like any chat, and then you scroll
    // back up to the message you are reading.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.kind == _ListKind.turns) {
        unawaited(
          _controller.scrollTo(
            _startReading,
            alignment: _alignment,
            animate: false,
          ),
        );
        return;
      }
      final context = widget.probe.keyFor(_startReading).currentContext;
      if (context == null) return;
      // In a reversed list, alignment runs from the bottom.
      unawaited(Scrollable.ensureVisible(context, alignment: 1 - _alignment));
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Widget _message(BuildContext context, ChatLine line) {
    final photo = _chat[line.id - 1].$3;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: KeyedSubtree(
        key: widget.probe.keyFor(line.id),
        child: ChatBubble(
          line: line,
          reading: line.id == widget.reading,
          child: photo == null
              ? null
              : _PhotoView(photo: photo, loaded: widget.loaded),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    final padding = _padding;
    final list = switch (widget.kind) {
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
        controller: _controller,
        holdReadingAt: widget.readingAt,
        itemSpacing: 0,
        padding: padding,
        scrollCacheExtent: const ScrollCacheExtent.pixels(_cacheExtent),
        itemBuilder: (context, i) => _message(context, messages[i]),
      ),
    };
    return Stack(
      fit: StackFit.passthrough,
      children: [
        KeyedSubtree(key: widget.probe.viewportKey, child: list),
        IgnorePointer(
          child: CustomPaint(
            painter: _ReadingLinePainter(
              readingAt: widget.readingAt,
              top: padding.top,
              bottom: padding.bottom,
              color: _lineColor(context),
            ),
          ),
        ),
      ],
    );
  }
}

/// A photo: a one-line "loading" strip until [loaded], then the picture,
/// which cross-fades in while the message grows to fit it, so you can watch
/// each list make room.
class _PhotoView extends StatelessWidget {
  const _PhotoView({required this.photo, required this.loaded});

  final _Photo photo;
  final bool loaded;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    final compact = PaneScale.compactOf(context);
    final radius = BorderRadius.circular(compact ? 6 : 10);
    return MotionSizeSwitcher(
      motion: changeMotionOf(context),
      exitMotion: CoilTheme.motionOf(context).fadeExit,
      alignment: AlignmentDirectional.topStart,
      immediateResize: true,
      transitionBuilder: CoilBlurFade.transition(scale: 1),
      child: KeyedSubtree(
        key: ValueKey(loaded),
        child: loaded
            ? _picture(text, compact, radius)
            : _loading(text, colors, compact, radius),
      ),
    );
  }

  Widget _loading(
    CoilTextTheme text,
    CoilColors colors,
    bool compact,
    BorderRadius radius,
  ) => ClipRSuperellipse(
    borderRadius: radius,
    child: ColoredBox(
      color: colors.foreground.withValues(alpha: 0.06),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.image,
              size: compact ? 11 : 13,
              color: colors.mutedForeground,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                compact ? 'Loading…' : '${photo.name} · loading…',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.muted.micro,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _picture(CoilTextTheme text, bool compact, BorderRadius radius) {
    // Every photo its own height, so the growth differs message to message.
    final height = (compact ? 70.0 : 120.0) + (photo.seed % 3) * 22;
    return ClipRSuperellipse(
      borderRadius: radius,
      child: SizedBox(
        width: compact ? 120 : 220,
        height: height,
        child: CustomPaint(
          painter: _PhotoPainter(photo),
          child: Align(
            alignment: AlignmentDirectional.bottomStart,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                photo.name,
                style: text.micro.copyWith(
                  color: const Color(0xFFFFFFFF),
                  shadows: const [
                    Shadow(color: Color(0x80000000), blurRadius: 4),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws a small landscape from a photo's hue and seed: a sky, a sun or
/// stars, and two ranges of hills.
class _PhotoPainter extends CustomPainter {
  const _PhotoPainter(this.photo);

  final _Photo photo;

  @override
  void paint(Canvas canvas, Size size) {
    final hue = photo.hue;
    final night = photo.name == 'stars.jpg';
    final sky = Offset.zero & size;
    canvas.drawRect(
      sky,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            HSLColor.fromAHSL(1, hue, 0.6, night ? 0.12 : 0.55).toColor(),
            HSLColor.fromAHSL(
              1,
              (hue + 40) % 360,
              0.7,
              night ? 0.25 : 0.82,
            ).toColor(),
          ],
        ).createShader(sky),
    );
    final random = math.Random(photo.seed);
    if (night) {
      final star = Paint()..color = const Color(0xCCFFFFFF);
      for (var i = 0; i < 40; i++) {
        canvas.drawCircle(
          Offset(
            random.nextDouble() * size.width,
            random.nextDouble() * size.height * 0.6,
          ),
          random.nextDouble() * 1.2 + 0.3,
          star,
        );
      }
    } else {
      canvas.drawCircle(
        Offset(
          size.width * (0.2 + random.nextDouble() * 0.6),
          size.height * (0.2 + random.nextDouble() * 0.2),
        ),
        size.height * 0.12,
        Paint()..color = const Color(0xE6FFF4D6),
      );
    }
    for (final (layer, lightness) in [(0, 0.42), (1, 0.28)]) {
      final base = size.height * (0.6 + layer * 0.15);
      final path = Path()
        ..moveTo(0, size.height)
        ..lineTo(0, base);
      var x = 0.0;
      while (x < size.width) {
        final step = size.width * (0.15 + random.nextDouble() * 0.2);
        final peak = base - size.height * (0.1 + random.nextDouble() * 0.25);
        path
          ..lineTo(x + step / 2, peak)
          ..lineTo(x + step, base);
        x += step;
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..color = HSLColor.fromAHSL(
            1,
            (hue + 180 + layer * 20) % 360,
            0.3,
            night ? lightness * 0.4 : lightness,
          ).toColor(),
      );
    }
  }

  @override
  bool shouldRepaint(_PhotoPainter old) => old.photo != photo;
}

/// Draws the reading line across a pane: where `holdReadingAt` puts it in
/// the space between the list's top and bottom padding.
class _ReadingLinePainter extends CustomPainter {
  const _ReadingLinePainter({
    required this.readingAt,
    required this.top,
    required this.bottom,
    required this.color,
  });

  final double readingAt;
  final double top;
  final double bottom;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final usable = size.height - top - bottom;
    if (usable <= 0) return;
    final y = top + usable * readingAt;
    canvas.drawPath(
      Path()
        ..moveTo(0, y - 5)
        ..lineTo(7, y)
        ..lineTo(0, y + 5)
        ..close(),
      Paint()..color = color,
    );
    final dash = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    for (var x = 10.0; x < size.width; x += 8) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + 4, size.width), y),
        dash,
      );
    }
  }

  @override
  bool shouldRepaint(_ReadingLinePainter old) =>
      old.readingAt != readingAt ||
      old.top != top ||
      old.bottom != bottom ||
      old.color != color;
}
