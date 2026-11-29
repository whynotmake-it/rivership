import 'dart:async';
import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:turns/turns.dart';
import 'package:turns_example/src/concepts/concept_page.dart';
import 'package:turns_example/src/shell/turns_playground.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// Streams a long reply under each of the three ways a view can treat a new
/// turn, with the distance to the newest line charted over time beside it.
class FollowingConcept extends StatefulWidget {
  const FollowingConcept({super.key});

  @override
  State<FollowingConcept> createState() => _FollowingConceptState();
}

enum _Mode {
  pin('Pin', pins: true, follows: false),
  pinThenFollow('Pin + follow', pins: true, follows: true),
  follow('Follow', pins: false, follows: true);

  const _Mode(this.label, {required this.pins, required this.follows});

  final String label;
  final bool pins;
  final bool follows;
}

const _history = [
  'Did the deploy go out?',
  'Yes, all green. Watching the error rate for a bit.',
  'Can you summarize what changed?',
];

const _prompt = 'Walk me through what to watch after a release.';

/// Long enough to outgrow the stage on any screen, so following kicks in.
const _reply =
    'Start with the error rate. Compare it with the same hour last week '
    'rather than the last hour, because traffic shapes differ by day.\n\n'
    'Then latency, at the 95th and 99th percentile. A release that adds a '
    'query to a hot path rarely moves the median, but it moves the tail.\n\n'
    'Third, the queues. If workers fall behind, the backlog grows quietly '
    'for an hour before anyone notices, so put an alert on the age of the '
    'oldest job, not on the count.\n\n'
    'Fourth, the business numbers: sign-ups, checkouts, messages sent. They '
    'catch what the technical ones miss, like a button that renders but '
    'does nothing.\n\n'
    'Fifth, the logs. Search for new error messages rather than counting '
    'old ones: a release introduces failures that have never been seen, '
    'and they hide in the noise of the familiar ones.\n\n'
    'Sixth, the clients. Mobile apps cache aggressively, so a breaking API '
    'change can look fine for an hour and then fail as caches expire. '
    'Watch the error rate per app version, not only the total.\n\n'
    'Seventh, the people. Tell support what changed and what it might '
    'break, so the first confused customer is recognized as a signal '
    'rather than as noise.\n\n'
    'Finally, keep the rollback one command away for the first day, and '
    'write down who decides to use it.';

class _FollowingConceptState extends State<FollowingConcept> {
  final _controller = TurnScrollController();
  final _code = ValueNotifier('');
  var _mode = _Mode.pinThenFollow;
  var _turn = 0;
  var _written = _reply.length;
  Timer? _stream;
  Timer? _sampler;
  var _quietSamples = 0;

  /// Distance to the newest line, one sample per frame, oldest first.
  final _samples = ValueNotifier<List<double>>(const []);
  static const _maxSamples = 180;

  @override
  void initState() {
    super.initState();
    _updateCode();
  }

  @override
  void dispose() {
    _stream?.cancel();
    _sampler?.cancel();
    _controller.dispose();
    _code.dispose();
    _samples.dispose();
    super.dispose();
  }

  String get _promptId => 'prompt-$_turn';

  void _updateCode() {
    _code.value = [
      'TurnScrollView(',
      if (_mode.pins) "  pinnedId: '$_promptId',",
      if (_mode.follows) '  followBottom: true,',
      '  autoScrollMotion: CupertinoMotion.smooth(),',
      '  ...',
      ')',
    ].join('\n');
  }

  void _send() {
    _stream?.cancel();
    setState(() {
      _turn++;
      _written = 0;
    });
    if (!_mode.pins) {
      // Nothing pins the new turn: bring the bottom into view, and the view
      // follows the reply from there.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_controller.scrollToBottom());
      });
    }
    _stream = Timer.periodic(const Duration(milliseconds: 40), (timer) {
      if (!mounted) return;
      setState(() => _written = math.min(_reply.length, _written + 14));
      if (_written >= _reply.length) timer.cancel();
    });
    _startSampling();
  }

  /// Samples the distance every frame while something moves, and stops once
  /// it has been still for a second.
  void _startSampling() {
    _quietSamples = 0;
    _sampler ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!mounted || !_controller.hasClients) return;
      final pos = _controller.position;
      if (!pos.hasContentDimensions) return;
      final distance = math.max(0, pos.maxScrollExtent - pos.pixels);
      final samples = [..._samples.value, distance.toDouble()];
      _samples.value = samples.length > _maxSamples
          ? samples.sublist(samples.length - _maxSamples)
          : samples;
      final streaming = _stream?.isActive ?? false;
      final still =
          samples.length > 1 &&
          (samples.last - samples[samples.length - 2]).abs() < 0.5;
      _quietSamples = !streaming && still ? _quietSamples + 1 : 0;
      if (_quietSamples > 60) {
        _sampler?.cancel();
        _sampler = null;
      }
    });
  }

  void _setMode(_Mode mode) {
    setState(() {
      _mode = mode;
      _updateCode();
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = <({String id, bool mine, String text})>[
      for (final (i, line) in _history.indexed)
        (id: 'h$i', mine: i.isEven, text: line),
      for (var t = 0; t <= _turn; t++) ...[
        (id: 'prompt-$t', mine: true, text: _prompt),
        (
          id: 'reply-$t',
          mine: false,
          text: t == _turn ? _reply.substring(0, _written) : _reply,
        ),
      ],
    ];
    final streaming = _stream?.isActive ?? false;

    return ConceptPage(
      routeName: turnsFollowingRouteName,
      actions: [
        CoilButton(
          key: const Key('concept.following.send'),
          size: CoilSize.compact,
          leading: const Icon(LucideIcons.send, size: 14),
          onPressed: streaming ? null : _send,
          child: Text(streaming ? 'Streaming…' : 'Send'),
        ),
        SizedBox(
          width: 300,
          child: PlaygroundChoice<_Mode>(
            label: 'A new turn',
            value: _mode,
            options: {for (final m in _Mode.values) m: m.label},
            onChanged: _setMode,
          ),
        ),
      ],
      stage: TurnScrollView<Object>(
        controller: _controller,
        itemCount: items.length,
        itemId: (i) => items[i].id,
        pinnedId: _mode.pins ? _promptId : null,
        followBottom: _mode.follows,
        itemSpacing: 12,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
        itemBuilder: (context, i) {
          final item = items[i];
          return CoilChatMessage(
            entrance: CoilChatMessageEntrance.none,
            sender: item.mine ? CoilChatSender.user : CoilChatSender.assistant,
            child: Text(item.text.isEmpty ? '…' : item.text),
          );
        },
      ),
      xray: ValueListenableBuilder(
        valueListenable: _samples,
        builder: (context, samples, _) => _LagChart(samples: samples),
      ),
      stageHeight: 480,
      stats: [
        ValueListenableBuilder(
          valueListenable: _samples,
          builder: (context, samples, _) => ConceptStat(
            label: 'to the newest line',
            value: samples.isEmpty ? '–' : '${samples.last.round()} px',
            tone: samples.isNotEmpty && samples.last > 1
                ? ConceptTone.neutral
                : ConceptTone.good,
          ),
        ),
      ],
      code: _code,
    );
  }
}

/// The distance to the newest line over the last few seconds, newest at the
/// bottom: flat at zero while the view keeps up, a bump that settles for a
/// spring, a ramp when the reply runs off the bottom.
class _LagChart extends StatelessWidget {
  const _LagChart({required this.samples});

  final List<double> samples;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final compact = ConceptLayout.compactOf(context);
    // The scale grows with what it shows, in round steps.
    final peak = samples.fold<double>(0, math.max);
    final range = [40.0, 100.0, 200.0, 400.0, 800.0, 1600.0].firstWhere(
      (r) => peak <= r,
      orElse: () => 3200,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConceptXRayTitle(
            compact ? 'Behind' : 'Distance to the newest line',
          ),
          const SizedBox(height: 8),
          Expanded(
            child: CustomPaint(
              size: Size.infinite,
              painter: _LagPainter(
                samples: samples,
                range: range,
                line: colors.brandInk,
                fill: colors.selection.fill,
                axis: colors.border,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text('0', style: text.muted.micro.tabular),
              const Spacer(),
              Text(
                compact ? '${range.round()}' : '${range.round()} px',
                style: text.muted.micro.tabular,
              ),
            ],
          ),
          if (!compact) Text('now ↓', style: text.muted.micro),
        ],
      ),
    );
  }
}

class _LagPainter extends CustomPainter {
  const _LagPainter({
    required this.samples,
    required this.range,
    required this.line,
    required this.fill,
    required this.axis,
  });

  final List<double> samples;
  final double range;
  final Color line;
  final Color fill;
  final Color axis;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset.zero,
      Offset(0, size.height),
      Paint()
        ..color = axis
        ..strokeWidth = 1,
    );
    if (samples.length < 2) return;
    final step = size.height / (_FollowingConceptState._maxSamples - 1);
    // Newest at the bottom.
    final top = size.height - (samples.length - 1) * step;
    Offset at(int i) => Offset(
      (samples[i] / range).clamp(0, 1) * size.width,
      top + i * step,
    );
    final path = Path()..moveTo(0, top);
    for (var i = 0; i < samples.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    final area = Path.from(path)
      ..lineTo(0, size.height)
      ..close();
    canvas
      ..drawPath(area, Paint()..color = fill)
      ..drawPath(
        Path()
          ..addPolygon([for (var i = 0; i < samples.length; i++) at(i)], false),
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawCircle(at(samples.length - 1), 3, Paint()..color = line);
  }

  @override
  bool shouldRepaint(_LagPainter old) =>
      !identical(old.samples, samples) ||
      old.range != range ||
      old.line != line;
}
