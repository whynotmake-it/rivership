import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';

const _viewport = Size(390, 800);

class _Scene {
  _Scene({
    required this.heights,
    this.pinnedId,
    this.keyboard = 0,
    this.followBottom = false,
  });

  /// Heights by item id (`m0`, `m1`, ...), oldest first.
  List<double> heights;
  Object? pinnedId;
  double keyboard;
  bool followBottom;

  _Scene copy() => _Scene(
    heights: List.of(heights),
    pinnedId: pinnedId,
    keyboard: keyboard,
    followBottom: followBottom,
  );
}

class _Harness {
  _Harness(this.tester, this.controller, this._scene);

  final WidgetTester tester;
  final TurnScrollController controller;
  final ValueNotifier<_Scene> _scene;

  _Scene get scene => _scene.value;

  void update(void Function(_Scene s) mutate) {
    final next = scene.copy();
    mutate(next);
    _scene.value = next;
  }

  double get distanceFromBottom =>
      controller.position.maxScrollExtent - controller.position.pixels;

  double top(String id) =>
      tester.getTopLeft(find.byKey(ValueKey('box:$id'))).dy -
      tester.getTopLeft(find.byType(TurnScrollView)).dy;
}

Future<_Harness> _pump(
  WidgetTester tester,
  _Scene initial, {
  Motion motion = const Motion.instant(),
  bool shiftWithBottomEdge = false,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = _viewport;
  addTearDown(tester.view.reset);
  final controller = TurnScrollController();
  final scene = ValueNotifier(initial);
  addTearDown(() {
    controller.dispose();
    scene.dispose();
  });
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: ValueListenableBuilder<_Scene>(
        valueListenable: scene,
        builder: (context, s, _) => MediaQuery(
          data: MediaQueryData(
            size: _viewport,
            viewInsets: EdgeInsets.only(bottom: s.keyboard),
          ),
          child: TurnScrollView(
            controller: controller,
            itemCount: s.heights.length,
            itemId: (i) => 'm$i',
            pinnedId: s.pinnedId,
            followBottom: s.followBottom,
            shiftWithBottomEdge: shiftWithBottomEdge,
            autoScrollMotion: motion,
            padding: const EdgeInsets.fromLTRB(16, 40, 16, 20),
            itemSpacing: 12,
            itemBuilder: (context, i) => SizedBox(
              key: ValueKey('box:m$i'),
              height: s.heights[i],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(tester, controller, scene);
}

Future<void> _userDrag(WidgetTester tester, double dy) async {
  await tester.drag(find.byType(TurnScrollView), Offset(0, dy));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'followBottom keeps the bottom in view as content grows or shrinks until '
    'the user scrolls away, and re-arms when they come back',
    (tester) async {
      final h = await _pump(
        tester,
        _Scene(heights: List.filled(30, 80), followBottom: true),
      );
      expect(h.distanceFromBottom, closeTo(0, 1));

      // A new item, an embed growing, then shrinking: always at the bottom.
      h.update((s) => s.heights.add(120));
      await tester.pump();
      expect(h.distanceFromBottom, closeTo(0, 1));
      h.update((s) => s.heights[s.heights.length - 1] = 400);
      await tester.pump();
      expect(h.distanceFromBottom, closeTo(0, 1));
      h.update((s) => s.heights[s.heights.length - 1] = 40);
      await tester.pump();
      expect(h.distanceFromBottom, closeTo(0, 1));

      // The user scrolls up to read: new content must not drag them down.
      await _userDrag(tester, 300);
      final reading = h.controller.position.pixels;
      expect(h.distanceFromBottom, greaterThan(100));
      h.update((s) => s.heights.add(200));
      await tester.pumpAndSettle();
      expect(h.controller.position.pixels, closeTo(reading, 1));

      // Back at the bottom by hand: following again.
      await _userDrag(tester, -2000);
      expect(h.distanceFromBottom, closeTo(0, 1));
      h.update((s) => s.heights.add(150));
      await tester.pump();
      expect(h.distanceFromBottom, closeTo(0, 1));
    },
  );

  testWidgets(
    'a mouse wheel scrolling up releases followBottom while the last message '
    'keeps growing',
    (tester) async {
      final h = await _pump(
        tester,
        _Scene(heights: List.filled(30, 80), followBottom: true),
      );
      expect(h.distanceFromBottom, closeTo(0, 1));

      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(find.byType(TurnScrollView))),
      );
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -300)));
      await tester.pump();
      final reading = h.controller.position.pixels;
      expect(h.distanceFromBottom, greaterThan(100));

      // A reply streams in below: the wheel let go, so the view stays put.
      for (var i = 0; i < 10; i++) {
        h.update((s) => s.heights[s.heights.length - 1] += 40);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      expect(h.controller.position.pixels, closeTo(reading, 1));
    },
  );

  testWidgets(
    'without followBottom, growth at the bottom leaves the offset alone',
    (tester) async {
      final h = await _pump(tester, _Scene(heights: List.filled(30, 80)));
      final before = h.controller.position.pixels;
      h.update((s) => s.heights.add(300));
      await tester.pumpAndSettle();
      expect(h.controller.position.pixels, closeTo(before, 1));
      expect(h.distanceFromBottom, greaterThan(100));
    },
  );

  testWidgets(
    'closing the keyboard at the bottom of a pinned turn does not move the '
    'viewport, even after the user dragged and released the pin',
    (tester) async {
      final h = await _pump(
        tester,
        _Scene(
          heights: [...List.filled(8, 90), 44, 30],
          pinnedId: 'm8',
          keyboard: 300,
        ),
      );
      final prompt = h.top('m8');
      await _userDrag(tester, -20);
      expect(h.controller.isPinActive.value, isFalse);
      expect(h.distanceFromBottom, closeTo(0, 1));
      final before = h.top('m8');
      expect(before, closeTo(prompt, 1));

      for (final inset in [220.0, 140.0, 60.0, 0.0]) {
        h.update((s) => s.keyboard = inset);
        await tester.pump(const Duration(milliseconds: 16));
        expect(h.top('m8'), closeTo(before, 1), reason: 'inset $inset');
      }
      await tester.pumpAndSettle();
      expect(h.top('m8'), closeTo(before, 1));
      expect(h.distanceFromBottom, closeTo(0, 1));
    },
  );

  testWidgets(
    'a pinned prompt holds its place when an earlier item grows after the '
    'pin flight settled',
    (tester) async {
      final h = await _pump(
        tester,
        _Scene(heights: [80, 80, 44, 30], pinnedId: 'm2'),
      );
      final settled = h.top('m2');
      h.update((s) => s.heights[0] = 260);
      await tester.pumpAndSettle();
      expect(h.top('m2'), closeTo(settled, 1));
      expect(h.controller.isPinActive.value, isTrue);
    },
  );

  testWidgets(
    'scrollToBottom lands above a keyboard that is still opening',
    (tester) async {
      final h = await _pump(
        tester,
        _Scene(heights: List.filled(40, 80)),
        motion: const CupertinoMotion.smooth(),
      );
      await tester.drag(find.byType(TurnScrollView), const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(h.distanceFromBottom, greaterThan(400));

      final flight = h.controller.scrollToBottom();
      unawaited(flight);
      // The keyboard slides in over the next frames while the flight runs.
      for (var i = 1; i <= 12; i++) {
        h.update((s) => s.keyboard = 300.0 * i / 12);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      expect(h.distanceFromBottom, closeTo(0, 1));
      // The last item rests above the keyboard.
      final lastBottom = h.top('m39') + 80;
      expect(lastBottom, lessThanOrEqualTo(_viewport.height - 300 + 1));
    },
  );

  testWidgets(
    'a message sent while the keyboard closes flies to the bottom without '
    'leaving a gap above the composer, and a reply mid-flight still lands',
    (tester) async {
      final h = await _pump(
        tester,
        _Scene(heights: List.filled(40, 80), keyboard: 300),
        motion: const CupertinoMotion.smooth(),
      );
      expect(h.distanceFromBottom, closeTo(0, 1));

      void scrollToBottomNextFrame() =>
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => unawaited(h.controller.scrollToBottom()),
          );

      // Send: the message is appended, the app scrolls to it and the keyboard
      // starts to close, all at once.
      h.update((s) => s.heights.add(80));
      scrollToBottomNextFrame();
      for (var frame = 1; frame <= 30; frame++) {
        h.update((s) => s.keyboard = (300.0 - frame * 30).clamp(0, 300));
        if (frame == 5) {
          // A reply arrives while the flight and the keyboard are moving.
          final following = !h.controller.isAwayFromBottom.value;
          h.update((s) => s.heights.add(80));
          if (following) scrollToBottomNextFrame();
        }
        await tester.pump(const Duration(milliseconds: 16));
        // Never scrolled past the bottom: no blank gap under the last message.
        expect(h.distanceFromBottom, greaterThan(-1), reason: 'frame $frame');
      }
      await tester.pumpAndSettle();
      expect(h.distanceFromBottom, closeTo(0, 1));
      // The reply is on screen, above the bottom edge.
      expect(h.top('m41') + 80, lessThanOrEqualTo(_viewport.height + 1));
    },
  );

  testWidgets(
    'an app jumpTo while followBottom is armed stays where the app put it',
    (tester) async {
      final h = await _pump(
        tester,
        _Scene(heights: List.filled(30, 150), followBottom: true),
      );
      expect(h.distanceFromBottom, closeTo(0, 1));

      h.controller.jumpTo(h.controller.position.pixels - 700);
      await tester.pump();
      final before = h.top('m24');
      final pixels = h.controller.position.pixels;

      h.update((s) => s.heights.add(150));
      await tester.pumpAndSettle();
      expect(h.controller.position.pixels, closeTo(pixels, 1));
      expect(h.top('m24'), closeTo(before, 1));
      expect(h.distanceFromBottom, greaterThan(100));

      // Jumping back to the bottom by hand follows again.
      h.controller.jumpTo(h.controller.position.maxScrollExtent);
      await tester.pump();
      h.update((s) => s.heights.add(150));
      await tester.pump();
      expect(h.distanceFromBottom, closeTo(0, 1));
    },
  );

  testWidgets(
    'with followBottom, a pinned prompt holds its place while the reply fits, '
    'then the view springs after the reply once it outgrows the screen, and '
    'lets go when the user scrolls',
    (tester) async {
      final h = await _pump(
        tester,
        _Scene(heights: List.filled(20, 80), followBottom: true),
        motion: const CupertinoMotion.smooth(),
      );

      // Send: a prompt and an empty reply, the prompt pinned.
      h.update(
        (s) => s
          ..heights.addAll([44, 20])
          ..pinnedId = 'm20',
      );
      await tester.pumpAndSettle();
      final pinned = h.top('m20');
      expect(h.controller.isPinActive.value, isTrue);

      // The reply streams in. While it fits, the prompt stays put.
      Future<void> stream(double to) async {
        while (h.scene.heights[21] < to) {
          h.update((s) => s.heights[21] += 12);
          await tester.pump(const Duration(milliseconds: 16));
        }
      }

      await stream(300);
      await tester.pumpAndSettle();
      expect(h.top('m20'), closeTo(pinned, 1));

      // It outgrows the screen: the view follows it, without a jump on any
      // frame bigger than the growth itself.
      var lastPixels = h.controller.position.pixels;
      while (h.scene.heights[21] < 1400) {
        h.update((s) => s.heights[21] += 12);
        await tester.pump(const Duration(milliseconds: 16));
        final pixels = h.controller.position.pixels;
        expect(pixels, greaterThanOrEqualTo(lastPixels - 0.5));
        lastPixels = pixels;
      }
      await tester.pumpAndSettle();
      expect(h.distanceFromBottom, closeTo(0, 1));
      final prompt = find.byKey(const ValueKey('box:m20'));
      expect(
        prompt.evaluate().isEmpty || h.top('m20') < 0,
        isTrue,
        reason: 'the prompt scrolled off the top',
      );

      // The user scrolls up to read: the reply no longer pulls them down.
      await _userDrag(tester, 300);
      final reading = h.controller.position.pixels;
      await stream(1600);
      await tester.pumpAndSettle();
      expect(h.controller.position.pixels, closeTo(reading, 1));
    },
  );

  testWidgets(
    'with followBottom, a reply that outgrows the screen while the pin is '
    'still flying lands at the bottom',
    (tester) async {
      final h = await _pump(
        tester,
        _Scene(heights: List.filled(20, 80), followBottom: true),
        motion: const CupertinoMotion.smooth(),
      );
      h.update(
        (s) => s
          ..heights.addAll([44, 20])
          ..pinnedId = 'm20',
      );
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(h.controller.isAutoScrolling.value, isTrue);
      // A long answer arrives in one go, mid-flight.
      h.update((s) => s.heights[21] = 2000);
      await tester.pumpAndSettle();
      expect(h.distanceFromBottom, closeTo(0, 1));
    },
  );

  testWidgets(
    'a fling keeps coasting while the keyboard opens under it',
    (tester) async {
      // Where a fling from the bottom comes to rest, with and without the
      // keyboard opening while it coasts.
      Future<double> flingAndRest({required bool openKeyboard}) async {
        // A chat that keeps its messages above the keyboard.
        final h = await _pump(
          tester,
          _Scene(heights: List.filled(200, 80)),
          shiftWithBottomEdge: true,
        );
        final start = h.controller.position.pixels;
        await tester.fling(
          find.byType(TurnScrollView),
          const Offset(0, 300),
          2000,
        );
        await tester.pump(const Duration(milliseconds: 16));
        var shift = 0.0;
        if (openKeyboard) {
          for (var frame = 1; frame <= 12; frame++) {
            final before = h.scene.keyboard;
            h.update((s) => s.keyboard = 300.0 * frame / 12);
            shift += h.scene.keyboard - before;
            await tester.pump(const Duration(milliseconds: 16));
          }
          expect(
            h.controller.position.isScrollingNotifier.value,
            isTrue,
            reason: 'the fling stopped when the keyboard moved',
          );
        }
        await tester.pumpAndSettle();
        // How far the fling carried the content, without the keyboard's part.
        final travel = start - (h.controller.position.pixels - shift);
        await tester.pumpWidget(const SizedBox.shrink());
        return travel;
      }

      final undisturbed = await flingAndRest(openKeyboard: false);
      expect(undisturbed, greaterThan(500));
      final withKeyboard = await flingAndRest(openKeyboard: true);
      expect(withKeyboard, closeTo(undisturbed, undisturbed * 0.05));
    },
  );

  testWidgets(
    'at the bottom, a keyboard opening while the last message grows, in the '
    'same frame, keeps the bottom in view',
    (tester) async {
      final h = await _pump(
        tester,
        _Scene(heights: List.filled(30, 80)),
        shiftWithBottomEdge: true,
      );
      h.update(
        (s) => s
          ..keyboard = 300
          ..heights[29] = 200,
      );
      await tester.pump();
      expect(h.distanceFromBottom, closeTo(0, 1));
    },
  );

  testWidgets(
    'a pinned prompt holds its place when the reply before it grows by more '
    'than a screen in one frame',
    (tester) async {
      final h = await _pump(
        tester,
        _Scene(heights: [60, 60, 60, 60, 60, 200, 44, 20], pinnedId: 'm6'),
      );
      final pinned = h.top('m6');
      h.update((s) => s.heights[5] = 2200);
      await tester.pumpAndSettle();
      expect(h.top('m6'), closeTo(pinned, 1));
    },
  );
}
