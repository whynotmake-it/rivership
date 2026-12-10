import 'dart:async';
import 'dart:ui';

import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';
import 'package:turns_example/src/demo/demo_theme.dart';
import 'package:turns_example/src/demo/morph.dart';

/// The last frame of the demo: the name, the version, and how to get it.
///
/// The chat behind sinks under a blur; the name rises in letter by letter,
/// then the version clicks into place beside it, then the rest follows.
class Finale extends StatefulWidget {
  const Finale({required this.shown, super.key});

  final bool shown;

  @override
  State<Finale> createState() => _FinaleState();
}

class _FinaleState extends State<Finale> {
  static const _command = 'flutter pub add turns';
  static const _name = 'turns';

  /// When each piece starts to rise, after the backdrop has settled in.
  static const _letters = 160;
  static const _letterStep = 46;
  static const _version = _letters + _letterStep * _name.length + 60;
  static const _tagline = _version + 140;
  static const _install = _tagline + 120;

  static const _rise = Motion.snappySpring(
    duration: Duration(milliseconds: 520),
  );
  static const _leave = Motion.smoothSpring(
    duration: Duration(milliseconds: 260),
  );

  final _copy = CoilCopyController();

  @override
  void dispose() {
    _copy.dispose();
    super.dispose();
  }

  Duration _at(int ms) => widget.shown ? Duration(milliseconds: ms) : .zero;

  @override
  Widget build(BuildContext context) {
    final shown = widget.shown;
    final colors = CoilTheme.of(context).colors;
    final text = CoilTheme.textOf(context);
    final wordmark = text.display.copyWith(
      fontSize: 128,
      height: 1,
      letterSpacing: -0.045 * 128,
      fontWeight: FontWeight.w600,
      color: colors.foreground,
      fontVariations: const [FontVariation.opticalSize(32)],
    );
    final mono = text.body.copyWith(
      fontFamily: DemoTheme.mono,
      fontSize: 15,
      height: 1.4,
      letterSpacing: 0,
    );

    // Each piece mounts only as the finale starts to show, so each enters
    // as it mounts.
    Widget rise(Widget child, int at, {double by = 14}) => Stagger(
      shown: shown,
      enter: true,
      delay: _at(at),
      offset: Offset(0, by),
      motion: shown ? _rise : _leave,
      child: child,
    );

    return IgnorePointer(
      ignoring: !shown,
      child: DelayedValue(
        value: shown ? 1 : 0,
        motion: const Motion.smoothSpring(
          duration: Duration(milliseconds: 700),
        ),
        builder: (context, t, child) {
          final v = t.clamp(0.0, 1.0);
          if (v == 0) return const SizedBox.shrink();
          return BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 40 * v, sigmaY: 40 * v),
            child: ColoredBox(
              color: colors.background.withValues(alpha: 0.9 * v),
              child: child,
            ),
          );
        },
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Each letter rises on its own, so the name reads as it
                  // lands.
                  for (final (i, letter) in _name.split('').indexed)
                    rise(
                      Text(letter, style: wordmark),
                      _letters + _letterStep * i,
                      by: 36,
                    ),
                  Padding(
                    padding: const EdgeInsets.only(left: 14, top: 22),
                    child: Stagger(
                      shown: shown,
                      enter: true,
                      delay: _at(_version),
                      offset: const Offset(-8, 0),
                      motion: shown
                          ? const Motion.bouncySpring(
                              duration: Duration(milliseconds: 480),
                            )
                          : _leave,
                      child: _VersionTag(style: mono),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              rise(
                Text(
                  'The hard parts of chat, already done.',
                  textAlign: TextAlign.center,
                  style: text.title.copyWith(
                    color: colors.mutedForeground,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                _tagline,
              ),
              const SizedBox(height: 44),
              rise(
                CoilSurface(
                  offset: 1,
                  shadowLevel: 2,
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 6, 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          r'$ ',
                          style: mono.copyWith(color: colors.mutedForeground),
                        ),
                        Text(_command, style: mono),
                        const SizedBox(width: 14),
                        CoilButton.icon(
                          size: CoilSize.compact,
                          variant: CoilButtonVariant.ghost,
                          semanticLabel: 'Copy',
                          onPressed: () => unawaited(
                            _copy.copy(_command, context: context),
                          ),
                          icon: CoilCopyGlyph.listening(controller: _copy),
                        ),
                      ],
                    ),
                  ),
                ),
                _install,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The version beside the name, set like a tag on a label.
class _VersionTag extends StatelessWidget {
  const _VersionTag({required this.style});

  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final colors = CoilTheme.of(context).colors;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.fill,
        shape: StadiumBorder(side: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Text(
          turnsVersion,
          style: style.copyWith(fontSize: 14, color: colors.foreground),
        ),
      ),
    );
  }
}
