import 'dart:async';
import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:turns/turns.dart';
import 'package:turns_example/src/concepts/concept_page.dart';
import 'package:turns_example/src/shell/turns_playground.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// Streams a reply through a [MarkdownSession] and draws each segment: the
/// stable ones, parsed once and reused by identity, and the pending tail,
/// parsed again on every token after [completeMarkdown] repairs it.
class StreamingConcept extends StatefulWidget {
  const StreamingConcept({super.key});

  @override
  State<StreamingConcept> createState() => _StreamingConceptState();
}

const _reply = '''
## Rollout notes

We ship **Thursday at 10:00**, behind the `pagination_v2` flag. Read the [runbook](https://example.com/runbook) first, and **ping `#release`** if _anything_ looks off.

- **Caches**: warm them with `make warm` the _night before_.
- **Rate limits**: partners retry hard, so check the [limits page](https://example.com/limits).
- **Rollback**: one command, `flags off pagination_v2`, and _no deploy_.

The **new** dashboard lives at [status](https://example.com/status). Thanks for the _careful_ reviews, and **good luck**!
''';

/// Characters per second while playing.
enum _Speed {
  crawl('Crawl', 6),
  slow('Slow', 20),
  normal('Normal', 60);

  const _Speed(this.label, this.charsPerSecond);

  final String label;
  final int charsPerSecond;
}

class _StreamingConceptState extends State<StreamingConcept> {
  var _session = MarkdownSession();
  late MarkdownDocument _doc = _session.update('');
  var _cursor = 0;
  var _playing = false;
  var _speed = _Speed.slow;
  Timer? _timer;
  var _carry = 0.0;

  /// Rendered frozen segments by id: each is built once and reused.
  final _cache = <int, Widget>{};

  final _scroll = ScrollController();
  final _code = ValueNotifier(
    '// On every token:\n'
    'final doc = session.update(reply, streaming: true);\n'
    '\n'
    '// doc.stable: parsed once, same instances every update.\n'
    'for (final block in doc.stable) cache[block.id] ??= render(block);\n'
    '\n'
    '// doc.pending: the only part parsed again, after completeMarkdown\n'
    '// closes half-written **bold**, `code` and [links](.',
  );

  @override
  void initState() {
    super.initState();
    // Open part-way through, mid-sentence, so there is something to see.
    _seek((_reply.length * 0.45).round());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    _code.dispose();
    super.dispose();
  }

  /// Shows the reply as it was after `to` characters had streamed in.
  ///
  /// Forward, the session continues where it was, as it would in an app.
  /// Backward, the text no longer extends what it saw, so it starts over:
  /// that is the session's reset, and the result is the same either way.
  void _seek(int to) {
    final cursor = to.clamp(0, _reply.length);
    if (cursor < _cursor) {
      _session = MarkdownSession();
      _cache.clear();
    }
    _cursor = cursor;
    _doc = _session.update(
      _reply.substring(0, cursor),
      streaming: cursor < _reply.length,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  void _togglePlay() {
    if (_playing) {
      _timer?.cancel();
      setState(() => _playing = false);
      return;
    }
    if (_cursor >= _reply.length) setState(() => _seek(0));
    setState(() => _playing = true);
    _carry = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 33), (timer) {
      if (!mounted) return timer.cancel();
      _carry += _speed.charsPerSecond * 0.033;
      final step = _carry.floor();
      if (step == 0) return;
      _carry -= step;
      setState(() {
        _seek(_cursor + step);
        if (_cursor >= _reply.length) {
          _playing = false;
          timer.cancel();
        }
      });
    });
  }

  /// Whether the pending block is shown repaired, as a streaming
  /// [CoilMarkdown] does, or raw.
  var _repair = true;

  Widget _stable(MarkdownSegment segment) => _cache[segment.id] ??= _Segment(
    key: ValueKey(segment.id),
    id: segment.id,
    source: segment.source,
    pending: false,
  );

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    final streamed = _reply.substring(0, _cursor);
    final stableLength = _doc.stable.fold<int>(
      0,
      (sum, s) => sum + s.source.length,
    );
    final rawTail = streamed.substring(math.min(stableLength, streamed.length));
    final pending = _doc.pending;
    // MarkdownSegment.source is the raw tail; the session parses this.
    final completed = _cursor < _reply.length
        ? completeMarkdown(rawTail)
        : rawTail;

    final segments = ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      children: [
        for (final segment in _doc.stable) _stable(segment),
        if (pending != null)
          _Segment(
            key: ValueKey(pending.id),
            id: pending.id,
            source: pending.source,
            pending: true,
            repair: _repair,
          ),
      ],
    );

    final tail = Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Text(
            _repair
                ? 'The last block as it is parsed: completeMarkdown closes '
                      'what is half written'
                : 'The last block as it is parsed: raw',
            style: text.muted.micro,
          ),
          _Source(raw: rawTail, completed: completed, showCompleted: _repair),
        ],
      ),
    );

    return ConceptPage(
      routeName: turnsStreamingRouteName,
      actions: [
        CoilButton(
          key: const Key('concept.streaming.play'),
          size: CoilSize.compact,
          leading: Icon(
            _playing ? LucideIcons.pause : LucideIcons.play,
            size: 14,
          ),
          onPressed: _togglePlay,
          child: Text(_playing ? 'Pause' : 'Stream'),
        ),
        SizedBox(
          width: 230,
          child: PlaygroundToggle(
            key: const Key('concept.streaming.repair'),
            label: 'Repair half-written markup',
            value: _repair,
            onChanged: (v) => setState(() => _repair = v),
          ),
        ),
        SizedBox(
          width: 260,
          child: CoilSlider(
            key: const Key('concept.streaming.scrubber'),
            value: _cursor.toDouble(),
            max: _reply.length.toDouble(),
            divisions: _reply.length,
            size: CoilSize.compact,
            label: const Text('Streamed'),
            valueBuilder: (context, v) =>
                Text('${v.round()} / ${_reply.length}'),
            semanticLabel: 'Characters streamed',
            onChanged: (v) => setState(() => _seek(v.round())),
          ),
        ),
      ],
      settings: [
        PlaygroundChoice<_Speed>(
          label: 'Speed',
          value: _speed,
          options: {for (final s in _Speed.values) s: s.label},
          onChanged: (v) => setState(() => _speed = v),
        ),
      ],
      stage: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: segments),
          SizedBox(height: 1, child: ColoredBox(color: colors.border)),
          ColoredBox(color: colors.background, child: tail),
        ],
      ),
      stageHeight: 500,
      stats: [
        ConceptStat(
          label: 'blocks frozen',
          value: '${_doc.stable.length}',
          tone: ConceptTone.good,
        ),
        ConceptStat(
          label: 'parsed on this token',
          value: '${pending?.source.length ?? 0} chars',
          tone: ConceptTone.good,
        ),
        ConceptStat(
          label: 'without a session',
          value: '${streamed.length} chars',
          tone: ConceptTone.bad,
        ),
      ],
      code: _code,
    );
  }
}

/// One segment of the reply with a rule and a tag saying whether it is
/// frozen or still parsed on every token.
class _Segment extends StatelessWidget {
  const _Segment({
    required this.id,
    required this.source,
    required this.pending,
    super.key,
    this.repair = true,
  });

  final int id;
  final String source;
  final bool pending;

  /// Whether a pending block closes its half-written markup.
  final bool repair;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final rule = pending ? colors.ring : colors.border;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: pending ? colors.selection.fill.withValues(alpha: 0.35) : null,
          border: BorderDirectional(start: BorderSide(color: rule, width: 3)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                pending ? 'pending · parsed every token' : 'block $id · frozen',
                style: text.micro.copyWith(
                  color: pending ? colors.brandInk : colors.mutedForeground,
                  fontWeight: text.emphasis,
                ),
              ),
              const SizedBox(height: 4),
              CoilMarkdown(source, streaming: pending && repair),
            ],
          ),
        ),
      ),
    );
  }
}

/// The tail as streamed or as completeMarkdown repaired it, with the part
/// that differs highlighted: what gets dropped in the raw text, what gets
/// added in the repaired text.
class _Source extends StatelessWidget {
  const _Source({
    required this.raw,
    required this.completed,
    required this.showCompleted,
  });

  final String raw;
  final String completed;
  final bool showCompleted;

  static const _window = 160;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final shown = showCompleted ? completed : raw;
    var same = 0;
    while (same < raw.length &&
        same < completed.length &&
        raw[same] == completed[same]) {
      same++;
    }
    // Only the end of a long tail, where the repair happens.
    final start = shown.length > _window ? shown.length - _window : 0;
    final base = text.micro.copyWith(
      fontFamily: 'JetBrains Mono',
      fontFamilyFallback: const ['monospace'],
      color: colors.foreground,
    );
    final changed = base.copyWith(
      color: showCompleted ? colors.brandInk : colors.destructive.on,
      fontWeight: text.emphasis,
      backgroundColor: (showCompleted ? colors.selection.fill : colors.fill),
      decoration: showCompleted ? null : TextDecoration.lineThrough,
    );
    final cut = same.clamp(start, shown.length);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.background,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: colors.border),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Text.rich(
          TextSpan(
            style: base,
            children: [
              if (shown.isEmpty) const TextSpan(text: '·'),
              if (start > 0) const TextSpan(text: '…'),
              TextSpan(text: shown.substring(start, cut)),
              TextSpan(text: shown.substring(cut), style: changed),
            ],
          ),
        ),
      ),
    );
  }
}
