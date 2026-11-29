import 'package:coil/coil.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xFF000000),
  builder: (context, _) => Overlay.wrap(
    child: CoilTheme(
      data: CoilThemeData.light.copyWith(
        tier: CoilTier.pointer,
        typography: CoilTypography.allo(),
      ),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 360, child: child),
      ),
    ),
  ),
);

/// Weight steps of 2.5 kg from 20 to 120.
final _weights = [for (var w = 20.0; w <= 120; w += 2.5) w];

/// A weight and a reps stepper; holding the weight replaces both with a
/// full-width weight slider driven by the scrub.
class _SetLogger extends StatefulWidget {
  const _SetLogger({this.grow = false});

  /// Whether the slider grows from half the row to all of it, as the
  /// stepper makes room, instead of taking it at once.
  final bool grow;

  @override
  State<_SetLogger> createState() => _SetLoggerState();
}

class _SetLoggerState extends State<_SetLogger> {
  double weight = 60;
  double reps = 8;
  bool scrubbing = false;
  final log = <String>[];

  @override
  Widget build(BuildContext context) => CoilScrubScope(
    child: Builder(
      builder: (context) => scrubbing
          ? Align(
              alignment: Alignment.centerLeft,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: widget.grow ? 0.5 : 1, end: 1),
                duration: const Duration(milliseconds: 300),
                builder: (context, f, child) =>
                    FractionallySizedBox(widthFactor: f, child: child),
                child: CoilSlider(
                  semanticLabel: 'Weight',
                  min: 20,
                  max: 120,
                  steps: _weights,
                  value: weight,
                  onChanged: (v) => setState(() => weight = v),
                  onChangeEnd: (v) => log.add('end $v'),
                  scrub: CoilScrubScope.of(context),
                ),
              ),
            )
          : Row(
              children: [
                Expanded(
                  child: CoilScrubSource(
                    onScrubStart: () => setState(() {
                      log.add('start');
                      scrubbing = true;
                    }),
                    onScrubEnd: () => setState(() => scrubbing = false),
                    child: CoilStepper(
                      semanticLabel: 'Weight',
                      steps: _weights,
                      value: weight,
                      onChanged: (v) => setState(() => weight = v),
                    ),
                  ),
                ),
                Expanded(
                  child: CoilStepper(
                    semanticLabel: 'Reps',
                    min: 1,
                    value: reps,
                    onChanged: (v) => setState(() => reps = v),
                  ),
                ),
              ],
            ),
    ),
  );
}

void main() {
  test('next values snap onto the steps from a value between them', () {
    double? next(double v, int dir, {double? min, double? max}) =>
        CoilStepper.nextValue(v, dir, min: min, max: max, step: 2.5);
    // On a step: a whole step.
    expect(next(60, 1), 62.5);
    expect(next(60, -1), 57.5);
    // Between steps: the nearest step that way.
    expect(next(61, 1), 62.5);
    expect(next(61, -1), 60);
    // Counted from min, not from 0.
    expect(CoilStepper.nextValue(1, 1, min: 1, step: 2), 3);
    // Float noise isn't a value between steps.
    expect(CoilStepper.nextValue(0.1 + 0.2, 1, step: 0.1), 0.4);
    // The ends: a value past them goes to the end, at the end there is none.
    expect(next(119, 1, max: 120), 120);
    expect(next(120, 1, max: 120), isNull);
    expect(next(0, -1, min: 0), isNull);
    // A step list at any spacing.
    expect(
      CoilStepper.nextValue(7, 1, steps: [10, 5, 20]),
      10,
    );
    expect(CoilStepper.nextValue(20, 1, steps: [5, 10, 20]), isNull);
  });

  testWidgets('typing keeps any value, and plus goes on to the next step', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const _SetLogger()));
    final state = tester.state<_SetLoggerState>(find.byType(_SetLogger));

    await tester.tap(find.text('60'));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), '61,25');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(state.weight, 61.25, reason: 'an off-step value is kept');

    await tester.tap(find.bySemanticsLabel('Increase Weight'));
    await tester.pump();
    expect(state.weight, 62.5, reason: 'plus snaps to the next step');
    await tester.tap(find.bySemanticsLabel('Decrease Weight'));
    await tester.pump();
    expect(state.weight, 60);

    // Escape leaves the value as it was.
    await tester.tap(find.text('60'));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), '99');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(state.weight, 60);

    // Typed values stay within min.
    await tester.tap(find.text('8'));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), '-3');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(state.reps, 1);
  });

  testWidgets('in a field, the label opens the number for typing', (
    tester,
  ) async {
    var weight = 60.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => CoilField(
            label: const Text('Weight'),
            child: CoilStepper(
              value: weight,
              step: 2.5,
              onChanged: (v) => setState(() => weight = v),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Weight'));
    await tester.pump();
    await tester.pump();
    await tester.enterText(find.byType(EditableText), '64');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(weight, 64);
  });

  testWidgets('holding the stepper scrubs it from where it is, in a list', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      _app(
        SizedBox(
          height: 400,
          child: ListView(
            controller: scroll,
            children: const [
              SizedBox(height: 100),
              _SetLogger(),
              SizedBox(height: 1000),
            ],
          ),
        ),
      ),
    );
    final state = tester.state<_SetLoggerState>(find.byType(_SetLogger));
    final at = tester.getCenter(find.text('60'));

    final finger = await tester.startGesture(at);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    expect(state.log, ['start']);
    expect(find.byType(CoilSlider), findsOneWidget);
    expect(find.byType(CoilStepper), findsNothing);
    // The slider takes over under a still finger: nothing changes until it
    // moves, wherever the value sits on the new track.
    await tester.pumpAndSettle();
    expect(state.weight, 60);

    // The full track (360) covers 20..120 kg: 36 px is 10 kg, 4 steps.
    // Down and sideways: the list doesn't scroll, the hold has the pointer.
    await finger.moveBy(const Offset(18, 30));
    await tester.pump();
    await finger.moveBy(const Offset(18, 30));
    await tester.pump();
    expect(state.weight, 70);
    expect(scroll.offset, 0);

    // Back past the start, then past the low end: the value holds at 20 and
    // moves again as soon as the finger comes back.
    await finger.moveBy(const Offset(-400, 0));
    await tester.pump();
    expect(state.weight, 20);
    await finger.moveBy(const Offset(9, 0));
    await tester.pump();
    expect(state.weight, 22.5);

    await finger.up();
    await tester.pump();
    expect(state.scrubbing, isFalse);
    expect(state.log.last, 'end 22.5');
    expect(find.byType(CoilStepper), findsNWidgets(2));
  });

  testWidgets('a quick tap on plus still steps; a hold on it scrubs instead', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const _SetLogger()));
    final state = tester.state<_SetLoggerState>(find.byType(_SetLogger));
    final plus = find.bySemanticsLabel('Increase Weight');

    await tester.tap(plus);
    await tester.pump();
    expect(state.weight, 62.5);

    final finger = await tester.startGesture(tester.getCenter(plus));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await finger.up();
    await tester.pump();
    expect(state.weight, 62.5, reason: 'the held button does not fire');
    expect(state.log, ['start', 'end 62.5']);
  });

  testWidgets('a sideways drag scrubs at once, counting the travel that '
      'started it', (tester) async {
    await tester.pumpWidget(_app(const _SetLogger()));
    final state = tester.state<_SetLoggerState>(find.byType(_SetLogger));

    final finger = await tester.startGesture(tester.getCenter(find.text('60')));
    await finger.moveBy(const Offset(10, 0));
    await tester.pump();
    expect(state.log, isEmpty, reason: 'within the slop, nothing yet');
    // Past the slop: a scrub, with no wait. The scope (360) spans 20..120 kg,
    // so the 20 px travelled so far is 5.6 kg, the nearest step 65.
    await finger.moveBy(const Offset(10, 0));
    await tester.pump();
    expect(state.log, ['start']);
    await tester.pump();
    expect(state.weight, 65);
    await finger.moveBy(const Offset(16, 0));
    await tester.pump();
    expect(state.weight, 70, reason: '36 px is 10 kg');
    await finger.up();
    await tester.pump();
    expect(state.log.last, 'end 70.0');
  });

  testWidgets('a slider growing into the scope keeps pace with the finger', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const _SetLogger(grow: true)));
    final state = tester.state<_SetLoggerState>(find.byType(_SetLogger));

    final finger = await tester.startGesture(tester.getCenter(find.text('60')));
    await finger.moveBy(const Offset(20, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    // Half grown: the travel still counts against the full width, 36 px for
    // 10 kg, not against the half-width track it has now.
    expect(tester.getSize(find.byType(CoilSlider)).width, lessThan(300));
    await finger.moveBy(const Offset(16, 0));
    await tester.pump();
    expect(state.weight, 70);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a drag in a number being typed selects, and does not scrub', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const _SetLogger()));
    final state = tester.state<_SetLoggerState>(find.byType(_SetLogger));

    await tester.tap(find.text('60'));
    await tester.pump();
    expect(find.byType(EditableText), findsOneWidget);
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(EditableText)),
    );
    await finger.moveBy(const Offset(40, 0));
    await tester.pump();
    await finger.up();
    await tester.pump();
    expect(state.log, isEmpty);
    expect(find.byType(CoilSlider), findsNothing);
  });

  testWidgets('a relative slider leaves the value on a press and drags it', (
    tester,
  ) async {
    var value = 50.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => CoilSlider(
            semanticLabel: 'Volume',
            max: 100,
            drag: CoilSliderDrag.relative,
            value: value,
            onChanged: (v) => setState(() => value = v),
          ),
        ),
      ),
    );
    final slider = find.byType(CoilSlider);
    await tester.tapAt(tester.getTopLeft(slider) + const Offset(20, 10));
    await tester.pump();
    expect(value, 50, reason: 'a tap does not jump');

    final finger = await tester.startGesture(
      tester.getTopLeft(slider) + const Offset(20, 10),
      kind: PointerDeviceKind.mouse,
    );
    await finger.moveBy(const Offset(40, 0));
    await finger.moveBy(const Offset(50, 0));
    await tester.pump();
    await finger.up();
    expect(value, closeTo(75, 4), reason: 'a quarter of the track');
  });
}
