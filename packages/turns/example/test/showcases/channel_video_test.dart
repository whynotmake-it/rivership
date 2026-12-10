import 'dart:io';

import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaptest/snaptest.dart';
import 'package:turns_example/src/showcases/channel/channel_copy.dart';
import 'package:turns_example/src/showcases/channel_showcase.dart';

/// Recording is gated behind `RECORD_VIDEOS=1` so `melos test` stays fast:
///
/// ```sh
/// RECORD_VIDEOS=1 flutter test test/showcases/channel_video_test.dart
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

/// Advances fake time in small steps so springs animate at the recording's
/// frame rate.
Future<void> _pumpSmooth(WidgetTester tester, Duration total) async {
  const step = Duration(milliseconds: 33);
  var remaining = total;
  while (remaining > Duration.zero) {
    final slice = remaining < step ? remaining : step;
    await tester.pump(slice);
    remaining -= slice;
  }
}

/// A tap held long enough for the pointer overlay to show it.
Future<void> _smoothTap(WidgetTester tester, Finder finder) async {
  final gesture = await tester.startGesture(tester.getCenter(finder));
  await tester.pump(const Duration(milliseconds: 90));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 50));
}

/// A drag in small eased steps, so the finger moves smoothly on video.
Future<void> _smoothDrag(
  WidgetTester tester, {
  required Offset start,
  required Offset delta,
  int steps = 30,
}) async {
  final gesture = await tester.startGesture(start);
  await tester.pump(const Duration(milliseconds: 32));
  var done = 0.0;
  for (var i = 1; i <= steps; i++) {
    final eased = Curves.easeInOutCubic.transform(i / steps);
    await gesture.moveBy(delta * (eased - done));
    done = eased;
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 48));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 16));
}

void main() {
  snapTest(
    'record channel_sections video',
    devices: {Devices.ios.iPhone16Pro},
    skip: !_recordVideos,
    timeout: const Timeout(Duration(minutes: 4)),
    (tester) async {
      final theme = CoilThemeData.light.copyWith(
        typography: CoilTypography.allo(),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: theme.colors.brand,
          debugShowCheckedModeBanner: false,
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: CoilTheme(
            data: theme,
            child: CoilAdaptiveScope(
              tier: CoilTier.touch,
              child: Builder(
                builder: (context) => DefaultTextStyle(
                  style: CoilTheme.textOf(context).body,
                  child: const SafeArea(child: ChannelShowcase()),
                ),
              ),
            ),
          ),
        ),
      );
      await _pumpSmooth(tester, const Duration(milliseconds: 600));

      final recording = await snap.recordVideo(
        name: 'channel_sections',
        settings: _videoSettings,
      );
      await _pumpSmooth(tester, const Duration(milliseconds: 500));

      // Back through the days: each day's pill floats at the top and the
      // next one pushes it away, while older pages load above.
      for (var i = 0; i < 2; i++) {
        await _smoothDrag(
          tester,
          start: const Offset(200, 320),
          delta: const Offset(0, 420),
        );
        await _pumpSmooth(tester, const Duration(milliseconds: 300));
      }
      await _pumpSmooth(tester, const Duration(milliseconds: 300));

      // Search the whole history and fly from match to match, months
      // apart.
      await _smoothTap(tester, find.byKey(const Key('channel.search_open')));
      await _pumpSmooth(tester, const Duration(milliseconds: 300));
      final field = find.descendant(
        of: find.byKey(const Key('channel.search')),
        matching: find.byType(EditableText),
      );
      for (final typed in ['l', 'le', 'lea', 'leak']) {
        await tester.enterText(field, typed);
        await _pumpSmooth(tester, const Duration(milliseconds: 120));
      }
      await _pumpSmooth(tester, const Duration(milliseconds: 300));
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await _pumpSmooth(tester, const Duration(milliseconds: 1600));
      for (var i = 0; i < 3; i++) {
        await _smoothTap(tester, find.byKey(const Key('channel.search_older')));
        await _pumpSmooth(tester, const Duration(milliseconds: 1300));
      }
      await _smoothTap(tester, find.byKey(const Key('channel.search_close')));
      await _pumpSmooth(tester, const Duration(milliseconds: 500));

      // The unread pill flies to the New line.
      await _smoothTap(tester, find.byKey(const Key('channel.unread_pill')));
      await _pumpSmooth(tester, const Duration(milliseconds: 1600));

      // And on to the latest message.
      await _smoothTap(tester, find.byKey(const Key('channel.jump_latest')));
      await _pumpSmooth(tester, const Duration(milliseconds: 1200));

      // Ask the team, and everybody answers at once.
      final composer = find.descendant(
        of: find.byKey(const Key('channel.composer')),
        matching: find.byType(EditableText),
      );
      await _smoothTap(tester, composer);
      // Any keys will do: the composer types the question.
      for (var i = 1; i <= teamQuestion.length; i++) {
        await tester.enterText(composer, 'x' * i);
        await _pumpSmooth(tester, const Duration(milliseconds: 33));
      }
      await _pumpSmooth(tester, const Duration(milliseconds: 300));
      await _smoothTap(tester, find.bySemanticsLabel('Send'));
      await _pumpSmooth(tester, const Duration(milliseconds: 4800));

      final mp4 = await recording.stop();
      expect(mp4.existsSync(), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
