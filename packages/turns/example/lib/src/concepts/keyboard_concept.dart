import 'dart:async';

import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:motor/motor.dart';
import 'package:turns/turns.dart';
import 'package:turns_example/src/concepts/concept_page.dart';
import 'package:turns_example/src/shell/turns_shell.dart';

/// The same chat twice, one keyboard: on the left the content keeps its
/// offset (the default), on the right it moves with the keyboard
/// (`shiftWithBottomEdge: true`).
class KeyboardConcept extends StatefulWidget {
  const KeyboardConcept({super.key});

  @override
  State<KeyboardConcept> createState() => _KeyboardConceptState();
}

const _messages = [
  'Are we still on for Thursday?',
  'Yes! 7pm at the usual place.',
  'Can I bring Sam?',
  'Of course, the more the merrier.',
  'Great. Should I book a table?',
  'Already did, for five.',
  'Perfect. What is the dress code?',
  'Whatever you like, it is casual.',
  'See you there then.',
  'Wait, which entrance?',
  'The side door, by the bikes.',
  'Got it, thanks!',
];

class _KeyboardConceptState extends State<KeyboardConcept> {
  var _open = false;
  final _keeps = TurnScrollController();
  final _shifts = TurnScrollController();
  final _code = ValueNotifier(_codeFor(goToLatest: false));

  List<TurnScrollController> get _both => [_keeps, _shifts];

  static String _codeFor({required bool goToLatest}) => goToLatest
      ? '// The composer gains focus: go to the latest message while the\n'
            '// keyboard opens. It lands above the keyboard either way.\n'
            'focusNode.addListener(() {\n'
            '  if (focusNode.hasFocus) controller.scrollToBottom();\n'
            '});'
      : 'TurnScrollView(\n'
            '  // Off by default: the content keeps its offset.\n'
            '  shiftWithBottomEdge: true,\n'
            '  ...\n'
            ')';

  @override
  void dispose() {
    _keeps.dispose();
    _shifts.dispose();
    _code.dispose();
    super.dispose();
  }

  void _toggle() => setState(() {
    _open = !_open;
    _code.value = _codeFor(goToLatest: false);
  });

  /// Moves both chats away from the latest message, as if reading.
  void _scrollUp() {
    for (final c in _both) {
      if (!c.hasClients) continue;
      final p = c.position;
      unawaited(
        c.animateTo(
          (p.pixels - 260).clamp(p.minScrollExtent, p.maxScrollExtent),
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  /// Opens the keyboard and, at the same time, flies to the latest message:
  /// what an app does when its composer gains focus.
  void _focusAndGoToLatest() {
    setState(() {
      _open = true;
      _code.value = _codeFor(goToLatest: true);
    });
    for (final c in _both) {
      unawaited(c.scrollToBottom());
    }
  }

  @override
  Widget build(BuildContext context) => ConceptPage(
    routeName: turnsKeyboardRouteName,
    actions: [
      CoilButton(
        key: const Key('concept.keyboard.toggle'),
        size: CoilSize.compact,
        leading: Icon(
          _open ? LucideIcons.keyboardOff : LucideIcons.keyboard,
          size: 14,
        ),
        onPressed: _toggle,
        child: Text(_open ? 'Close the keyboard' : 'Open the keyboard'),
      ),
      CoilButton(
        key: const Key('concept.keyboard.focus'),
        variant: CoilButtonVariant.secondary,
        size: CoilSize.compact,
        leading: const Icon(LucideIcons.textCursorInput, size: 14),
        onPressed: _open ? null : _focusAndGoToLatest,
        child: const Text('Focus, go to latest'),
      ),
      CoilButton(
        key: const Key('concept.keyboard.up'),
        variant: CoilButtonVariant.ghost,
        size: CoilSize.compact,
        leading: const Icon(LucideIcons.arrowUp, size: 14),
        onPressed: _scrollUp,
        child: const Text('Scroll up'),
      ),
    ],
    stage: SingleMotionBuilder(
      value: _open ? 1 : 0,
      motion: const CupertinoMotion.smooth(),
      builder: (context, progress, _) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Phone(
              controller: _keeps,
              shift: false,
              keyboard: progress.clamp(0, 1),
            ),
          ),
          SizedBox(
            width: 1,
            child: ColoredBox(color: CoilTheme.of(context).colors.border),
          ),
          Expanded(
            child: _Phone(
              controller: _shifts,
              shift: true,
              keyboard: progress.clamp(0, 1),
            ),
          ),
        ],
      ),
    ),
    stageHeight: 500,
    code: _code,
  );
}

/// One chat with a composer and a keyboard that slides up by [keyboard]
/// (0 closed, 1 open).
class _Phone extends StatefulWidget {
  const _Phone({
    required this.controller,
    required this.shift,
    required this.keyboard,
  });

  final TurnScrollController controller;

  final bool shift;
  final double keyboard;

  @override
  State<_Phone> createState() => _PhoneState();
}

class _PhoneState extends State<_Phone> {
  TurnScrollController get _controller => widget.controller;

  static const _composerHeight = 52.0;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                'shiftWithBottomEdge',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.muted.micro.copyWith(
                  fontFamily: 'JetBrains Mono',
                  fontFamilyFallback: const ['monospace'],
                ),
              ),
              SizedBox(
                height: 22,
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        widget.shift ? 'true' : 'false (default)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.caption.copyWith(
                          color: widget.shift
                              ? colors.brandInk
                              : colors.foreground,
                          fontWeight: text.emphasis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Spacer(),
                    if (widget.keyboard > 0.98)
                      ValueListenableBuilder(
                        valueListenable: _controller.distanceFromBottom,
                        builder: (context, distance, _) =>
                            _Verdict(covered: distance > 1),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final keyboardHeight =
                  (constraints.maxHeight * 0.45) * widget.keyboard;
              return Stack(
                children: [
                  Positioned.fill(
                    child: MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        viewInsets: EdgeInsets.only(bottom: keyboardHeight),
                      ),
                      child: TurnScrollView<Object>(
                        controller: _controller,
                        shiftWithBottomEdge: widget.shift,
                        itemCount: _messages.length,
                        itemId: (i) => i,
                        itemSpacing: 8,
                        padding: const EdgeInsets.fromLTRB(
                          10,
                          8,
                          10,
                          _composerHeight + 8,
                        ),
                        itemBuilder: (context, i) => CoilChatMessage(
                          entrance: CoilChatMessageEntrance.none,
                          sender: i.isEven
                              ? CoilChatSender.assistant
                              : CoilChatSender.user,
                          child: Text(_messages[i]),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: keyboardHeight,
                    child: const _Composer(height: _composerHeight),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: keyboardHeight,
                    child: const _Keyboard(),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Whether the newest message is under the keyboard.
class _Verdict extends StatelessWidget {
  const _Verdict({required this.covered});

  final bool covered;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final ink = covered ? colors.destructive.on : colors.brandInk;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.background,
        shape: StadiumBorder(side: BorderSide(color: ink)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          covered ? 'Covered' : 'In view',
          style: text.micro.copyWith(color: ink, fontWeight: text.emphasis),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    return SizedBox(
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaces[1],
          border: Border(top: BorderSide(color: colors.border)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: colors.background,
              shape: StadiumBorder(side: BorderSide(color: colors.border)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Message', style: text.muted.caption),
                  ),
                  Icon(LucideIcons.send, size: 14, color: colors.brandInk),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rows of keys, drawn.
class _Keyboard extends StatelessWidget {
  const _Keyboard();

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    return ClipRect(
      child: ColoredBox(
        color: colors.surfaces[2],
        child: CustomPaint(
          size: Size.infinite,
          painter: _KeysPainter(key: colors.background, edge: colors.border),
        ),
      ),
    );
  }
}

class _KeysPainter extends CustomPainter {
  const _KeysPainter({required this.key, required this.edge});

  final Color key;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    const rows = [10, 9, 7, 1];
    const gap = 4.0;
    final rowHeight = ((size.height - 20 - 3 * 8) / rows.length).clamp(
      0.0,
      40.0,
    );
    final fill = Paint()..color = key;
    final border = Paint()
      ..color = edge
      ..style = PaintingStyle.stroke;
    for (final (r, count) in rows.indexed) {
      final top = 10 + r * (rowHeight + 8);
      final unit = (size.width - 16 - gap * 9) / 10;
      // The last row is the space bar.
      final keyWidth = count == 1 ? unit * 5 : unit;
      final rowWidth = count * keyWidth + (count - 1) * gap;
      var left = (size.width - rowWidth) / 2;
      for (var k = 0; k < count; k++) {
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, keyWidth, rowHeight),
          const Radius.circular(5),
        );
        canvas
          ..drawRRect(rect, fill)
          ..drawRRect(rect, border);
        left += keyWidth + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_KeysPainter old) => old.key != key || old.edge != edge;
}
