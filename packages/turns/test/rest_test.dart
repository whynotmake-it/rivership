import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';

const _viewport = Size(390, 800);

/// A chat whose messages and following change from the test, with nothing
/// scrolling in between.
class _Chat {
  _Chat(this.tester);

  final WidgetTester tester;
  final controller = TurnScrollController();
  final _changed = ValueNotifier(0);
  List<String> ids = [];
  Map<String, double> heights = {};
  bool followBottom = false;

  double get fromBottom =>
      controller.position.maxScrollExtent - controller.position.pixels;

  Rect rectOf(String id) => tester.getRect(find.byKey(ValueKey('box:$id')));

  /// Changes the thread and lets it come to rest.
  Future<void> change(void Function() how) async {
    how();
    _changed.value++;
    await tester.pumpAndSettle();
  }

  void show(int from, int to, {double height = 60}) {
    ids = [for (var i = from; i < to; i++) 'm$i'];
    for (final id in ids) {
      heights.putIfAbsent(id, () => height);
    }
  }

  Future<void> pump({String? openAt}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _viewport;
    addTearDown(tester.view.reset);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: _viewport),
          child: ListenableBuilder(
            listenable: _changed,
            builder: (context, _) => TurnScrollView(
              controller: controller,
              itemCount: ids.length,
              itemId: (i) => ids[i],
              initialItemId: openAt,
              followBottom: followBottom,
              autoScrollMotion: const CupertinoMotion.smooth(),
              itemSpacing: 0,
              itemBuilder: (context, i) => SizedBox(
                key: ValueKey('box:${ids[i]}'),
                height: heights[ids[i]],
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
  for (final (opening, openAt) in [
    ('at the bottom', null),
    ('on a message near the end', 'm36'),
    ('on a message in the middle', 'm20'),
  ]) {
    testWidgets(
      'following the bottom of a thread opened $opening keeps the newest '
      'message in place when an earlier one grows',
      (tester) async {
        final chat = _Chat(tester)
          ..followBottom = true
          ..show(0, 40);
        await chat.pump(openAt: openAt);
        if (openAt != null) {
          unawaited(chat.controller.scrollToBottom(animate: false));
          await tester.pumpAndSettle();
        }
        expect(chat.rectOf('m39').bottom, closeTo(_viewport.height, 1));

        // Nothing scrolls between coming to rest and the change, or between
        // one change and the next.
        for (final id in ['m33', 'm38', 'm30']) {
          await chat.change(() => chat.heights[id] = 260);
          expect(chat.rectOf('m39').bottom, closeTo(_viewport.height, 1));
          expect(chat.fromBottom, closeTo(0, 1));
        }
      },
    );
  }

  for (final (since, turnOn) in [
    ('from the start', 0),
    ('once the older messages are there', 1),
    ('once it has grown past the screen', 2),
  ]) {
    testWidgets(
      'a short thread still follows the bottom once older messages make it '
      'scroll, following $since',
      (tester) async {
        final chat = _Chat(tester)
          ..followBottom = turnOn == 0
          ..show(30, 35);
        await chat.pump();
        final still = chat.controller.position;
        expect(still.maxScrollExtent, still.minScrollExtent);

        // Older messages arrive: some, then enough to scroll.
        await chat.change(() => chat.show(26, 35));
        if (turnOn == 1) await chat.change(() => chat.followBottom = true);
        await chat.change(() => chat.show(0, 35));
        if (turnOn == 2) await chat.change(() => chat.followBottom = true);
        final scrolls = chat.controller.position;
        expect(scrolls.maxScrollExtent, greaterThan(scrolls.minScrollExtent));
        expect(chat.rectOf('m34').bottom, closeTo(_viewport.height, 1));

        // A reply arrives, then streams.
        await chat.change(() => chat.show(0, 36));
        expect(chat.rectOf('m35').bottom, closeTo(_viewport.height, 1));
        await chat.change(() => chat.heights['m35'] = 500);
        expect(chat.rectOf('m35').bottom, closeTo(_viewport.height, 1));
      },
    );
  }

  testWidgets(
    'following turned on or off without a scroll takes effect at once',
    (tester) async {
      final chat = _Chat(tester)..show(0, 40);
      await chat.pump();

      // Off: a reply arrives below, and the newest read stays put.
      await chat.change(() => chat.show(0, 41));
      expect(chat.rectOf('m39').bottom, closeTo(_viewport.height, 1));

      // On, at the bottom: replies are followed.
      unawaited(chat.controller.scrollToBottom(animate: false));
      await tester.pumpAndSettle();
      await chat.change(() => chat.followBottom = true);
      await chat.change(() => chat.show(0, 42));
      expect(chat.rectOf('m41').bottom, closeTo(_viewport.height, 1));

      // Off again: the next reply is not.
      await chat.change(() => chat.followBottom = false);
      await chat.change(() => chat.show(0, 43));
      expect(chat.rectOf('m41').bottom, closeTo(_viewport.height, 1));
    },
  );

  testWidgets(
    'a thread that follows the bottom stays where the app scrolls it to, '
    'and follows again once it is back at the bottom',
    (tester) async {
      final chat = _Chat(tester)
        ..followBottom = true
        ..show(0, 40);
      await chat.pump();
      final position = chat.controller.position;

      // Scrolled away by the app: it stays there, through a reply too.
      final away = position.pixels - 900;
      unawaited(
        position.animateTo(
          away,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        ),
      );
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(away, 1));
      await chat.change(() => chat.show(0, 41));
      expect(position.pixels, closeTo(away, 1));

      // Back at the bottom, the next reply is followed.
      unawaited(
        position.animateTo(
          position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        ),
      );
      await tester.pumpAndSettle();
      await chat.change(() => chat.show(0, 42));
      expect(chat.rectOf('m41').bottom, closeTo(_viewport.height, 1));
    },
  );

  for (final following in [false, true]) {
    for (final scrolled in [false, true]) {
      testWidgets(
        'away from the bottom, ${following ? 'following' : 'not following'}, '
        'the message ${scrolled ? 'scrolled to' : 'opened on'} stays where '
        'it is',
        (tester) async {
          final chat = _Chat(tester)
            ..followBottom = following
            ..show(0, 40);
          await chat.pump(openAt: 'm20');
          // Opened on a message, that is the one being read. After a scroll
          // it is the one across the middle of the screen, 400 down.
          var reading = 'm20';
          if (scrolled) {
            await tester.drag(
              find.byType(TurnScrollView),
              const Offset(0, -130),
            );
            await tester.pumpAndSettle();
            reading = chat.ids.firstWhere((id) {
              final box = find.byKey(ValueKey('box:$id'));
              if (box.evaluate().isEmpty) return false;
              final rect = tester.getRect(box);
              return rect.top <= 400 && rect.bottom > 400;
            });
          }
          final place = chat.rectOf(reading);

          // On screen above it and below it, off screen on either side,
          // and a reply at the end: with no scroll in between.
          final at = chat.ids.indexOf(reading);
          for (final index in [at - 2, at + 3, 5, 38]) {
            await chat.change(() => chat.heights['m$index'] = 300);
            expect(
              chat.rectOf(reading),
              place,
              reason: 'm$index grew, reading $reading',
            );
          }
          await chat.change(() => chat.show(0, 41));
          expect(chat.rectOf(reading), place);
        },
      );
    }
  }
}
