import 'dart:async';

import 'package:coil/coil.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';
import 'package:turns_example/src/demo/assistant_pane.dart';
import 'package:turns_example/src/demo/demo_theme.dart';
import 'package:turns_example/src/demo/finale.dart';
import 'package:turns_example/src/demo/morph.dart';
import 'package:turns_example/src/demo/team_pane.dart';

/// The launch demo: an assistant chat that turns into a busy team chat.
///
/// Keys for the presenter:
/// - ⌘R starts a new take.
/// - ⌘T switches to the team chat without the script.
/// - ⌘E shows or hides the finale.
class DemoPage extends StatefulWidget {
  const DemoPage({super.key});

  @override
  State<DemoPage> createState() => _DemoPageState();
}

enum _Stage { assistant, switching, team }

class _DemoPageState extends State<DemoPage> {
  static final _light = DemoTheme.light;
  static final _dark = DemoTheme.dark;

  var _take = 0;
  var _stage = _Stage.assistant;
  var _endCard = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _timer?.cancel();
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || !HardwareKeyboard.instance.isMetaPressed) {
      return false;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.keyR:
        _timer?.cancel();
        setState(() {
          _take++;
          _stage = _Stage.assistant;
          _endCard = false;
        });
      case LogicalKeyboardKey.keyT:
        if (_stage == _Stage.assistant) _switch();
      case LogicalKeyboardKey.keyE:
        setState(() => _endCard = !_endCard);
      default:
        return false;
    }
    return true;
  }

  /// The assistant's pieces leave, newest first, while the colors turn;
  /// the team chat builds itself in over the tail of it.
  void _switch() {
    setState(() => _stage = _Stage.switching);
    _timer = Timer(const Duration(milliseconds: 140), () {
      if (!mounted) return;
      setState(() => _stage = _Stage.team);
      _timer = Timer(const Duration(milliseconds: 800), () {
        if (mounted) setState(() {});
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final team = _stage != _Stage.assistant;
    final showAssistant = _stage != _Stage.team || _assistantStillLeaving;
    // Each chat keeps its own colors while it comes or goes; only the canvas
    // under them turns from light to dark.
    return CoilAdaptiveScope(
      // Pointer sizing, and Enter sends, whatever the platform.
      tier: CoilTier.pointer,
      child: KeyedSubtree(
        key: ValueKey(_take),
        child: DelayedValue(
          value: team ? 1 : 0,
          motion: const Motion.smoothSpring(
            duration: Duration(milliseconds: 600),
          ),
          builder: (context, t, child) => ColoredBox(
            color: Color.lerp(
              _light.colors.background,
              _dark.colors.background,
              t.clamp(0, 1),
            )!,
            child: child,
          ),
          child: Stack(
            children: [
              if (_stage == _Stage.team)
                Positioned.fill(
                  key: const ValueKey('demo.team'),
                  child: CoilTheme(
                    data: _dark,
                    child: TeamPane(
                      onFinale: () => setState(() => _endCard = true),
                    ),
                  ),
                ),
              if (showAssistant)
                Positioned.fill(
                  key: const ValueKey('demo.assistant'),
                  child: CoilTheme(
                    data: _light,
                    child: AssistantPane(leaving: team, onSwitch: _switch),
                  ),
                ),
              Positioned.fill(
                child: CoilTheme(
                  data: team ? _dark : _light,
                  child: Finale(shown: _endCard),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The assistant stays mounted a little after the team chat arrives, so
  /// its last pieces finish leaving.
  bool get _assistantStillLeaving => _timer?.isActive ?? false;
}
