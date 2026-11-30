import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';

const _viewport = Size(390, 800);
const _keyboardHeight = 300.0;
const _composerHeight = 60.0;

/// How the keyboard reaches the list: as a bottom inset over a list that
/// keeps its size (a composer floating above the keyboard), or by shrinking
/// the list (a composer laid out below it).
enum _Layout { inset, shrink }

class _Chat {
  _Chat(this.tester, this.layout, {required this.shift});

  final WidgetTester tester;
  final _Layout layout;

  /// Whether the content moves with the keyboard (`shiftWithBottomEdge`).
  final bool shift;
  final controller = TurnScrollController();
  final keyboard = ValueNotifier<double>(0);
  final count = ValueNotifier<int>(200);
  final composerFocus = FocusNode();

  double get distanceFromBottom =>
      controller.position.maxScrollExtent - controller.position.pixels;

  /// The on-screen rect of item [index], or `null` when it is not laid out
  /// on screen.
  Rect? rectOf(int index) {
    final finder = find.byKey(ValueKey('m$index'));
    if (finder.evaluate().isEmpty) return null;
    final rect = tester.getRect(finder);
    final list = tester.getRect(find.byType(TurnScrollView));
    if (rect.bottom <= list.top || rect.top >= list.bottom) return null;
    return rect;
  }

  /// Where the composer's top edge is on screen.
  double get composerTop => _viewport.height - keyboard.value - _composerHeight;

  Future<void> pump() async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _viewport;
    addTearDown(tester.view.reset);
    addTearDown(() {
      controller.dispose();
      keyboard.dispose();
      count.dispose();
      composerFocus.dispose();
    });
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListenableBuilder(
          listenable: Listenable.merge([keyboard, count]),
          builder: (context, _) {
            final list = TurnScrollView(
              controller: controller,
              shiftWithBottomEdge: shift,
              itemCount: count.value,
              itemId: (i) => 'm$i',
              autoScrollMotion: const CupertinoMotion.smooth(),
              padding: EdgeInsets.only(
                bottom: layout == _Layout.inset ? _composerHeight : 0,
              ),
              itemBuilder: (context, i) => SizedBox(
                key: ValueKey('m$i'),
                height: 60.0 + (i % 3) * 20,
              ),
            );
            final composer = Focus(
              focusNode: composerFocus,
              child: const SizedBox(height: _composerHeight),
            );
            return MediaQuery(
              data: MediaQueryData(
                size: _viewport,
                viewInsets: layout == _Layout.inset
                    ? EdgeInsets.only(bottom: keyboard.value)
                    : EdgeInsets.zero,
              ),
              child: switch (layout) {
                _Layout.inset => Stack(
                  children: [
                    Positioned.fill(child: list),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: keyboard.value,
                      child: composer,
                    ),
                  ],
                ),
                _Layout.shrink => Column(
                  children: [
                    Expanded(child: list),
                    composer,
                    SizedBox(height: keyboard.value),
                  ],
                ),
              },
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Moves the keyboard to [to] over the frames of a system animation,
  /// calling [onFrame] after each.
  Future<void> animateKeyboard(
    double to, {
    required void Function(int frame) onFrame,
  }) async {
    final from = keyboard.value;
    for (var frame = 1; frame <= 16; frame++) {
      keyboard.value =
          from + (to - from) * Curves.easeOutCubic.transform(frame / 16);
      await tester.pump(const Duration(milliseconds: 16));
      onFrame(frame);
    }
  }
}

/// Follows a flight to the bottom frame by frame, by what is on screen:
///
/// - until the view reaches the bottom, the content only ever moves up;
/// - from then on, the last item sits on the composer, whatever the keyboard
///   does;
/// - [watched] (the item flown to) appears once and then stays on screen.
class _FlightLog {
  _FlightLog(this.chat, this.watched);

  final _Chat chat;
  final int watched;
  var _previous = <String, double>{};
  var _seen = false;

  Map<String, double> _onScreen() {
    final list = chat.tester.getRect(find.byType(TurnScrollView));
    final tops = <String, double>{};
    for (final element
        in find
            .byWidgetPredicate(
              (w) => w is SizedBox && w.key is ValueKey<String>,
            )
            .evaluate()) {
      final key = (element.widget.key! as ValueKey<String>).value;
      final rect = chat.tester.getRect(find.byKey(ValueKey(key)));
      if (rect.bottom > list.top && rect.top < list.bottom) {
        tops[key] = rect.top;
      }
    }
    return tops;
  }

  var _landed = false;

  void frame(String at) {
    final tops = _onScreen();
    final last = chat.rectOf(chat.count.value - 1);
    // Landed: the last item rests on the composer, on screen.
    final onComposer =
        last != null && (last.bottom - chat.composerTop).abs() <= 1;
    if (_landed) {
      expect(
        onComposer,
        isTrue,
        reason: 'last item came apart from the composer at $at',
      );
    } else if (onComposer) {
      _landed = true;
    } else {
      for (final MapEntry(:key, value: top) in tops.entries) {
        final before = _previous[key];
        if (before == null) continue;
        expect(
          top,
          lessThanOrEqualTo(before + 0.5),
          reason: '$key moved down, against the flight, at $at',
        );
      }
    }
    _previous = tops;

    final visible = chat.rectOf(watched) != null;
    if (_seen) {
      expect(visible, isTrue, reason: 'item $watched flashed out at $at');
    }
    _seen = _seen || visible;
  }
}

void main() {
  for (final layout in _Layout.values) {
    for (final (far, shift) in [
      (false, false),
      (true, false),
      (false, true),
      (true, true),
    ]) {
      final setup =
          '${layout.name} keyboard, ${far ? 'far' : 'near'} up, '
          '${shift ? 'shifting with it' : 'not shifting'}';

      testWidgets(
        '$setup: focusing the composer flies to the bottom while the keyboard '
        'opens, in one motion that ends above it',
        (tester) async {
          final chat = _Chat(tester, layout, shift: shift);
          await chat.pump();
          // The app scrolls to the bottom when the composer gains focus.
          chat.composerFocus.addListener(() {
            if (chat.composerFocus.hasFocus) {
              unawaited(chat.controller.scrollToBottom());
            }
          });
          chat.controller.jumpTo(
            chat.controller.position.pixels - (far ? 8000 : 500),
          );
          await tester.pumpAndSettle();
          expect(chat.distanceFromBottom, greaterThan(400));

          final log = _FlightLog(chat, 199);
          chat.composerFocus.requestFocus();
          await chat.animateKeyboard(
            _keyboardHeight,
            onFrame: (f) => log.frame('keyboard frame $f'),
          );
          for (var f = 0; f < 60; f++) {
            await tester.pump(const Duration(milliseconds: 16));
            log.frame('settle frame $f');
          }

          expect(chat.distanceFromBottom, closeTo(0, 1));
          expect(
            chat.rectOf(199)!.bottom,
            lessThanOrEqualTo(chat.composerTop + 1),
          );
        },
      );

      testWidgets(
        '$setup: sending while the keyboard closes shows the new message once, '
        'and the view only moves toward it',
        (tester) async {
          final chat = _Chat(tester, layout, shift: shift);
          await chat.pump();
          chat.keyboard.value = _keyboardHeight;
          await tester.pumpAndSettle();
          chat.controller.jumpTo(
            chat.controller.position.pixels - (far ? 8000 : 500),
          );
          await tester.pumpAndSettle();

          // Send: the message is added, the app scrolls to it after the frame
          // and the keyboard closes, all at once.
          final log = _FlightLog(chat, 200);
          chat.count.value = 201;
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => unawaited(chat.controller.scrollToBottom()),
          );
          await tester.pump(const Duration(milliseconds: 16));
          log.frame('send frame');
          await chat.animateKeyboard(
            0,
            onFrame: (f) => log.frame('keyboard frame $f'),
          );
          for (var f = 0; f < 60; f++) {
            await tester.pump(const Duration(milliseconds: 16));
            log.frame('settle frame $f');
          }

          expect(chat.distanceFromBottom, closeTo(0, 1));
          expect(
            chat.rectOf(200)!.bottom,
            lessThanOrEqualTo(chat.composerTop + 1),
          );
        },
      );
    }
  }
}
