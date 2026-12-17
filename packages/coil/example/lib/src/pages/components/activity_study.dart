import 'dart:async';

import 'package:coil/coil.dart';
import 'package:coil_example/src/widgets/icons.dart';
import 'package:flutter/widgets.dart';

/// A scripted replay of a code review, not a connection to an agent.
/// The excerpts are from the three catalog demos; the timeout is staged.
class ActivityStudy extends StatefulWidget {
  const ActivityStudy({super.key});

  @override
  State<ActivityStudy> createState() => _ActivityStudyState();
}

enum _Phase {
  searching('Finding stop handlers…'),
  reading('Reading files · 2 of 3'),
  failed('1 read failed · 2 of 3'),
  retrying('Retrying · 2 of 3'),
  done('Checked 3 files');

  const _Phase(this.summary);
  final String summary;
}

// Each read links to the relevant lines of the snapshot, not a moving URL.
enum _Read {
  chat('chat_message_page.dart', 407, '_stopStreaming'),
  composer('composer_recipe_page.dart', 537, '_stop'),
  queue('queued_stack_page.dart', 576, '_stop');

  const _Read(this.file, this.line, this.method);
  final String file;
  final int line;
  final String method;
}

class _ActivityStudyState extends State<ActivityStudy> {
  _Phase _phase = _Phase.done;
  bool _expanded = false;
  _Read? _source;
  Timer? _timer;

  // Replay: one search line → inspectable reads → wait for Retry.
  // Only a new run resets disclosure. Retry keeps the open file in place.
  void _show(_Phase phase) {
    _timer?.cancel();
    setState(() {
      _phase = phase;
      if (phase == _Phase.searching) {
        _expanded = false;
        _source = null;
      }
    });
    _timer = switch (phase) {
      _Phase.searching => Timer(
        const Duration(seconds: 2),
        () => _show(_Phase.reading),
      ),
      _Phase.reading => Timer(
        const Duration(seconds: 4),
        () => _show(_Phase.failed),
      ),
      _Phase.retrying => Timer(
        const Duration(seconds: 2),
        () => _show(_Phase.done),
      ),
      _Phase.failed || _Phase.done => null,
    };
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final searching = _phase == _Phase.searching;
    final running = _phase != _Phase.failed && _phase != _Phase.done;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Archived code review', style: text.muted.caption),
            ),
            CoilButton(
              variant: CoilButtonVariant.ghost,
              size: CoilSize.compact,
              leading: const CatalogIcon(Glyph.rotate),
              onPressed: () => _show(_Phase.searching),
              child: const Text('Replay'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const CoilChatMessage(
          sender: CoilChatSender.user,
          entrance: CoilChatMessageEntrance.none,
          child: Text('What happens to unfinished steps when I press Stop?'),
        ),
        CoilChatMessage(
          sender: CoilChatSender.assistant,
          entrance: CoilChatMessageEntrance.none,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: CoilThinkingSteps(
                  label: Semantics(
                    liveRegion: true,
                    key: ValueKey(_phase),
                    child: Text(_phase.summary),
                  ),
                  // When open, only the running step shimmers.
                  active: running && !_expanded,
                  expanded: _expanded,
                  onChanged: searching
                      ? null
                      : (open) => setState(() => _expanded = open),
                  size: CoilSize.compact,
                  style: CoilThinkingStepsStyle(
                    maxWidth: 480,
                    titleStyle: const TextStyle(fontWeight: FontWeight.normal),
                    detailStyle: text.muted.caption,
                  ),
                  steps: searching ? const [] : _steps(),
                ),
              ),
              // Keep the summary anchored. Only the space *below* the
              // disclosure belongs to the answer or recovery action.
              CoilSizeSwitcher(
                debugLabel: 'ActivityStudy.outcome',
                child: switch (_phase) {
                  _Phase.failed => Padding(
                    key: const ValueKey('retry'),
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: CoilButton(
                        size: CoilSize.compact,
                        leading: const CatalogIcon(Glyph.refresh),
                        onPressed: () => _show(_Phase.retrying),
                        child: const Text('Retry QueuedStack'),
                      ),
                    ),
                  ),
                  _Phase.done => const Padding(
                    key: ValueKey('answer'),
                    padding: EdgeInsets.only(top: 8),
                    child: CoilMarkdown(
                      'In this snapshot, all three demos label the reply '
                      '**Stopped**, but mark unfinished steps as **done**.',
                    ),
                  ),
                  _ => null,
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<CoilThinkingStep> _steps() => [
    const CoilThinkingStep(
      key: ValueKey('search'),
      leading: CatalogIcon(Glyph.search),
      title: Text('Found 3 stop handlers'),
      detail: Text('Searched for “void _stop” in components'),
    ),
    CoilThinkingStep(
      key: const ValueKey('reads'),
      leading: const CatalogIcon(Glyph.fileText),
      title: const Text('Read 2 files'),
      detail: _evidence(const [_Read.chat, _Read.composer]),
    ),
    CoilThinkingStep(
      key: const ValueKey('queue'),
      status: switch (_phase) {
        _Phase.failed => CoilThinkingStepStatus.error,
        _Phase.done => CoilThinkingStepStatus.done,
        _ => CoilThinkingStepStatus.running,
      },
      title: Text(switch (_phase) {
        _Phase.failed => 'QueuedStack read timed out',
        _Phase.retrying => 'Retrying QueuedStack…',
        _Phase.done => 'Read QueuedStack on retry',
        _ => 'Reading QueuedStack…',
      }),
      detail: _phase == _Phase.done
          ? _evidence(const [_Read.queue])
          : const Text('queued_stack_page.dart'),
    ),
  ];

  Widget _evidence(List<_Read> reads) {
    final text = CoilTheme.textOf(context);
    return CoilAccordion.single(
      size: CoilSize.compact,
      value: reads.contains(_source) ? _source : null,
      onChanged: (value) => setState(() => _source = value),
      style: CoilAccordionStyle(textStyle: text.caption),
      items: [
        for (final read in reads)
          CoilAccordionItem(
            value: read,
            semanticLabel: '${read.file}, line ${read.line}',
            label: Text('${read.file}:${read.line}'),
            panel: Directionality(
              textDirection: TextDirection.ltr,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text('${read.method}()', style: text.muted.caption),
                  Text(
                    'for (final step in m.thinkingSteps)\n'
                    '  step.copyWith(status: CoilThinkingStepStatus.done),',
                    style: text.caption.copyWith(
                      fontFamily: 'JetBrains Mono',
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
