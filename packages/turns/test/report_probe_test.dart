import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';

const _viewport = Size(390, 800);

class _Chat {
  _Chat(this.tester);

  final WidgetTester tester;
  final controller = TurnScrollController();
  final heights = ValueNotifier<List<double>>([]);
  final ids = ValueNotifier<List<String>>([]);
  final keyboard = ValueNotifier<double>(0);
  Object? pinnedId;
  Object? initialItemId;
  double initialAlignment = 0;
  bool shift = false;
  Widget? tail;
  Motion motion = const CupertinoMotion.smooth();

  double get distance =>
      controller.position.maxScrollExtent - controller.position.pixels;

  Rect? rectOf(String id) {
    final f = find.byKey(ValueKey('box:$id'));
    if (f.evaluate().isEmpty) return null;
    return tester.getRect(f);
  }

  Future<void> pump(List<double> h, {List<String>? withIds}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _viewport;
    addTearDown(tester.view.reset);
    heights.value = h;
    ids.value = withIds ?? [for (var i = 0; i < h.length; i++) 'm$i'];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListenableBuilder(
          listenable: Listenable.merge([heights, ids, keyboard]),
          builder: (context, _) => MediaQuery(
            data: MediaQueryData(
              size: _viewport,
              viewInsets: EdgeInsets.only(bottom: keyboard.value),
            ),
            child: TurnScrollView(
              controller: controller,
              itemCount: ids.value.length,
              itemId: (i) => ids.value[i],
              pinnedId: pinnedId,
              initialItemId: initialItemId,
              initialAlignment: initialAlignment,
              shiftWithBottomEdge: shift,
              autoScrollMotion: motion,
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

void main() {
  // #1
  testWidgets('#1a a chat longer than the view opens with its newest message '
      'at the bottom, even when the tail window is shorter than the view', (
    tester,
  ) async {
    final chat = _Chat(tester);
    await chat.pump(List.filled(40, 30));
    expect(chat.rectOf('m39')!.bottom, closeTo(_viewport.height, 1));
  });

  testWidgets('#1b prepending older history to a short cached chat leaves no '
      'gap below the newest message', (tester) async {
    final chat = _Chat(tester);
    await chat.pump(List.filled(5, 60), withIds: [for (var i = 30; i < 35; i++) 'm$i']);
    // The older page arrives.
    chat.heights.value = List.filled(35, 60);
    chat.ids.value = [for (var i = 0; i < 35; i++) 'm$i'];
    await tester.pumpAndSettle();
    await tester.drag(find.byType(TurnScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(chat.rectOf('m34')!.bottom, closeTo(_viewport.height, 1));
  });

  // #2
  testWidgets('#2 scrollToBottom during a fling lands at the bottom', (
    tester,
  ) async {
    final chat = _Chat(tester);
    await chat.pump(List.filled(400, 80));
    await tester.fling(find.byType(TurnScrollView), const Offset(0, 600), 4000);
    await tester.pump(const Duration(milliseconds: 50));
    unawaited(chat.controller.scrollToBottom());
    await tester.pumpAndSettle();
    expect(chat.distance, closeTo(0, 1));
  });

  testWidgets('#2b scrollTo during a fling lands on the item', (tester) async {
    final chat = _Chat(tester);
    await chat.pump(List.filled(400, 80));
    await tester.fling(find.byType(TurnScrollView), const Offset(0, 600), 4000);
    await tester.pump(const Duration(milliseconds: 50));
    unawaited(chat.controller.scrollTo('m20'));
    await tester.pumpAndSettle();
    expect(chat.rectOf('m20')?.top, closeTo(0, 1));
  });

  // #3
  testWidgets('#3 a far scrollToBottom reaches the bottom when the tail items '
      'are tall and there is a tail sliver', (tester) async {
    final chat = _Chat(tester)
      ..tail = const SliverToBoxAdapter(child: SizedBox(height: 120));
    await chat.pump([...List.filled(300, 80), ...List.filled(12, 700)]);
    chat.controller.jumpTo(chat.controller.position.pixels - 30000);
    await tester.pumpAndSettle();
    unawaited(chat.controller.scrollToBottom());
    await tester.pumpAndSettle();
    expect(chat.distance, closeTo(0, 1));
  });

  // #4
  testWidgets('#4 at the bottom, a keyboard opening while the last message '
      'grows keeps the bottom in view', (tester) async {
    final chat = _Chat(tester)..shift = true;
    await chat.pump(List.filled(30, 80));
    chat.keyboard.value = 300;
    chat.heights.value = [...List.filled(29, 80.0), 200];
    await tester.pump();
    expect(chat.distance, closeTo(0, 1));
  });

  // #5
  testWidgets('#5 scrollTo a message taller than the view, centered, shows '
      'its top', (tester) async {
    final chat = _Chat(tester);
    await chat.pump([...List.filled(20, 80), 1500, ...List.filled(20, 80)]);
    unawaited(chat.controller.scrollTo('m20', alignment: 0.5));
    await tester.pumpAndSettle();
    expect(chat.rectOf('m20')!.top, closeTo(0, 1));
  });

  testWidgets('#5b initialItemId taller than the view, centered, shows its top',
      (tester) async {
    final chat = _Chat(tester)
      ..initialItemId = 'm20'
      ..initialAlignment = 0.5;
    await chat.pump([...List.filled(20, 80), 1500, ...List.filled(20, 80)]);
    expect(chat.rectOf('m20')!.top, closeTo(0, 1));
  });

  // #6
  testWidgets('#6 a pinned prompt stays pinned when an earlier reply grows by '
      'more than a screen at once', (tester) async {
    final chat = _Chat(tester)..pinnedId = 'm6';
    await chat.pump([60, 60, 60, 60, 60, 200, 44, 20]);
    final pinned = chat.rectOf('m6')!.top;
    chat.heights.value = [60, 60, 60, 60, 60, 200 + 2000, 44, 20];
    await tester.pumpAndSettle();
    expect(chat.rectOf('m6')?.top, closeTo(pinned, 1));
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final velocity in [1500.0, 4000.0, 8000.0]) {
      testWidgets('#2x ${platform.name} v$velocity scrollToBottom right after a '
          'fling toward older', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        final chat = _Chat(tester);
        await chat.pump(List.filled(400, 80));
        await tester.fling(
          find.byType(TurnScrollView),
          const Offset(0, 300),
          velocity,
        );
        await tester.pump(const Duration(milliseconds: 16));
        unawaited(chat.controller.scrollToBottom());
        await tester.pumpAndSettle();
        final d = chat.distance;
        debugDefaultTargetPlatformOverride = null;
        expect(d, closeTo(0, 1));
      });
      testWidgets('#2y ${platform.name} v$velocity scrollTo far item right '
          'after a fling', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        final chat = _Chat(tester);
        await chat.pump(List.filled(400, 80));
        await tester.fling(
          find.byType(TurnScrollView),
          const Offset(0, -300),
          velocity,
        );
        await tester.pump(const Duration(milliseconds: 16));
        unawaited(chat.controller.scrollTo('m20'));
        await tester.pumpAndSettle();
        final top = chat.rectOf('m20')?.top;
        debugDefaultTargetPlatformOverride = null;
        expect(top, closeTo(0, 1));
      });
    }
  }
  testWidgets('#3x a far scrollToBottom with tall tail items of unknown size',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final chat = _Chat(tester)
      ..tail = const SliverToBoxAdapter(child: SizedBox(height: 300));
    await chat.pump([
      ...List.filled(300, 40),
      for (var i = 0; i < 12; i++) 600.0 + i * 50,
    ]);
    chat.controller.jumpTo(chat.controller.position.pixels - 40000);
    await tester.pumpAndSettle();
    // Forget what the tail measured, as a fresh thread would.
    unawaited(chat.controller.scrollToBottom());
    await tester.pumpAndSettle();
    final d = chat.distance;
    debugDefaultTargetPlatformOverride = null;
    expect(d, closeTo(0, 1));
  });
}

