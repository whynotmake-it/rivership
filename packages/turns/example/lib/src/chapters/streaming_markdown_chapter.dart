import 'dart:async';
import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:turns/turns.dart';
import 'package:turns_example/src/course/chapter_page.dart';
import 'package:turns_example/src/course/chat.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// Chapter 7: a long reply streams in word by word, parsed two ways at
/// once: all of it on every word, as a plain `parseMarkdown` call would,
/// and through a `MarkdownSession`, which parses each finished block once
/// and only the last block again.
///
/// Both parsers are counted as they run, so the meter under the reply is
/// measured, not estimated. The last block is tinted, and the line under
/// the meter shows what `completeMarkdown` closes in it.
class StreamingMarkdownChapter extends StatefulWidget {
  const StreamingMarkdownChapter({super.key});

  @override
  State<StreamingMarkdownChapter> createState() =>
      _StreamingMarkdownChapterState();
}

const _reply = '''
## Moving the team to the new build system

Short version: we switch on **Monday the 3rd**, and nobody has to change how they run tests.

### What changes

- Builds share a **remote cache**, so a clean checkout takes about *four minutes* instead of twenty.
- The `make` targets stay, but they call the new tool underneath.
- CI posts a link to the build profile on every pull request.

### What you need to do

1. Install the new CLI with `brew install buildkit`.
2. Run `buildkit doctor` once. It checks your toolchain and fixes what it can.
3. Delete the old `out/` folder, it is no longer used.

A minimal config, if you start a new package:

```yaml
package: payments
deps:
  - //core/money
  - //core/http
tests: true
```

### Timeline

| Week | What happens | Owner |
| --- | --- | --- |
| 1 | Shadow builds, nothing changes for you | Platform |
| 2 | CI switches over | Platform |
| 3 | The old system is removed | Everyone |

> If a build is slower than before, **do not work around it**. Post the profile link in `#build-help` and we will look the same day.

Thanks for bearing with us. The first week will be bumpy, and the second one *much* better.
''';

/// Where the reply has streamed to after each token: one word and the
/// whitespace after it.
final _cuts = [
  for (final match in RegExp(r'\S+\s*').allMatches(_reply)) match.end,
];

/// Opens part-way, right after "**remote", so there is an open `**` to see
/// closed.
final _openingStep = _cuts.indexWhere(
  (cut) => _reply.substring(0, cut).trimRight().endsWith('**remote'),
);

/// What the two parsers did on the last token, and since the reply
/// started.
class _Work {
  /// Characters handed to the parser on the last token.
  int sessionNow = 0;
  int naiveNow = 0;

  /// Characters handed to the parser since the reply started.
  int sessionTotal = 0;
  int naiveTotal = 0;

  /// Whether both ways read the same text out of the reply.
  bool same = true;
}

class _StreamingMarkdownChapterState extends State<StreamingMarkdownChapter> {
  late MarkdownSession _session;
  late MarkdownDocument _doc;
  var _step = -1;
  var _work = _Work();
  Timer? _timer;

  /// Each finished block's widget, built once and reused while the session
  /// hands back the same segment.
  final _built = <MarkdownSegment, Widget>{};

  bool get _playing => _timer != null;
  bool get _done => _step >= _cuts.length - 1;
  String get _streamed => _step < 0 ? '' : _reply.substring(0, _cuts[_step]);

  @override
  void initState() {
    super.initState();
    _restart();
    while (_step < _openingStep) {
      _advance();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _restart() {
    _session = MarkdownSession(
      parse: (source) {
        _work
          ..sessionNow += source.length
          ..sessionTotal += source.length;
        return parseMarkdown(source);
      },
    );
    _doc = _session.update('');
    _step = -1;
    _work = _Work();
    _built.clear();
  }

  /// Streams one more token in and parses it both ways, as a renderer
  /// would: every segment's nodes are read, so the session parses what it
  /// has to and no more.
  void _advance() {
    if (_done) return;
    _step++;
    final text = _streamed;
    final streaming = !_done;
    _work
      ..sessionNow = 0
      ..naiveNow = text.length
      ..naiveTotal += text.length;
    final naive = parseMarkdown(streaming ? completeMarkdown(text) : text);
    _doc = _session.update(text, streaming: streaming);
    final session = [
      for (final segment in _doc.stable) ...segment.nodes,
      ...?_doc.pending?.nodes,
    ];
    _work.same =
        session.map((node) => node.textContent).join('\n') ==
        naive.map((node) => node.textContent).join('\n');
  }

  void _stepOnce() {
    _pause();
    setState(_advance);
  }

  void _pause() {
    _timer?.cancel();
    _timer = null;
  }

  void _togglePlay() {
    if (_playing) {
      setState(_pause);
      return;
    }
    if (_done) _restart();
    setState(() {
      _timer = Timer.periodic(const Duration(milliseconds: 70), (timer) {
        if (!mounted) return timer.cancel();
        setState(() {
          _advance();
          if (_done) _pause();
        });
      });
    });
  }

  void _reset() => setState(() {
    _pause();
    _restart();
  });

  Widget _segment(MarkdownSegment segment, {required bool pending}) {
    if (pending) {
      return _Block(
        key: ValueKey(segment.id),
        source: segment.source,
        pending: true,
        streaming: !_done,
      );
    }
    return _built[segment] ??= _Block(
      key: ValueKey(segment.id),
      source: segment.source,
      pending: false,
      streaming: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final stable = _doc.stable;
    final pending = _doc.pending;
    final segments = [
      for (final segment in stable) (segment, false),
      if (pending != null) (pending, true),
    ];
    return ChapterPage(
      routeName: turnsMarkdownRouteName,
      actions: [
        CoilButton(
          key: const Key('chapter.markdown.play'),
          size: CoilSize.compact,
          leading: Icon(
            _playing ? LucideIcons.pause : LucideIcons.play,
            size: 14,
          ),
          onPressed: _togglePlay,
          child: Text(
            _playing
                ? 'Pause'
                : _done
                ? 'Stream again'
                : 'Stream',
          ),
        ),
        CoilButton(
          key: const Key('chapter.markdown.step'),
          variant: CoilButtonVariant.secondary,
          size: CoilSize.compact,
          leading: const Icon(LucideIcons.stepForward, size: 14),
          onPressed: _done ? null : _stepOnce,
          child: const Text('Next token'),
        ),
        CoilButton(
          key: const Key('reset.markdown'),
          variant: CoilButtonVariant.ghost,
          size: CoilSize.compact,
          leading: const Icon(LucideIcons.rotateCcw, size: 14),
          onPressed: _reset,
          child: const Text('Reset'),
        ),
      ],
      stageHeight: 560,
      stage: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: TurnScrollView<int>(
              followBottom: true,
              itemCount: segments.length,
              itemId: (i) => segments[i].$1.id,
              itemSpacing: 4,
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
              itemBuilder: (context, i) =>
                  _segment(segments[i].$1, pending: segments[i].$2),
            ),
          ),
          SizedBox(height: 1, child: ColoredBox(color: colors.border)),
          ColoredBox(
            color: colors.background,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  _WorkMeter(work: _work),
                  _Repair(source: pending?.source ?? '', streaming: !_done),
                ],
              ),
            ),
          ),
        ],
      ),
      why: const ChapterWhy(
        text:
            'MarkdownSession parses each finished block once and freezes it, '
            'leaving only the last block to reparse on each token. '
            'Half-written syntax like an open **bold or code fence gets '
            'closed for display before parsing, keeping raw asterisks off '
            'screen.\n\n'
            "With GFM tables, code fences, and LaTeX math built in, it's one "
            'of the most complete streaming markdown parsers for Flutter.',
      ),
      code: ValueNotifier(_code),
    );
  }
}

const _code = '''
final session = MarkdownSession();

// On every token:
final doc = session.update(replySoFar, streaming: true);

for (final block in doc.stable) {
  cache[block] ??= render(block.nodes); // parsed once
}
if (doc.pending case final tail?) render(tail.nodes); // parsed again''';

/// One block of the reply. The last one, still being written, is tinted;
/// finished ones are plain.
class _Block extends StatelessWidget {
  const _Block({
    required this.source,
    required this.pending,
    required this.streaming,
    super.key,
  });

  final String source;
  final bool pending;
  final bool streaming;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    return DecoratedBox(
      key: pending ? const Key('chapter.markdown.pending') : null,
      decoration: BoxDecoration(
        color: pending ? colors.brandInk.withValues(alpha: 0.07) : null,
        border: BorderDirectional(
          start: BorderSide(
            color: pending ? colors.brandInk : const Color(0x00000000),
            width: 3,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 8, 6),
        child: CoilMarkdown(source, streaming: pending && streaming),
      ),
    );
  }
}

/// Characters handed to a parser since the reply started, both ways, with
/// bars to scale.
class _WorkMeter extends StatelessWidget {
  const _WorkMeter({required this.work});

  final _Work work;

  static String _chars(int n) => n >= 10000
      ? '${(n / 1000).toStringAsFixed(0)}k'
      : n >= 1000
      ? '${(n / 1000).toStringAsFixed(1)}k'
      : '$n';

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final scale = math.max(1, work.naiveTotal);
    final compact = MediaQuery.sizeOf(context).width < 520;

    Widget row({
      required Key key,
      required String label,
      required int now,
      required int sum,
      required bool turns,
    }) {
      final ink = turns ? colors.brandInk : colors.error.on;
      final name = Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: text.caption.copyWith(
          color: turns ? colors.brandInk : colors.foreground,
          fontWeight: turns ? text.emphasis : null,
        ),
      );
      final number = Text(
        _chars(sum),
        textAlign: TextAlign.end,
        style: text.caption.tabular.copyWith(
          color: ink,
          fontWeight: text.emphasis,
        ),
      );
      final bar = ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          height: 8,
          child: ColoredBox(
            color: colors.fill,
            child: FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: (sum / scale).clamp(0.0, 1.0),
              child: ColoredBox(color: ink),
            ),
          ),
        ),
      );
      return Semantics(
        key: key,
        label:
            '$label: $now characters parsed on the last token, $sum since '
            'the reply started',
        excludeSemantics: true,
        child: compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 3,
                children: [
                  Row(
                    children: [
                      Expanded(child: name),
                      number,
                    ],
                  ),
                  bar,
                ],
              )
            : Row(
                children: [
                  SizedBox(width: 168, child: name),
                  Expanded(child: bar),
                  SizedBox(width: 48, child: number),
                ],
              ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Characters parsed so far',
                style: text.muted.caption,
              ),
            ),
            Text(
              key: const Key('chapter.markdown.same'),
              work.same ? 'Same output' : 'Different output',
              style: text.caption.copyWith(
                color: work.same ? colors.brandInk : colors.error.on,
              ),
            ),
          ],
        ),
        row(
          key: const Key('chapter.markdown.naive'),
          label: 'Full reparse per token',
          now: work.naiveNow,
          sum: work.naiveTotal,
          turns: false,
        ),
        row(
          key: const Key('chapter.markdown.session'),
          label: 'MarkdownSession',
          now: work.sessionNow,
          sum: work.sessionTotal,
          turns: true,
        ),
      ],
    );
  }
}

/// The end of the last block as it streamed in, and as `completeMarkdown`
/// repaired it for parsing, with what it added marked.
class _Repair extends StatelessWidget {
  const _Repair({required this.source, required this.streaming});

  final String source;
  final bool streaming;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final raw = source.trimRight();
    final repaired = streaming ? completeMarkdown(raw) : raw;
    var same = 0;
    while (same < raw.length &&
        same < repaired.length &&
        raw[same] == repaired[same]) {
      same++;
    }
    final base = monoStyle(
      text.caption,
    ).copyWith(fontSize: 12, color: colors.foreground);

    // Monospace: as many characters as fit, so the end, where the repair
    // is, always shows.
    final charWidth = (TextPainter(
      text: TextSpan(text: 'm', style: base),
      textDirection: TextDirection.ltr,
    )..layout()).width;
    final opened = repaired.length > raw.length;

    Widget line(
      String label,
      String value,
      double width, {
      required bool added,
    }) {
      final cut = math.min(same, value.length);
      final fits = ((width - 76) / charWidth).floor() - 2;
      final window = math.max(8, fits - (value.length - cut));
      final start = math.max(0, cut - window);
      final shown = value.substring(start, cut).replaceAll('\n', ' ⏎ ');
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 76,
            child: Text(label, style: text.muted.caption),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: base,
                children: [
                  if (start > 0) const TextSpan(text: '…'),
                  TextSpan(text: shown),
                  TextSpan(
                    text: value.substring(cut),
                    style: added
                        ? base.copyWith(
                            color: colors.brandInk,
                            fontWeight: text.emphasis,
                            backgroundColor: colors.selection.fill,
                          )
                        : null,
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    }

    return Semantics(
      key: const Key('chapter.markdown.repair'),
      container: true,
      child: LayoutBuilder(
        builder: (context, constraints) => Opacity(
          // Nothing open to close right now: the lines read the same.
          opacity: opened ? 1 : 0.55,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              line('Streamed', raw, constraints.maxWidth, added: false),
              line('Repaired', repaired, constraints.maxWidth, added: true),
            ],
          ),
        ),
      ),
    );
  }
}
