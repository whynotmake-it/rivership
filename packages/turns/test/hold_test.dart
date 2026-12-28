import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';

const _viewport = Size(400, 600);
const _folded = 80.0;
const _unfolded = 380.0;

/// A thread of rows that unfold and fold again when tapped, with an
/// animation, and hold themselves as they do.
class _Thread {
  _Thread(this.tester, {this.custom = false, this.followBottom = false});

  final WidgetTester tester;
  final bool custom;
  final bool followBottom;
  final controller = TurnScrollController();
  final _changed = ValueNotifier(0);
  final _open = <String>{};
  List<String> ids = [];
  String? pinnedId;

  Finder row(String id) => find.byKey(ValueKey('row:$id'));
  double topOf(String id) => tester.getTopLeft(row(id)).dy;
  bool get atBottom =>
      controller.position.maxScrollExtent - controller.position.pixels < 1;

  void change(VoidCallback how) {
    how();
    _changed.value++;
  }

  /// Taps [id], and checks that it stays where it was tapped all the while
  /// it unfolds or folds.
  Future<void> tapInPlace(String id) async {
    final top = topOf(id);
    await tester.tapAt(Offset(200, top + 20));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(topOf(id), closeTo(top, 1), reason: '$id, frame $i');
    }
    await tester.pumpAndSettle();
    expect(topOf(id), closeTo(top, 1), reason: '$id, at rest');
  }

  Widget _row(String id) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () {
      controller.hold(id);
      change(() => _open.contains(id) ? _open.remove(id) : _open.add(id));
    },
    child: AnimatedContainer(
      key: ValueKey('row:$id'),
      duration: const Duration(milliseconds: 200),
      height: _open.contains(id) ? _unfolded : _folded,
    ),
  );

  Future<void> pump(int count, {bool atBottom = true}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _viewport;
    addTearDown(tester.view.reset);
    addTearDown(controller.dispose);
    addTearDown(_changed.dispose);
    ids = [for (var i = 0; i < count; i++) 'm$i'];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: _viewport),
          child: ListenableBuilder(
            listenable: _changed,
            builder: (context, _) => custom
                ? CustomTurnScrollView(
                    controller: controller,
                    initialAtBottom: atBottom,
                    followBottom: followBottom,
                    autoScrollMotion: const CupertinoMotion.smooth(),
                    slivers: [
                      const SliverToBoxAdapter(child: SizedBox(height: 100)),
                      SliverTurnList(
                        itemCount: ids.length,
                        itemId: (i) => ids[i],
                        itemBuilder: (context, i) => _row(ids[i]),
                      ),
                    ],
                  )
                : TurnScrollView(
                    controller: controller,
                    initialAtBottom: atBottom,
                    followBottom: followBottom,
                    pinnedId: pinnedId,
                    autoScrollMotion: const CupertinoMotion.smooth(),
                    itemSpacing: 0,
                    itemCount: ids.length,
                    itemId: (i) => ids[i],
                    itemBuilder: (context, i) => _row(ids[i]),
                  ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

void main() {
  for (final custom in [false, true]) {
    final view = custom ? 'CustomTurnScrollView' : 'TurnScrollView';

    for (final (where, count, atBottom) in [
      ('a list that fits on screen', 5, false),
      ('the top of a long list', 40, false),
      ('the bottom of a long list', 40, true),
    ]) {
      for (final followBottom in [false, true]) {
        testWidgets(
          '$view: at $where${followBottom ? ', following,' : ''} a tapped row '
          'unfolds and folds in place wherever it is on screen',
          (tester) async {
            final thread = _Thread(
              tester,
              custom: custom,
              followBottom: followBottom,
            );
            await thread.pump(count, atBottom: atBottom);
            final shown = [
              for (final id in thread.ids)
                if (thread.row(id).evaluate().isNotEmpty &&
                    thread.topOf(id) >= 0 &&
                    thread.topOf(id) < _viewport.height - _folded / 2)
                  id,
            ];
            expect(shown.length, greaterThan(3));
            for (final id in shown) {
              await thread.tapInPlace(id);
              await thread.tapInPlace(id);
            }
          },
        );
      }
    }

    testWidgets(
      '$view: a view that follows the bottom stops for a held row, and '
      'follows again once told to or scrolled back',
      (tester) async {
        final thread = _Thread(tester, custom: custom, followBottom: true);
        await thread.pump(40);
        Future<void> reply(String id) async {
          thread.change(() => thread.ids.add(id));
          await tester.pumpAndSettle();
        }

        await thread.tapInPlace('m35');
        final top = thread.topOf('m35');
        await reply('r1');
        expect(thread.topOf('m35'), closeTo(top, 1));
        expect(thread.atBottom, isFalse);

        unawaited(thread.controller.scrollToBottom());
        await tester.pumpAndSettle();
        await reply('r2');
        expect(thread.atBottom, isTrue);

        // Held at the bottom, then scrolled back down by hand.
        thread.controller.hold('r1');
        await reply('r3');
        expect(thread.atBottom, isFalse);
        await tester.drag(find.byType(Scrollable), const Offset(0, -900));
        await tester.pumpAndSettle();
        await reply('r4');
        expect(thread.atBottom, isTrue);
      },
    );

    testWidgets(
      '$view: the bottom button resumes following from a held row that is '
      'already at the bottom',
      (tester) async {
        final thread = _Thread(tester, custom: custom, followBottom: true);
        await thread.pump(40);
        thread.controller.hold('m39');
        await tester.pump();
        unawaited(thread.controller.scrollToBottom());
        await tester.pumpAndSettle();
        thread.change(() => thread.ids.add('reply'));
        await tester.pumpAndSettle();
        expect(thread.atBottom, isTrue);
      },
    );

    testWidgets(
      '$view: holding a row that is not on screen leaves the view following',
      (tester) async {
        final thread = _Thread(tester, custom: custom, followBottom: true);
        await thread.pump(40);
        // Built, just above the screen; far away; and not there at all.
        for (final id in ['m31', 'm2', 'nope']) {
          thread.controller.hold(id);
          thread.change(() => thread.ids.add('after $id'));
          await tester.pumpAndSettle();
          expect(thread.atBottom, isTrue, reason: id);
        }
      },
    );

    testWidgets(
      '$view: once a held row is gone, a view at the bottom follows it again',
      (tester) async {
        final thread = _Thread(tester, custom: custom, followBottom: true);
        await thread.pump(40);
        thread.controller.hold('m36');
        thread.change(() => thread.ids.remove('m36'));
        await tester.pumpAndSettle();
        expect(thread.atBottom, isTrue);
        thread.change(() => thread.ids.add('reply'));
        await tester.pumpAndSettle();
        expect(thread.atBottom, isTrue);
      },
    );

    testWidgets(
      '$view: holding a row on screen stops a flight there',
      (tester) async {
        final thread = _Thread(tester, custom: custom);
        await thread.pump(40);
        final flight = thread.controller.scrollTo('m28');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        expect(thread.controller.isAutoScrolling.value, isTrue);
        await thread.tapInPlace('m34');
        expect(await flight, isFalse);
        expect(thread.controller.isAutoScrolling.value, isFalse);
      },
    );
  }

  testWidgets(
    'a row held in a pinned turn stays put when the turn is unpinned',
    (tester) async {
      final thread = _Thread(tester, followBottom: true);
      await thread.pump(40);
      thread.change(() {
        thread.ids.addAll(['prompt', 'reply']);
        thread.pinnedId = 'prompt';
      });
      await tester.pumpAndSettle();
      expect(thread.controller.isPinActive.value, isTrue);

      await thread.tapInPlace('reply');
      expect(thread.controller.isPinActive.value, isFalse);
      // Now the turn fills the screen, so no space goes with the pin.
      thread.change(() => thread.ids.addAll(['a', 'b', 'c', 'd']));
      await tester.pumpAndSettle();
      final top = thread.topOf('reply');
      thread.change(() => thread.pinnedId = null);
      await tester.pumpAndSettle();
      expect(thread.topOf('reply'), closeTo(top, 1));
    },
  );
}
