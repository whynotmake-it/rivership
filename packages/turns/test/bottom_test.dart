import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';

const _viewport = Size(390, 800);

/// A chat whose messages, ids and tail can change from the test.
class _Chat {
  _Chat(this.tester);

  final WidgetTester tester;
  final controller = TurnScrollController();
  final heights = ValueNotifier<List<double>>([]);
  final ids = ValueNotifier<List<String>>([]);
  Widget? tail;

  double get distance =>
      controller.position.maxScrollExtent - controller.position.pixels;

  /// The bottom edge of message [id] on screen.
  double bottomOf(String id) =>
      tester.getRect(find.byKey(ValueKey('box:$id'))).bottom;

  void show(List<double> h, List<String> withIds) {
    heights.value = h;
    ids.value = withIds;
  }

  Future<void> pump(List<double> h, {List<String>? withIds}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _viewport;
    addTearDown(tester.view.reset);
    addTearDown(controller.dispose);
    show(h, withIds ?? [for (var i = 0; i < h.length; i++) 'm$i']);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: _viewport),
          child: ListenableBuilder(
            listenable: Listenable.merge([heights, ids]),
            builder: (context, _) => TurnScrollView(
              controller: controller,
              itemCount: ids.value.length,
              itemId: (i) => ids.value[i],
              autoScrollMotion: const CupertinoMotion.smooth(),
              tailSliver: tail,
              itemSpacing: 0,
              itemBuilder: (context, i) => SizedBox(
                key: ValueKey('box:${ids.value[i]}'),
                height: heights.value[i],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> _dragToBottom(WidgetTester tester) async {
  await tester.drag(find.byType(TurnScrollView), const Offset(0, -3000));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'the newest message reaches the bottom of the view however the thread '
    'got there: opened with short messages, cached then given older history, '
    'jumped near the end, or shortened',
    (tester) async {
      // Opened at the bottom, with messages much shorter than the view.
      final chat = _Chat(tester);
      await chat.pump(List.filled(40, 30));
      expect(chat.bottomOf('m39'), closeTo(_viewport.height, 1));

      // Jumped to a message near the end, then scrolled down.
      unawaited(chat.controller.scrollTo('m37', animate: false));
      await tester.pumpAndSettle();
      await _dragToBottom(tester);
      expect(chat.bottomOf('m39'), closeTo(_viewport.height, 1));

      // The newest messages are deleted.
      chat.show(List.filled(30, 30), [for (var i = 0; i < 30; i++) 'm$i']);
      await tester.pumpAndSettle();
      await _dragToBottom(tester);
      expect(chat.bottomOf('m29'), closeTo(_viewport.height, 1));
    },
  );

  testWidgets(
    'a short cached thread that gets its older history stays at the bottom',
    (tester) async {
      final chat = _Chat(tester);
      await chat.pump(
        List.filled(5, 60),
        withIds: [for (var i = 30; i < 35; i++) 'm$i'],
      );
      chat.show(List.filled(35, 60), [for (var i = 0; i < 35; i++) 'm$i']);
      await tester.pumpAndSettle();
      expect(chat.bottomOf('m34'), closeTo(_viewport.height, 1));
    },
  );

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'on ${platform.name}, far flights land even when they start during a '
      'fling, and past tall last messages and a tail sliver',
      (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        final chat = _Chat(tester)
          ..tail = const SliverToBoxAdapter(child: SizedBox(height: 200));
        await chat.pump([
          ...List.filled(400, 60),
          for (var i = 0; i < 12; i++) 500.0 + i * 40,
        ]);

        // A fling into the history, then the app jumps to an old message.
        await tester.fling(
          find.byType(TurnScrollView),
          const Offset(0, 300),
          4000,
        );
        await tester.pump(const Duration(milliseconds: 16));
        unawaited(chat.controller.scrollTo('m20'));
        await tester.pumpAndSettle();
        final top = tester.getRect(find.byKey(const ValueKey('box:m20'))).top;

        // Another fling, then the app goes back to the bottom.
        await tester.fling(
          find.byType(TurnScrollView),
          const Offset(0, -300),
          4000,
        );
        await tester.pump(const Duration(milliseconds: 16));
        unawaited(chat.controller.scrollToBottom());
        await tester.pumpAndSettle();
        final distance = chat.distance;

        debugDefaultTargetPlatformOverride = null;
        expect(top, closeTo(0, 1));
        expect(distance, closeTo(0, 1));
      },
    );
  }

  testWidgets(
    'followBottom settles within a 1s append cadence with zero lingering ticks',
    (tester) async {
      tester.view
        ..devicePixelRatio = 3
        ..physicalSize = const Size(390 * 3, 844 * 3);
      addTearDown(tester.view.reset);

      final controller = TurnScrollController();
      addTearDown(controller.dispose);
      final itemCount = ValueNotifier<int>(39);
      addTearDown(itemCount.dispose);
      final notifications = <TurnScrollNotification>[];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: MediaQueryData.fromView(tester.view),
            child: NotificationListener<TurnScrollNotification>(
              onNotification: (n) {
                notifications.add(n);
                return false;
              },
              child: ValueListenableBuilder<int>(
                valueListenable: itemCount,
                builder: (context, count, _) => TurnScrollView<int>.sectioned(
                  controller: controller,
                  itemCount: count,
                  itemId: (i) => i,
                  sectionId: (i) => i ~/ 10,
                  followBottom: true,
                  shiftWithBottomEdge: true,
                  sectionHeaderBuilder: (context, section) => SizedBox(
                    height: 28,
                    child: Text('sec-$section'),
                  ),
                  itemBuilder: (context, index) => SizedBox(
                    key: ValueKey('msg:$index'),
                    height: 64,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final position = controller.position as TurnScrollPosition;

      for (final nextCount in [40, 41, 42]) {
        notifications.clear();
        itemCount.value = nextCount;
        await tester.pump();
        expect(position.isTrackingTarget, isTrue);

        var elapsedMs = 0;
        while (elapsedMs < 750) {
          if (!SchedulerBinding.instance.hasScheduledFrame &&
              !position.isTrackingTarget &&
              !controller.isAutoScrolling.value) {
            break;
          }
          await tester.pump(const Duration(milliseconds: 16));
          elapsedMs += 16;
        }

        expect(position.isTrackingTarget, isFalse);
        expect(controller.isAutoScrolling.value, isFalse);
        expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);
        expect(position.maxScrollExtent - position.pixels, closeTo(0, 0.5));
        expect(notifications, isNotEmpty);
        expect(notifications.every((n) => n.isProgrammatic), isTrue);

        // Ensure idle period up to the next 1s append runs zero scroll ticks.
        final beforeIdle = notifications.length;
        final settledPixels = position.pixels;
        await tester.pump(const Duration(milliseconds: 250));
        expect(position.pixels, settledPixels);
        expect(notifications.length, beforeIdle);
      }
    },
  );
}
