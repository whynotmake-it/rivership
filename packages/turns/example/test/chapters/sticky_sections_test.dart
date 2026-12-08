import 'package:auto_route/auto_route.dart';
import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/main.dart';
import 'package:turns_example/src/course/chat.dart';

Future<void> _settle(WidgetTester tester, [int frames = 30]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _openChapter(WidgetTester tester, Size size) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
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
        deepLinkBuilder: (_) =>
            const DeepLink.path('/chapters/sticky-sections'),
      ),
      builder: (context, child) =>
          CoilTheme(data: CoilThemeData.light, child: child!),
    ),
  );
  await _settle(tester);
}

/// The floating pills over the stage, top to bottom, with their day.
List<({String day, Rect rect})> _floating(WidgetTester tester) {
  final pills = find.byWidgetPredicate(
    (widget) => widget.runtimeType.toString() == '_FloatingPill',
  );
  return [
    for (final element in pills.evaluate())
      (
        day: tester
            .widget<Text>(
              find.descendant(
                of: find.byElementPredicate((e) => identical(e, element)),
                matching: find.byType(Text),
              ),
            )
            .data!,
        rect: tester.getRect(
          find.byElementPredicate((e) => identical(e, element)),
        ),
      ),
  ]..sort((a, b) => a.rect.top.compareTo(b.rect.top));
}

/// The day of the message under the stage's top edge, if one is there.
String? _dayAt(WidgetTester tester, Finder stage, double y) {
  for (final element
      in find
          .descendant(of: stage, matching: find.byType(ChatBubble))
          .evaluate()) {
    final rect = tester.getRect(
      find.byElementPredicate((e) => identical(e, element)),
    );
    if (rect.top <= y && rect.bottom >= y) {
      return chatDayNames[(element.widget as ChatBubble).line.day];
    }
  }
  return null;
}

void main() {
  for (final size in const [Size(1280, 820), Size(390, 844)]) {
    testWidgets(
      'scrolling up through the week, the floating pill always names the '
      'day under it, the next day pushes it away, and a jump lands below '
      'its own pill (${size.width.toInt()} wide)',
      (tester) async {
        await _openChapter(tester, size);
        final stage = find.byType(TurnScrollView<int>);
        await tester.tap(find.text('Show header state'));
        await _settle(tester, 6);
        await tester.ensureVisible(stage);
        await _settle(tester, 6);

        // Where the pill rests when nothing pushes it.
        final resting = _floating(tester).last.rect.top;
        final stageTop = tester.getRect(stage).top;

        var sawPush = false;
        var checked = 0;
        final days = <String>{};
        final gesture = await tester.startGesture(tester.getCenter(stage));
        await gesture.moveBy(const Offset(0, 20));
        for (var i = 0; i < 90; i++) {
          await gesture.moveBy(const Offset(0, 9));
          await tester.pump(const Duration(milliseconds: 16));
          final pills = _floating(tester);
          expect(pills, isNotEmpty);
          // The one in charge is the lowest; one above it is on its way out.
          final current = pills.last;
          days.add(current.day);
          if (pills.length > 1 || current.rect.top < resting - 1) {
            sawPush = true;
            continue;
          }
          // Under a resting pill, you are reading the day it names.
          final under = _dayAt(tester, stage, current.rect.bottom + 4);
          if (under == null) continue;
          expect(current.day, under);
          checked++;
        }
        await gesture.up();
        await _settle(tester);
        expect(sawPush, isTrue, reason: 'the next day pushed the pill away');
        expect(days.length, greaterThan(1));
        expect(checked, greaterThan(10));
        expect(stageTop, lessThan(resting));

        // The readout names the day that is floating.
        expect(
          find.text('${_floating(tester).last.day} is floating'),
          findsOneWidget,
        );

        // Jump to Wednesday: its first message ends up below its pill.
        await tester.ensureVisible(find.text('Jump to Wednesday'));
        await _settle(tester, 4);
        await tester.tap(find.text('Jump to Wednesday'));
        await _settle(tester, 60);
        final message = tester.getRect(
          find.text('Slugs got into the lettuce again'),
        );
        expect(message.top, greaterThanOrEqualTo(tester.getRect(stage).top));
        for (final element in find.text('Wednesday').evaluate()) {
          final pill = tester.getRect(
            find.byElementPredicate((e) => identical(e, element)),
          );
          expect(message.top, greaterThanOrEqualTo(pill.bottom));
        }
      },
    );
  }
}
