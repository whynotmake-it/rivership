// Renders the 4:3 social video of turns, at 1440 × 1080:
//
// RECORD_SHOWCASE=1 flutter test test/showcase/turns_bento_test.dart
//
// The video lands in test/showcase/.snaptest/.
import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaptest/snaptest.dart';
import 'package:turns_example/src/showcase/showcase_parts.dart';
import 'package:turns_example/src/showcase/turns_bento.dart';

final bool _record = Platform.environment['RECORD_SHOWCASE'] == '1';

void main() {
  testWidgets('turns bento', skip: !_record, (tester) async {
    tester.view
      ..physicalSize = TurnsBento.size * TurnsBento.pixelRatio
      ..devicePixelRatio = TurnsBento.pixelRatio;
    addTearDown(tester.view.reset);

    Future<void> hold(int ms) => tester.pump(Duration(milliseconds: ms));

    /// A finger that lands, rests a moment, and lifts.
    Future<void> touch(Finder target) async {
      final finger = await tester.startGesture(tester.getCenter(target));
      await hold(110);
      await finger.up();
    }

    final bento = GlobalKey<TurnsBentoState>();
    await tester.pumpWidget(
      WidgetsApp(
        color: Stage.page,
        debugShowCheckedModeBanner: false,
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: TurnsBento(key: bento),
      ),
    );
    await hold(500);
    final tiles = bento.currentState!;

    final recording = await snap.recordVideo(
      name: 'turns_bento',
      settings: const SnapVideoSettings(
        timing: VideoTiming.smooth,
        encoding: VideoEncoding.h264(crf: 14, preset: 'slow'),
        backgroundColor: Stage.page,
        renderShadows: true,
        overlay: SnapPointerOverlay.builder,
        minimumPointerDuration: Duration(milliseconds: 260),
        finalHold: Duration(milliseconds: 200),
      ),
    );

    // Every tile plays at once, each starting a beat after the last.
    final pin = tiles.pin.currentState!;
    final fly = tiles.fly.currentState!;
    Finder send(Key composer) => find.descendant(
      of: find.byKey(composer),
      matching: find.byKey(const ValueKey('send')),
    );

    await hold(400);
    unawaited(pin.type());
    await hold(300);
    unawaited(tiles.markdown.currentState!.stream());
    await hold(200);
    unawaited(fly.type());
    await hold(500);
    tiles.hold.currentState!.loadAbove();
    await hold(200);
    await touch(send(TurnsBento.pinComposerKey));
    await hold(500);
    await touch(send(TurnsBento.flyComposerKey));
    await hold(600);
    await touch(find.byKey(TurnsBento.quoteKey));
    await hold(900);
    tiles.hold.currentState!.loadBelow();
    await hold(700);
    unawaited(fly.type());
    await hold(800);
    await touch(send(TurnsBento.flyComposerKey));
    await hold(900);
    await touch(find.byKey(TurnsBento.latestKey));
    await hold(2200);

    final file = await recording.stop();
    // ignore: avoid_print
    print('VIDEO ${file.path}');
  });
}
