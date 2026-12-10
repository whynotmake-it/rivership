import 'package:auto_route/auto_route.dart';
import 'package:coil/coil.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns_example/main.dart';
import 'package:turns_example/src/showcases/channel/channel_copy.dart';
import 'package:turns_example/src/showcases/channel/channel_data.dart';
import 'package:turns_example/src/showcases/channel/channel_widgets.dart';

final _history = TeamChannel.launchDay;

const _sizes = {'desktop': Size(1280, 820), 'phone': Size(390, 844)};

Future<void> _settle(WidgetTester tester, [int ms = 1500]) async {
  for (var t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Opens the gallery at the channel, as a link would.
Future<void> _openChannel(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = RootStackRouter.build(
    routes: [
      NamedRouteDef.shell(name: 'Home', path: '/', children: turnsRoutes),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    WidgetsApp.router(
      color: CoilThemeData.light.colors.brand,
      routerConfig: router.config(
        deepLinkBuilder: (_) => const DeepLink.path('/channel'),
      ),
      builder: (context, child) =>
          CoilTheme(data: CoilThemeData.light, child: child!),
    ),
  );
  await _settle(tester);
}

/// Where the message list is on screen.
Rect _listRect(WidgetTester tester) => tester.getRect(
  find.byWidgetPredicate(
    (w) => w.runtimeType.toString().startsWith('TurnScrollView'),
  ),
);

/// The messages built right now, with where they are.
Map<int, Rect> _messages(WidgetTester tester) => {
  for (final element in find.byType(MessageRow).evaluate())
    (element.widget as MessageRow).message.id: tester.getRect(
      find.byWidget(element.widget),
    ),
};

bool _onScreen(WidgetTester tester, Rect rect) {
  final list = _listRect(tester);
  return rect.bottom > list.top && rect.top < list.bottom;
}

void main() {
  for (final MapEntry(key: name, value: size) in _sizes.entries) {
    group('Channel on $name', () {
      testWidgets('opens at the linked message, mid-history', (tester) async {
        await _openChannel(tester, size);

        final messages = _messages(tester);
        expect(messages, contains(_history.linked));
        expect(_onScreen(tester, messages[_history.linked]!), isTrue);
        // Nothing near the start or the end of the history was built.
        expect(messages.keys.every((id) => id > 1000 && id < 4500), isTrue);
      });

      testWidgets(
        'loading older pages while you scroll keeps your message in place',
        (tester) async {
          await _openChannel(tester, size);

          final list = _listRect(tester);
          final gesture = await tester.startGesture(list.center);
          // Past the touch slop, so each later move scrolls exactly by it.
          await gesture.moveBy(const Offset(0, 40));
          await tester.pump();
          const step = Offset(0, 120);
          var loadedOlder = false;
          for (var i = 0; i < 80 && !loadedOlder; i++) {
            final before = _messages(tester);
            await gesture.moveBy(step);
            // A page that loads during this move lands in these frames.
            await tester.pump();
            await tester.pump();
            final after = _messages(tester);
            for (final id in before.keys) {
              final was = before[id]!;
              final now = after[id];
              if (now == null || !_onScreen(tester, was)) continue;
              expect(
                now.top - was.top,
                moreOrLessEquals(step.dy, epsilon: 0.5),
                reason: 'message $id moved by more than the finger',
              );
            }
            if (after.keys.any((id) => id < _history.linked - 40)) {
              loadedOlder = true;
            }
          }
          await gesture.up();
          expect(loadedOlder, isTrue, reason: 'no older page loaded');
        },
      );

      testWidgets('tapping a quote brings the original on screen', (
        tester,
      ) async {
        await _openChannel(tester, size);

        // Scroll back until a reply with a quote is on screen.
        final quotes = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('channel.quote.'),
        );
        for (
          var i = 0;
          i < 30 && quotes.hitTestable().evaluate().isEmpty;
          i++
        ) {
          await tester.dragFrom(
            _listRect(tester).center,
            const Offset(0, 300),
          );
          await _settle(tester, 400);
        }
        final quote = quotes.hitTestable().first;
        final reply = int.parse(
          (tester.widget(quote).key! as ValueKey<String>).value.split('.').last,
        );
        final original = _history.messages[reply].quotes!;

        await tester.tap(quote);
        await _settle(tester, 3000);

        final messages = _messages(tester);
        expect(messages, contains(original));
        expect(_onScreen(tester, messages[original]!), isTrue);
      });

      testWidgets('the unread pill brings the New line on screen', (
        tester,
      ) async {
        await _openChannel(tester, size);
        final pill = find.byKey(const Key('channel.unread_pill'));
        expect(pill.hitTestable(), findsOneWidget);
        expect(find.byType(UnreadDivider), findsNothing);

        await tester.tap(pill);
        await _settle(tester, 3000);

        final divider = find.byType(UnreadDivider);
        expect(divider, findsOneWidget);
        expect(_onScreen(tester, tester.getRect(divider)), isTrue);
        expect(pill.hitTestable(), findsNothing);
      });

      testWidgets(
        'search flies to each match in turn, across the whole history',
        (tester) async {
          await _openChannel(tester, size);
          // Every message that mentions a leak, newest first, found
          // independently of the app.
          final expected = [
            for (final m in _history.messages.reversed)
              if (m.text.toLowerCase().contains('leak')) m.id,
          ];
          expect(expected.length, greaterThan(5));

          if (size.width < 600) {
            await tester.tap(find.byKey(const Key('channel.search_open')));
            await _settle(tester, 300);
          }
          await tester.enterText(
            find.descendant(
              of: find.byKey(const Key('channel.search')),
              matching: find.byType(EditableText),
            ),
            'leak',
          );
          await tester.testTextInput.receiveAction(TextInputAction.search);
          await _settle(tester, 3000);

          // The newest match is months after the linked message.
          final linkedDay = _history.messages[_history.linked].day;
          expect(
            _history.messages[expected.first].day.difference(linkedDay).inDays,
            greaterThan(30),
          );

          for (var step = 0; step < 4; step++) {
            if (step > 0) {
              await tester.tap(find.byKey(const Key('channel.search_older')));
              await _settle(tester, 3000);
            }
            final id = expected[step];
            final messages = _messages(tester);
            expect(messages, contains(id), reason: 'match ${step + 1}');
            expect(_onScreen(tester, messages[id]!), isTrue);
            expect(
              find.text('${step + 1} of ${expected.length}'),
              findsOneWidget,
            );
          }

          // And back to a newer one, further down.
          await tester.tap(find.byKey(const Key('channel.search_newer')));
          await _settle(tester, 3000);
          expect(_onScreen(tester, _messages(tester)[expected[2]]!), isTrue);

          // The arrow keys point where the match is: down to a newer one,
          // up to an older one.
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await _settle(tester, 3000);
          expect(_onScreen(tester, _messages(tester)[expected[1]]!), isTrue);
          expect(find.text('2 of ${expected.length}'), findsOneWidget);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
          await _settle(tester, 3000);
          expect(_onScreen(tester, _messages(tester)[expected[2]]!), isTrue);
          expect(find.text('3 of ${expected.length}'), findsOneWidget);
        },
      );

      testWidgets(
        'what you type first comes out as the question, and the whole team '
        'answers it at the bottom',
        (tester) async {
          await _openChannel(tester, size);

          final field = find.descendant(
            of: find.byKey(const Key('channel.composer')),
            matching: find.byType(EditableText),
          );
          await tester.tap(field);
          await tester.enterText(field, 'Dome closed, see you tomorrow');
          await tester.pump();
          await tester.tap(find.bySemanticsLabel('Send'));
          await _settle(tester, 3000);

          Finder sent(String text) => find.descendant(
            of: find.byType(MessageRow),
            matching: find.text(text),
          );
          expect(sent(teamQuestion), findsOneWidget);
          var rect = tester.getRect(sent(teamQuestion));
          expect(_onScreen(tester, rect), isTrue);
          expect(rect.bottom, lessThanOrEqualTo(_listRect(tester).bottom));

          await _settle(tester, 5000);
          final last = sent("It's always turns.");
          expect(last, findsOneWidget);
          rect = tester.getRect(last);
          expect(_onScreen(tester, rect), isTrue);
          expect(rect.bottom, lessThanOrEqualTo(_listRect(tester).bottom));
        },
      );
    });
  }
}
