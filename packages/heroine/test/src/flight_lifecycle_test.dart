import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heroine/heroine.dart';

void main() {
  const pageKey = ValueKey('page');
  const pageHeroKey = ValueKey('page hero');
  const frame = Duration(milliseconds: 16);

  late GlobalKey<NavigatorState> navigatorKey;
  setUp(() => navigatorKey = GlobalKey());

  /// Pumps frame by frame, so the springs actually animate.
  Future<void> pumpFrames(WidgetTester tester, int milliseconds) async {
    await tester.pump();
    for (var elapsed = 0; elapsed < milliseconds; elapsed += 16) {
      await tester.pump(frame);
    }
  }

  Widget buildApp(Widget home) => MaterialApp(
        navigatorKey: navigatorKey,
        navigatorObservers: [HeroineController()],
        home: Scaffold(body: home),
      );

  /// Pushes a page with a large heroine for [tag], shown while [showHeroine].
  void push(Object tag, {ValueNotifier<bool>? showHeroine}) => unawaited(
        navigatorKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              key: pageKey,
              body: ValueListenableBuilder(
                valueListenable: showHeroine ?? ValueNotifier(true),
                builder: (context, show, _) {
                  const content = SizedBox(
                    key: pageHeroKey,
                    width: 400,
                    height: 300,
                  );
                  return show ? Heroine(tag: tag, child: content) : content;
                },
              ),
            ),
          ),
        ),
      );

  /// The size of the page's hero as drawn, by its shuttle while it flies.
  Size drawnPageHero(WidgetTester tester) =>
      tester.getSize(find.byKey(pageHeroKey).last);

  group('a list item scrolled away while flying back', () {
    // While the route is still popping, its shuttle is built from both heroes.
    // Afterwards, only the spring keeps the flight going.
    for (final (phase, milliseconds) in [
      ('during the pop', 100),
      ('while it lands', 400),
    ]) {
      testWidgets('$phase flies again when it is reopened', (tester) async {
        await tester.pumpWidget(
          buildApp(
            ListView.builder(
              itemCount: 50,
              itemBuilder: (context, i) => Align(
                alignment: Alignment.centerLeft,
                child: Heroine(
                  tag: i,
                  motion: const CupertinoMotion.bouncy(),
                  child: SizedBox(
                    key: ValueKey(i),
                    width: 100,
                    height: 100,
                  ),
                ),
              ),
            ),
          ),
        );
        final list = tester.state<ScrollableState>(find.byType(Scrollable));

        push(0);
        await tester.pumpAndSettle();
        navigatorKey.currentState!.pop();
        await pumpFrames(tester, milliseconds);

        list.position.jumpTo(3000);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey(0)), findsNothing);

        list.position.jumpTo(0);
        await tester.pumpAndSettle();
        push(0);
        await pumpFrames(tester, 50);
        expect(drawnPageHero(tester).width, lessThan(400), reason: 'flies');

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(drawnPageHero(tester), const Size(400, 300));
      });
    }
  });

  testWidgets('a page can drop its heroine while flying in', (tester) async {
    await tester.pumpWidget(
      buildApp(const Heroine(tag: 0, child: SizedBox.square(dimension: 100))),
    );
    final showHeroine = ValueNotifier(true);
    addTearDown(showHeroine.dispose);

    push(0, showHeroine: showHeroine);
    await pumpFrames(tester, 100);
    showHeroine.value = false;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(drawnPageHero(tester), const Size(400, 300));

    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a landing goes on after the popped page is gone',
      (tester) async {
    const homeKey = ValueKey('home');
    await tester.pumpWidget(
      buildApp(
        const Heroine(
          tag: 0,
          motion: CupertinoMotion(duration: Duration(seconds: 3)),
          child: SizedBox.square(key: homeKey, dimension: 100),
        ),
      ),
    );
    push(0);
    await tester.pumpAndSettle();
    navigatorKey.currentState!.pop();
    await pumpFrames(tester, 600);
    expect(find.byKey(pageKey, skipOffstage: false), findsNothing);

    final landing = tester.getSize(find.byKey(homeKey)).width;
    expect(landing, greaterThan(100));
    await tester.pump(frame);
    expect(
      tester.getSize(find.byKey(homeKey)).width,
      inExclusiveRange(100, landing),
    );

    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(homeKey)).width, 100);
  });

  testWidgets('pushing during a pop draws the push, not the pop',
      (tester) async {
    const homeKey = ValueKey('home');
    await tester.pumpWidget(
      buildApp(
        const Heroine(
          tag: 0,
          // Draws only the hero it flies to, which tells the flights apart.
          flightShuttleBuilder: SingleShuttleBuilder(),
          child: SizedBox.square(key: homeKey, dimension: 100),
        ),
      ),
    );
    push(0);
    await tester.pumpAndSettle();

    navigatorKey.currentState!.pop();
    await pumpFrames(tester, 50);
    expect(find.byKey(homeKey), findsOneWidget);

    push(0);
    await pumpFrames(tester, 50);
    expect(find.byKey(homeKey), findsNothing);
    expect(find.byKey(pageHeroKey), findsOneWidget);

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('HeroineMode turns off the flights of its subtree',
      (tester) async {
    Future<void> pumpHome({required bool enabled}) => tester.pumpWidget(
          buildApp(
            HeroineMode(
              enabled: enabled,
              child: const Heroine(
                tag: 0,
                child: SizedBox.square(dimension: 100),
              ),
            ),
          ),
        );

    for (final enabled in [false, true]) {
      await pumpHome(enabled: enabled);
      push(0);
      await pumpFrames(tester, 50);
      expect(
        drawnPageHero(tester).width,
        enabled ? lessThan(400) : 400,
      );
      await tester.pumpAndSettle();
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
    }
  });
}
