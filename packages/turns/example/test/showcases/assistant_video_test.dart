import 'dart:io';

import 'package:coil/coil.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaptest/snaptest.dart';
import 'package:turns_example/src/showcases/assistant_showcase.dart';

/// Video recordings are gated behind `RECORD_VIDEOS=1` so normal `melos test`
/// stays fast. Run:
///
/// ```sh
/// RECORD_VIDEOS=1 flutter test test/showcases/assistant_video_test.dart
/// ```
final bool _recordVideos = Platform.environment['RECORD_VIDEOS'] == '1';

const _videoSettings = SnapVideoSettings(
  frameRate: 30,
  timing: VideoTiming.smooth,
  encoding: VideoEncoding.h264(crf: 18),
  includeDeviceFrame: true,
  renderShadows: true,
  overlay: SnapPointerOverlay.builder,
  minimumPointerDuration: Duration(milliseconds: 160),
  finalHold: Duration(milliseconds: 600),
  pathPrefix: '.snaptest/recordings',
);

Widget _buildPhoneDemoHost({
  required Widget child,
  required bool padSafeArea,
}) {
  final baseTheme = CoilThemeData.light.copyWith(
    typography: CoilTypography.allo(),
  );

  return WidgetsApp(
    color: baseTheme.colors.brand,
    debugShowCheckedModeBanner: false,
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
    home: CoilTheme(
      data: baseTheme,
      child: CoilAdaptiveScope(
        tier: CoilTier.touch,
        child: Builder(
          builder: (context) {
            final colors = CoilTheme.of(context).colors;
            final text = CoilTheme.textOf(context);
            var body = child;
            if (padSafeArea) {
              final padding = MediaQuery.paddingOf(context);
              body = Column(
                children: [
                  ColoredBox(
                    color: colors.surfaces[1],
                    child: SizedBox(
                      height: padding.top,
                      width: double.infinity,
                    ),
                  ),
                  Expanded(
                    child: MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      removeBottom: true,
                      child: child,
                    ),
                  ),
                  ColoredBox(
                    color: colors.background,
                    child: SizedBox(
                      height: padding.bottom,
                      width: double.infinity,
                    ),
                  ),
                ],
              );
            }
            return ColoredBox(
              color: colors.background,
              child: DefaultTextStyle(style: text.body, child: body),
            );
          },
        ),
      ),
    ),
  );
}

/// Advances fake time in small increments so Motor springs, timers, and
/// streaming tokens animate smoothly at the recording frame rate.
Future<void> _pumpSmooth(
  WidgetTester tester,
  Duration total, {
  Duration step = const Duration(milliseconds: 33),
}) async {
  var remaining = total;
  while (remaining > Duration.zero) {
    final slice = remaining < step ? remaining : step;
    await tester.pump(slice);
    remaining -= slice;
  }
}

/// Taps [finder] with a realistic touch-down hold so [SnapPointerOverlay]
/// renders a clear touch indicator.
Future<void> _smoothTap(WidgetTester tester, Finder finder) async {
  final center = tester.getCenter(finder);
  final gesture = await tester.startGesture(center);
  await tester.pump(const Duration(milliseconds: 90));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 50));
}

/// Drags incrementally with an ease-in-out profile at 16ms intervals so
/// `snap.recordVideo` captures smooth finger motion rather than a 1-frame jump.
Future<void> _smoothDrag(
  WidgetTester tester, {
  required Offset start,
  required Offset totalDelta,
  int steps = 28,
  Duration stepDuration = const Duration(milliseconds: 16),
  Duration holdBeforeRelease = const Duration(milliseconds: 48),
}) async {
  final gesture = await tester.startGesture(start);
  await tester.pump(const Duration(milliseconds: 32));
  var previousFraction = 0.0;
  for (var i = 1; i <= steps; i++) {
    final eased = Curves.easeInOutCubic.transform(i / steps);
    final deltaFraction = eased - previousFraction;
    previousFraction = eased;
    await gesture.moveBy(totalDelta * deltaFraction);
    await tester.pump(stepDuration);
  }
  if (holdBeforeRelease > Duration.zero) {
    await tester.pump(holdBeforeRelease);
  }
  await gesture.up();
  await tester.pump(stepDuration);
}

/// Types [text] into the composer a few letters at a time.
Future<void> _type(WidgetTester tester, String text) async {
  for (var end = 3; end < text.length + 3; end += 3) {
    tester.testTextInput.enterText(
      text.substring(0, end.clamp(0, text.length)),
    );
    await _pumpSmooth(tester, const Duration(milliseconds: 33));
  }
}

/// Types a prompt and sends it: its words fly from the composer into the
/// bubble, which grows around them. [slowdown] stretches the flight.
Future<void> _recordPromptFlight(
  WidgetTester tester, {
  required String name,
  double slowdown = 1,
}) async {
  await tester.pumpWidget(
    _buildPhoneDemoHost(padSafeArea: true, child: const AssistantShowcase()),
  );
  await _pumpSmooth(tester, const Duration(milliseconds: 500));

  final recording = await snap.recordVideo(
    name: name,
    settings: _videoSettings,
  );
  await _smoothTap(tester, find.bySemanticsLabel('Ask anything'));
  await _pumpSmooth(tester, const Duration(milliseconds: 300));
  await _type(
    tester,
    'Plan a slow Saturday in Lisbon: good coffee, a long lunch, and '
    'somewhere to watch the sunset',
  );
  await _pumpSmooth(tester, const Duration(milliseconds: 500));

  timeDilation = slowdown;
  addTearDown(() => timeDilation = 1);
  await _smoothTap(tester, find.byKey(const ValueKey('send')));
  await _pumpSmooth(tester, Duration(milliseconds: (900 * slowdown).round()));
  timeDilation = 1;
  await _pumpSmooth(tester, const Duration(milliseconds: 1200));

  final mp4 = await recording.stop();
  expect(mp4.existsSync(), isTrue);
  await tester.pumpWidget(const SizedBox.shrink());
}

void main() {
  snapTest(
    'record ai_prompt_flight video',
    devices: {Devices.ios.iPhone16Pro},
    skip: !_recordVideos,
    timeout: const Timeout(Duration(minutes: 4)),
    (tester) => _recordPromptFlight(tester, name: 'ai_prompt_flight'),
  );

  snapTest(
    'record ai_prompt_flight_slow video',
    devices: {Devices.ios.iPhone16Pro},
    skip: !_recordVideos,
    timeout: const Timeout(Duration(minutes: 4)),
    (tester) => _recordPromptFlight(
      tester,
      name: 'ai_prompt_flight_slow',
      slowdown: 5,
    ),
  );

  snapTest(
    'record ai_turn_pin video',
    devices: {Devices.ios.iPhone16Pro},
    skip: !_recordVideos,
    timeout: const Timeout(Duration(minutes: 4)),
    (tester) async {
      await tester.pumpWidget(
        _buildPhoneDemoHost(
          padSafeArea: true,
          child: const AssistantShowcase(),
        ),
      );
      await _pumpSmooth(tester, const Duration(milliseconds: 500));

      final recording = await snap.recordVideo(
        name: 'ai_turn_pin',
        settings: _videoSettings,
      );

      // Pause briefly on initial transcript.
      await _pumpSmooth(tester, const Duration(milliseconds: 350));

      // Send the long trip plan: the prompt springs to the top and rests
      // there while the thinking steps and then the markdown stream in.
      await _smoothTap(
        tester,
        find.byKey(const Key('assistant.suggestion.trip')),
      );
      await _pumpSmooth(tester, const Duration(milliseconds: 3000));

      // A drag mid-stream lets go of the reply at once.
      await _smoothDrag(
        tester,
        start: const Offset(200, 320),
        totalDelta: const Offset(0, 320),
        steps: 26,
      );
      await _pumpSmooth(tester, const Duration(milliseconds: 650));

      // Latest brings the streaming reply back.
      final jumpBottom = find.byKey(const Key('assistant.latest'));
      expect(jumpBottom, findsOneWidget);
      await _smoothTap(tester, jumpBottom);
      await _pumpSmooth(tester, const Duration(milliseconds: 1600));

      final mp4 = await recording.stop();
      expect(mp4.existsSync(), isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
