// Screenshots and a video of the stepper for reviews, written to
// `.snaptest/`. Off by default; run with:
//   flutter test test/stepper_media_test.dart --dart-define=SCREENSHOTS=true
import 'package:coil/coil.dart';
import 'package:coil_example/src/pages/components/stepper_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaptest/snaptest.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');

Widget _card(CoilThemeData theme, {Widget child = const SetLoggerDemo()}) =>
    WidgetsApp(
      color: const Color(0xFF000000),
      debugShowCheckedModeBanner: false,
      builder: (context, _) => Overlay.wrap(
        child: CoilTheme(
          data: theme.copyWith(
            tier: CoilTier.touch,
            typography: CoilTypography.inter(),
          ),
          child: Builder(
            builder: (context) => ColoredBox(
              color: CoilTheme.of(context).colors.background,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                // A scope for Tab to move through, as a navigator gives.
                child: FocusScope(
                  autofocus: true,
                  child: Align(alignment: Alignment.topCenter, child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );

Future<void> _frames(WidgetTester tester, Duration total) async {
  const frame = Duration(milliseconds: 16);
  for (var t = Duration.zero; t < total; t += frame) {
    await tester.pump(frame);
  }
}

void main() {
  setUp(() {
    // Fresh keyboard-or-pointer tracking, so each test's Tab shows the ring.
    CoilInputModality.debugReset();
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
      ..physicalSize = const Size(390 * 3, 140 * 3)
      ..devicePixelRatio = 3;
  });
  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
      ..resetPhysicalSize()
      ..resetDevicePixelRatio();
  });

  for (final (name, theme) in [
    ('light', CoilThemeData.light),
    ('dark', CoilThemeData.dark),
  ]) {
    testWidgets('stepper screenshots $name', skip: !_enabled, (tester) async {
      await tester.pumpWidget(_card(theme));
      await tester.pumpAndSettle();
      await snap(name: 'stepper_${name}_rest');

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await snap(name: 'stepper_${name}_focused');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();

      await tester.tap(find.text('60 kg'));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), '61.25');
      await tester.pumpAndSettle();
      await snap(name: 'stepper_${name}_typing');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      final finger = await tester.startGesture(
        tester.getCenter(find.text('61.25 kg')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      await finger.moveBy(const Offset(60, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await snap(name: 'stepper_${name}_scrubbing');
      await finger.up();
      await tester.pumpAndSettle();
    });
  }

  for (final (name, theme) in [
    ('light', CoilThemeData.light),
    ('dark', CoilThemeData.dark),
  ]) {
    testWidgets('stepper variants $name', skip: !_enabled, (tester) async {
      tester.view.physicalSize = const Size(420 * 3, 560 * 3);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        _card(theme, child: const StepperVariantsGallery()),
      );
      await tester.pumpAndSettle();
      await snap(name: 'stepper_variants_$name');
    });
  }

  testWidgets('stepper video', skip: !_enabled, (tester) async {
    await tester.pumpWidget(_card(CoilThemeData.light));
    await tester.pumpAndSettle();
    final recording = await snap.recordVideo(
      name: 'stepper_hold_to_scrub',
      settings: const SnapVideoSettings(
        timing: VideoTiming.smooth,
        encoding: VideoEncoding.gif(),
        frameRate: 30,
        minimumPointerDuration: Duration(milliseconds: 250),
        finalHold: Duration(milliseconds: 800),
      ),
    );
    await _frames(tester, const Duration(milliseconds: 500));

    // Type an off-step value, then plus snaps on to the next step.
    await tester.tap(find.text('60 kg'));
    await _frames(tester, const Duration(milliseconds: 300));
    await tester.enterText(find.byType(EditableText), '61.25');
    await _frames(tester, const Duration(milliseconds: 600));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _frames(tester, const Duration(milliseconds: 500));
    await tester.tap(find.bySemanticsLabel('Increase Weight'));
    await _frames(tester, const Duration(milliseconds: 700));

    // Hold: the reps make room and the weight becomes a slider, still.
    final finger = await tester.startGesture(
      tester.getCenter(find.text('62.5 kg')),
    );
    await _frames(tester, kLongPressTimeout + const Duration(milliseconds: 50));
    await _frames(tester, const Duration(milliseconds: 700));

    // Drag right, then back left past where it started.
    for (var i = 0; i < 30; i++) {
      await finger.moveBy(const Offset(3, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await _frames(tester, const Duration(milliseconds: 300));
    for (var i = 0; i < 45; i++) {
      await finger.moveBy(const Offset(-3, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await _frames(tester, const Duration(milliseconds: 400));
    await finger.up();
    await _frames(tester, const Duration(milliseconds: 900));
    await recording.stop();
  });
}
