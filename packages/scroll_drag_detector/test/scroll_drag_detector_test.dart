// ignore_for_file: cascade_invocations

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scroll_drag_detector/scroll_drag_detector.dart';

void main() {
  group('layout-time scroll notifications', () {
    for (final axis in Axis.values) {
      testWidgets('ending a $axis drag during layout is safe', (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        final starts = <bool>[];
        final ends = <bool>[];
        Widget build({VoidCallback? onLayout}) => _TestScrollable(
              axis: axis,
              reverse: false,
              controller: controller,
              onLayout: onLayout,
              handoffs: const {
                AxisDirection.down: ScrollDragHandoff.continuous,
                AxisDirection.right: ScrollDragHandoff.continuous,
              },
              onStart: starts.add,
              onEnd: ends.add,
            );

        await tester.pumpWidget(build());
        final scrollable = find.byType(Scrollable);
        final gesture = await tester.startGesture(tester.getCenter(scrollable));
        final delta =
            axis == Axis.vertical ? const Offset(0, 20) : const Offset(20, 0);
        for (var i = 0; i < 3; i++) {
          await gesture.moveBy(delta);
          await tester.pump();
        }
        expect(starts, [true]);

        var endedDuringLayout = false;
        await tester.pumpWidget(
          build(
            onLayout: () {
              expect(
                SchedulerBinding.instance.schedulerPhase,
                SchedulerPhase.persistentCallbacks,
              );
              endedDuringLayout = true;
              controller.jumpTo(controller.offset);
            },
          ),
        );

        expect(endedDuringLayout, isTrue);
        expect(tester.takeException(), isNull);
        expect(ends, [false]);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(ends, [false]);
      });

      for (final overscroll in [false, true]) {
        for (final end in ['update', 'overscroll', 'end']) {
          testWidgets(
            '$axis layout takeover via overscroll=$overscroll, ending via $end',
            (tester) async {
              final starts = <bool>[];
              final updates = <bool>[];
              final ends = <bool>[];
              Widget build({VoidCallback? onLayout}) => _TestScrollable(
                    axis: axis,
                    reverse: false,
                    onLayout: onLayout,
                    handoffs: const {
                      AxisDirection.down: ScrollDragHandoff.continuous,
                      AxisDirection.right: ScrollDragHandoff.continuous,
                    },
                    onStart: starts.add,
                    onUpdate: updates.add,
                    onEnd: ends.add,
                  );

              await tester.pumpWidget(build());
              final context = tester.element(find.byType(Scrollable));
              final metrics = tester
                  .state<ScrollableState>(
                    find.byType(Scrollable),
                  )
                  .position;
              final delta = axis == Axis.vertical
                  ? const Offset(0, 20)
                  : const Offset(20, 0);
              final details = DragUpdateDetails(
                delta: delta,
                primaryDelta: 20,
                globalPosition: Offset.zero,
              );
              ScrollNotification takeover() => overscroll
                  ? OverscrollNotification(
                      metrics: metrics,
                      context: context,
                      dragDetails: details,
                      overscroll: -20,
                    )
                  : ScrollUpdateNotification(
                      metrics: metrics,
                      context: context,
                      dragDetails: details,
                      scrollDelta: -20,
                    );

              await tester.pumpWidget(
                build(
                  onLayout: () {
                    ScrollStartNotification(
                      metrics: metrics,
                      context: context,
                      dragDetails: DragStartDetails(),
                    ).dispatch(context);
                    takeover().dispatch(context);
                    takeover().dispatch(context);
                    switch (end) {
                      case 'update':
                        ScrollUpdateNotification(
                          metrics: metrics,
                          context: context,
                          dragDetails: DragUpdateDetails(
                            delta: -delta,
                            primaryDelta: -20,
                            globalPosition: Offset.zero,
                          ),
                          scrollDelta: 20,
                        ).dispatch(context);
                      case 'overscroll':
                        OverscrollNotification(
                          metrics: metrics,
                          context: context,
                          overscroll: -20,
                        ).dispatch(context);
                      case 'end':
                        ScrollEndNotification(
                          metrics: metrics,
                          context: context,
                        ).dispatch(context);
                    }
                    ScrollEndNotification(
                      metrics: metrics,
                      context: context,
                    ).dispatch(context);
                  },
                ),
              );

              expect(tester.takeException(), isNull);
              expect(starts, [true]);
              // The reversing update first brings the drag back to rest.
              expect(updates, [true, if (end == 'update') true]);
              expect(ends, [end == 'update']);
              await tester.pumpWidget(build());
              expect(tester.takeException(), isNull);
              final currentContext = tester.element(find.byType(Scrollable));
              final position = tester
                  .state<ScrollableState>(
                    find.byType(Scrollable),
                  )
                  .position;
              final physics = ScrollConfiguration.of(currentContext)
                  .getScrollPhysics(currentContext);
              expect(
                physics.applyBoundaryConditions(position, position.pixels + 20),
                0,
              );
            },
          );
        }
      }
    }

    testWidgets('a restarted drag suppresses the queued end', (tester) async {
      final starts = <bool>[];
      final ends = <bool>[];
      Widget build({VoidCallback? onLayout}) => _TestScrollable(
            axis: Axis.vertical,
            reverse: false,
            onLayout: onLayout,
            handoffs: const {AxisDirection.down: ScrollDragHandoff.continuous},
            onStart: starts.add,
            onEnd: ends.add,
          );
      await tester.pumpWidget(build());
      final context = tester.element(find.byType(Scrollable));
      final metrics =
          tester.state<ScrollableState>(find.byType(Scrollable)).position;
      void start() {
        ScrollStartNotification(
          metrics: metrics,
          context: context,
          dragDetails: DragStartDetails(),
        ).dispatch(context);
        OverscrollNotification(
          metrics: metrics,
          context: context,
          overscroll: -20,
          dragDetails: DragUpdateDetails(
            delta: const Offset(0, 20),
            primaryDelta: 20,
            globalPosition: Offset.zero,
          ),
        ).dispatch(context);
      }

      await tester.pumpWidget(
        build(
          onLayout: () {
            start();
            ScrollEndNotification(metrics: metrics, context: context)
                .dispatch(context);
            start();
          },
        ),
      );
      expect(tester.takeException(), isNull);
      expect(starts, [true, true]);
      expect(ends, isEmpty);
      await tester.pumpWidget(build());
      final currentContext = tester.element(find.byType(Scrollable));
      final position =
          tester.state<ScrollableState>(find.byType(Scrollable)).position;
      final physics = ScrollConfiguration.of(currentContext)
          .getScrollPhysics(currentContext);
      expect(physics.applyBoundaryConditions(position, 20), 20);
      ScrollEndNotification(metrics: position, context: currentContext)
          .dispatch(currentContext);
      await tester.pumpAndSettle();
      expect(ends, [false]);
    });

    testWidgets('queued updates are ignored after disposal', (tester) async {
      final starts = <bool>[];
      final ends = <bool>[];
      await tester.pumpWidget(
        Builder(
          builder: (context) => _TestScrollable(
            axis: Axis.vertical,
            reverse: false,
            handoffs: const {AxisDirection.down: ScrollDragHandoff.continuous},
            onStart: starts.add,
            onEnd: ends.add,
          ),
        ),
      );
      final context = tester.element(find.byType(Scrollable));
      final metrics =
          tester.state<ScrollableState>(find.byType(Scrollable)).position;
      await tester.pumpWidget(
        Builder(
          builder: (_) {
            ScrollStartNotification(
              metrics: metrics,
              context: context,
              dragDetails: DragStartDetails(),
            ).dispatch(context);
            OverscrollNotification(
              metrics: metrics,
              context: context,
              overscroll: -20,
              dragDetails: DragUpdateDetails(
                delta: const Offset(0, 20),
                primaryDelta: 20,
                globalPosition: Offset.zero,
              ),
            ).dispatch(context);
            ScrollEndNotification(metrics: metrics, context: context)
                .dispatch(context);
            return const SizedBox();
          },
        ),
      );
      expect(starts, [true]);
      expect(ends, isEmpty);
      expect(find.byType(ScrollDragDetector), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('physical directions', () {
    for (final (direction, axis, delta, reverse, trailingBoundary) in [
      (
        AxisDirection.up,
        Axis.vertical,
        const Offset(0, -120),
        false,
        true,
      ),
      (
        AxisDirection.down,
        Axis.vertical,
        const Offset(0, 120),
        false,
        false,
      ),
      (
        AxisDirection.left,
        Axis.horizontal,
        const Offset(-120, 0),
        false,
        true,
      ),
      (
        AxisDirection.right,
        Axis.horizontal,
        const Offset(120, 0),
        false,
        false,
      ),
    ]) {
      testWidgets(
        '$direction continuous hands off at its physical boundary',
        (tester) async {
          final starts = <bool>[];
          await tester.pumpWidget(
            _TestScrollable(
              axis: axis,
              reverse: reverse,
              handoffs: {direction: ScrollDragHandoff.continuous},
              onStart: starts.add,
            ),
          );

          final scrollable = find.byType(Scrollable);
          final position = tester.state<ScrollableState>(scrollable).position;
          position.jumpTo(
            trailingBoundary
                ? position.maxScrollExtent
                : position.minScrollExtent,
          );
          await tester.pump();
          final gesture = await tester.startGesture(
            tester.getCenter(scrollable),
          );
          for (var i = 0; i < 10; i++) {
            await gesture.moveBy(delta / 10);
            await tester.pump();
          }
          await gesture.up();

          expect(starts, contains(true));
        },
      );
    }
  });

  group('reversed scrollables', () {
    for (final (direction, axis, delta, trailingBoundary) in [
      (
        AxisDirection.up,
        Axis.vertical,
        const Offset(0, -120),
        false,
      ),
      (
        AxisDirection.down,
        Axis.vertical,
        const Offset(0, 120),
        true,
      ),
      (
        AxisDirection.left,
        Axis.horizontal,
        const Offset(-120, 0),
        false,
      ),
      (
        AxisDirection.right,
        Axis.horizontal,
        const Offset(120, 0),
        true,
      ),
    ]) {
      testWidgets('$direction resolves the correct boundary', (tester) async {
        final starts = <bool>[];
        await tester.pumpWidget(
          _TestScrollable(
            axis: axis,
            reverse: true,
            handoffs: {direction: ScrollDragHandoff.continuous},
            onStart: starts.add,
          ),
        );

        final scrollable = find.byType(Scrollable);
        final position = tester.state<ScrollableState>(scrollable).position;
        position.jumpTo(
          trailingBoundary
              ? position.maxScrollExtent
              : position.minScrollExtent,
        );
        await tester.pump();

        final gesture = await tester.startGesture(tester.getCenter(scrollable));
        for (var i = 0; i < 10; i++) {
          await gesture.moveBy(delta / 10);
          await tester.pump();
        }
        await gesture.up();

        expect(starts, contains(true));
      });
    }
  });

  testWidgets('movement toward rest is dragged before the child scrolls',
      (tester) async {
    final starts = <bool>[];
    await tester.pumpWidget(
      _TestScrollable(
        axis: Axis.vertical,
        reverse: false,
        offsetFromRest: () => 100,
        onStart: starts.add,
      ),
    );

    final scrollable = find.byType(Scrollable);
    final position = tester.state<ScrollableState>(scrollable).position;
    position.jumpTo(500);
    await tester.pump();
    final initialPixels = position.pixels;

    await tester.drag(scrollable, const Offset(0, -120));

    expect(position.pixels, initialPixels);
    expect(starts, contains(true));
  });

  testWidgets(
    'gestureStart does not take over after scrolling to the boundary',
    (tester) async {
      final starts = <bool>[];
      await tester.pumpWidget(
        _TestScrollable(
          axis: Axis.vertical,
          reverse: false,
          handoffs: const {
            AxisDirection.down: ScrollDragHandoff.gestureStart,
          },
          onStart: starts.add,
        ),
      );

      final scrollable = find.byType(Scrollable);
      final position = tester.state<ScrollableState>(scrollable).position;
      position.jumpTo(200);
      await tester.pump();

      final gesture = await tester.startGesture(tester.getCenter(scrollable));
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(const Offset(0, 30));
        await tester.pump();
      }
      await gesture.up();

      expect(position.pixels, lessThanOrEqualTo(position.minScrollExtent));
      expect(starts, isEmpty);

      final boundaryGesture =
          await tester.startGesture(tester.getCenter(scrollable));
      for (var i = 0; i < 5; i++) {
        await boundaryGesture.moveBy(const Offset(0, 20));
        await tester.pump();
      }
      await boundaryGesture.up();

      expect(starts, contains(true));
    },
  );

  testWidgets(
    'a detector on another axis lets an ancestor take a drag from a '
    'scrollable it wraps',
    (tester) async {
      final starts = <bool>[];
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ScrollDragDetector(
            down: ScrollDragHandoff.gestureStart,
            onVerticalDragStart: (details, didScroll) => starts.add(didScroll),
            child: ScrollDragDetector(
              left: ScrollDragHandoff.gestureStart,
              right: ScrollDragHandoff.gestureStart,
              onHorizontalDragStart: (details, didScroll) {},
              child: ListView.builder(
                itemExtent: 40,
                itemCount: 100,
                itemBuilder: (context, index) => const SizedBox(),
              ),
            ),
          ),
        ),
      );

      final gesture =
          await tester.startGesture(tester.getCenter(find.byType(ListView)));
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(0, 20));
        await tester.pump();
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(starts, [true]);
    },
  );

  testWidgets(
    'gestureStart does not take over while an outer nested scrollable is '
    'away from rest',
    (tester) async {
      final starts = <bool>[];
      final outer = ScrollController();
      addTearDown(outer.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ScrollDragDetector(
            down: ScrollDragHandoff.gestureStart,
            onVerticalDragStart: (details, didScroll) => starts.add(didScroll),
            child: NestedScrollView(
              controller: outer,
              headerSliverBuilder: (context, innerBoxIsScrolled) => const [
                SliverToBoxAdapter(child: SizedBox(height: 300)),
              ],
              body: ListView.builder(
                itemExtent: 40,
                itemCount: 100,
                itemBuilder: (context, index) => const SizedBox(),
              ),
            ),
          ),
        ),
      );

      outer.jumpTo(200);
      await tester.pump();

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(NestedScrollView)),
      );
      for (var i = 0; i < 15; i++) {
        await gesture.moveBy(const Offset(0, 30));
        await tester.pump();
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(starts, isEmpty);
      expect(outer.offset, 0);
    },
  );

  testWidgets(
    'gestureStart takes over from a scrollable at rest while a sibling is '
    'still flinging',
    (tester) async {
      final starts = <bool>[];
      final flung = ScrollController(initialScrollOffset: 1000);
      addTearDown(flung.dispose);
      Widget list(Key key, [ScrollController? controller]) {
        return Expanded(
          child: ListView.builder(
            key: key,
            controller: controller,
            itemExtent: 40,
            itemCount: 100,
            itemBuilder: (context, index) => const SizedBox(),
          ),
        );
      }

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ScrollDragDetector(
            down: ScrollDragHandoff.gestureStart,
            onVerticalDragStart: (details, didScroll) => starts.add(didScroll),
            child: Column(
              children: [
                list(const Key('flung'), flung),
                list(const Key('resting')),
              ],
            ),
          ),
        ),
      );

      await tester.fling(
        find.byKey(const Key('flung')),
        const Offset(0, -200),
        3000,
      );
      await tester.pump(const Duration(milliseconds: 16));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('resting'))),
      );
      expect(flung.position.isScrollingNotifier.value, isTrue);
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(0, 20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(starts, isNotEmpty);
    },
  );

  testWidgets('a direction without a handoff stays with the child',
      (tester) async {
    final starts = <bool>[];
    await tester.pumpWidget(
      _TestScrollable(
        axis: Axis.vertical,
        reverse: false,
        onStart: starts.add,
      ),
    );

    await tester.drag(find.byType(Scrollable), const Offset(0, 120));

    expect(starts, isEmpty);
  });

  group('returning to the boundary without lifting the pointer', () {
    for (final handoff in [
      ScrollDragHandoff.gestureStart,
      ScrollDragHandoff.continuous,
    ]) {
      for (final axisDirection in AxisDirection.values) {
        for (final trailing in [false, true]) {
          final direction =
              trailing ? flipAxisDirection(axisDirection) : axisDirection;
          final axis = axisDirectionToAxis(axisDirection);
          final reverse = axisDirection == AxisDirection.up ||
              axisDirection == AxisDirection.left;
          final sign = direction == AxisDirection.down ||
                  direction == AxisDirection.right
              ? 1.0
              : -1.0;
          final towardsBoundary =
              axis == Axis.vertical ? Offset(0, sign) : Offset(sign, 0);

          testWidgets('$handoff at $axisDirection trailing=$trailing',
              (tester) async {
            final starts = <bool>[];
            final updates = <bool>[];
            await tester.pumpWidget(
              _TestScrollable(
                axis: axis,
                reverse: reverse,
                handoffs: {direction: handoff},
                onStart: starts.add,
                onUpdate: updates.add,
              ),
            );

            final scrollable = find.byType(Scrollable);
            final position = tester.state<ScrollableState>(scrollable).position;
            final boundary =
                trailing ? position.maxScrollExtent : position.minScrollExtent;
            if (trailing) {
              position.jumpTo(boundary);
              await tester.pump();
            }
            expect(position.pixels, boundary);

            final gesture =
                await tester.startGesture(tester.getCenter(scrollable));
            for (var i = 0; i < 6; i++) {
              await gesture.moveBy(towardsBoundary * -20);
              await tester.pump();
            }
            expect((position.pixels - boundary).abs(), greaterThan(50));
            expect(starts, isEmpty);

            // Small steps expose a handoff that freezes short of the boundary.
            for (var i = 0; i < 30; i++) {
              await gesture.moveBy(towardsBoundary * 7);
              await tester.pump();
            }
            expect(starts, [true]);
            expect(updates, isNotEmpty);
            expect(updates, everyElement(isTrue));
            expect(
              tester.state<ScrollableState>(scrollable).position.pixels,
              boundary,
            );
            await gesture.up();
            await tester.pumpAndSettle();

            // A fresh gesture must still drag without stranding the scrollable.
            starts.clear();
            updates.clear();
            final nextGesture =
                await tester.startGesture(tester.getCenter(scrollable));
            for (var i = 0; i < 5; i++) {
              await nextGesture.moveBy(towardsBoundary * 20);
              await tester.pump();
            }
            await nextGesture.up();
            await tester.pumpAndSettle();
            expect(starts, [true]);
            expect(updates, isNotEmpty);
            expect(
              tester.state<ScrollableState>(scrollable).position.pixels,
              boundary,
            );
          });
        }
      }
    }
  });

  testWidgets(
    'continuous can reach a boundary, take over, then return to scrolling',
    (tester) async {
      final starts = <bool>[];
      final ends = <bool>[];
      await tester.pumpWidget(
        _TestScrollable(
          axis: Axis.vertical,
          reverse: false,
          handoffs: const {AxisDirection.up: ScrollDragHandoff.continuous},
          onStart: starts.add,
          onEnd: ends.add,
        ),
      );

      final scrollable = find.byType(Scrollable);
      final gesture = await tester.startGesture(tester.getCenter(scrollable));
      for (var i = 0; i < 140; i++) {
        await gesture.moveBy(const Offset(0, -30));
        await tester.pump();
      }
      final position = tester.state<ScrollableState>(scrollable).position;

      expect(position.pixels, closeTo(position.maxScrollExtent, 20));
      expect(starts, contains(true));

      // Reverse the same gesture. The parent drag comes back to where it
      // began, then it ends and scrolling resumes.
      for (var i = 0; i < 40; i++) {
        await gesture.moveBy(const Offset(0, 30));
        await tester.pump();
      }
      await gesture.up();

      expect(ends, contains(true));
      expect(
        tester.state<ScrollableState>(scrollable).position.pixels,
        lessThan(position.maxScrollExtent),
      );
    },
  );

  testWidgets('gestureStart can retake the same gesture', (tester) async {
    final starts = <bool>[];
    final ends = <bool>[];
    await tester.pumpWidget(
      _TestScrollable(
        axis: Axis.vertical,
        reverse: false,
        handoffs: const {
          AxisDirection.down: ScrollDragHandoff.gestureStart,
        },
        onStart: starts.add,
        onEnd: ends.add,
      ),
    );

    final scrollable = find.byType(Scrollable);
    final gesture = await tester.startGesture(tester.getCenter(scrollable));
    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
    }
    expect(starts, hasLength(1));

    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump();
    }
    expect(ends, contains(true));

    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
    }
    await gesture.up();

    expect(starts.length, greaterThanOrEqualTo(2));
  });

  testWidgets('routing on an untracked axis does not intercept scrolling',
      (tester) async {
    final starts = <bool>[];
    await tester.pumpWidget(
      _TestScrollable(
        axis: Axis.horizontal,
        callbackAxis: Axis.vertical,
        reverse: false,
        handoffs: const {AxisDirection.left: ScrollDragHandoff.continuous},
        offsetFromRest: () => 100,
        onStart: starts.add,
      ),
    );

    final scrollable = find.byType(Scrollable);
    final position = tester.state<ScrollableState>(scrollable).position;
    position.jumpTo(500);
    await tester.pump();

    await tester.drag(scrollable, const Offset(-120, 0));

    expect(starts, isEmpty);
    expect(
      tester.state<ScrollableState>(scrollable).position.pixels,
      greaterThan(500),
    );
  });

  group('release velocity', () {
    for (final reverse in [false, true]) {
      testWidgets('stays physical when reverse=$reverse', (tester) async {
        final ends = <DragEndDetails>[];
        await tester.pumpWidget(
          _TestScrollable(
            axis: Axis.vertical,
            reverse: reverse,
            offsetFromRest: () => 100,
            onStart: (_) {},
            onEndDetails: ends.add,
          ),
        );

        await tester.fling(
          find.byType(Scrollable),
          const Offset(0, -200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(ends, isNotEmpty);
        expect(ends.last.primaryVelocity, lessThanOrEqualTo(0));
      });
    }
  });

  testWidgets('reaching rest takes effect during an active gesture',
      (tester) async {
    final starts = <bool>[];
    final ends = <bool>[];
    var offsetFromRest = 100.0;

    await tester.pumpWidget(
      _TestScrollable(
        axis: Axis.vertical,
        reverse: false,
        offsetFromRest: () => offsetFromRest,
        onStart: starts.add,
        onEnd: ends.add,
      ),
    );

    final scrollable = find.byType(Scrollable);
    final position = tester.state<ScrollableState>(scrollable).position;
    position.jumpTo(500);
    await tester.pump();
    final gesture = await tester.startGesture(tester.getCenter(scrollable));
    for (var i = 0; i < 3; i++) {
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump();
    }
    expect(starts, contains(true));

    // Nothing rebuilds the detector: it asks where the dragged widget is.
    offsetFromRest = 0;
    for (var i = 0; i < 3; i++) {
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump();
    }
    await gesture.up();

    expect(ends, contains(true));
    expect(
      tester.state<ScrollableState>(scrollable).position.pixels,
      greaterThan(500),
    );
  });

  group('inherited scroll behavior', () {
    test('compares matching parent delegates safely', () {
      const behavior = ScrollDragBehavior(
        parent: _TypedScrollBehavior(ClampingScrollPhysics()),
      );
      expect(behavior.shouldNotify(const ScrollBehavior()), isTrue);
      expect(behavior.shouldNotify(behavior), isFalse);
      expect(
        behavior.shouldNotify(
          const ScrollDragBehavior(
            parent: _TypedScrollBehavior(BouncingScrollPhysics()),
          ),
        ),
        isTrue,
      );
      expect(
        behavior.shouldNotify(
          ScrollDragBehavior(parent: const ScrollBehavior().copyWith()),
        ),
        isTrue,
      );
    });

    testWidgets('delegates consumer settings outside a detector',
        (tester) async {
      const child = SizedBox();
      final behavior = const ScrollDragBehavior(
        parent: _TypedScrollBehavior(ClampingScrollPhysics()),
      ).copyWith(
        scrollbars: false,
        overscroll: false,
        physics: const BouncingScrollPhysics(),
        dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
        pointerAxisModifiers: {LogicalKeyboardKey.controlLeft},
        multitouchDragStrategy: MultitouchDragStrategy.sumAllPointers,
        platform: TargetPlatform.iOS,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      );
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: child,
        ),
      );
      final context = tester.element(find.byWidget(child));
      expect(behavior.getScrollPhysics(context), isA<BouncingScrollPhysics>());
      expect(
        behavior.dragDevices,
        {PointerDeviceKind.touch, PointerDeviceKind.mouse},
      );
      expect(behavior.pointerAxisModifiers, {LogicalKeyboardKey.controlLeft});
      expect(behavior.getPlatform(context), TargetPlatform.iOS);
      expect(
        behavior.getMultitouchDragStrategy(context),
        MultitouchDragStrategy.sumAllPointers,
      );
      expect(
        behavior.getKeyboardDismissBehavior(context),
        ScrollViewKeyboardDismissBehavior.onDrag,
      );
      const details = ScrollableDetails(direction: AxisDirection.down);
      expect(behavior.buildScrollbar(context, child, details), same(child));
      expect(
        behavior.buildOverscrollIndicator(context, child, details),
        same(child),
      );
    });

    for (final inherited in [false, true]) {
      testWidgets(
          'child override inherited=$inherited preserves the drag toward rest',
          (tester) async {
        final starts = <bool>[];
        await tester.pumpWidget(
          _TestScrollable(
            axis: Axis.vertical,
            reverse: false,
            offsetFromRest: () => 100,
            onStart: starts.add,
            scrollBehavior: const ScrollDragBehavior(
              parent: ScrollBehavior(),
            ).copyWith(physics: const BouncingScrollPhysics()),
            inheritScrollBehavior: inherited,
          ),
        );

        final scrollable = find.byType(Scrollable);
        final position = tester.state<ScrollableState>(scrollable).position;
        position.jumpTo(400);
        await tester.pumpAndSettle();
        final gesture = await tester.startGesture(tester.getCenter(scrollable));
        await gesture.moveBy(const Offset(0, -100));
        await tester.pump();
        await gesture.moveBy(const Offset(0, -40));
        await tester.pump();

        expect(starts, contains(true));
        expect(tester.state<ScrollableState>(scrollable).position.pixels, 400);

        await gesture.moveBy(const Offset(0, 100));
        await tester.pump();
        await gesture.moveBy(const Offset(0, 40));
        await tester.pump();
        expect(
          tester.state<ScrollableState>(scrollable).position.pixels,
          lessThan(400),
        );
        await gesture.up();
        expect(tester.takeException(), isNull);
      });

      testWidgets('child override inherited=$inherited preserves handoff',
          (tester) async {
        final starts = <bool>[];
        await tester.pumpWidget(
          _TestScrollable(
            axis: Axis.vertical,
            reverse: false,
            handoffs: const {AxisDirection.down: ScrollDragHandoff.continuous},
            onStart: starts.add,
            scrollBehavior: const ScrollDragBehavior(
              parent: ScrollBehavior(),
            ).copyWith(physics: const ClampingScrollPhysics()),
            inheritScrollBehavior: inherited,
          ),
        );

        final scrollable = find.byType(Scrollable);
        final gesture = await tester.startGesture(tester.getCenter(scrollable));
        for (var i = 0; i < 8; i++) {
          await gesture.moveBy(const Offset(0, -20));
          await tester.pump();
        }
        expect(
          tester.state<ScrollableState>(scrollable).position.pixels,
          greaterThan(0),
        );
        expect(starts, isEmpty);

        for (var i = 0; i < 12; i++) {
          await gesture.moveBy(const Offset(0, 20));
          await tester.pump();
        }
        expect(starts, contains(true));
        expect(tester.state<ScrollableState>(scrollable).position.pixels, 0);

        for (var i = 0; i < 6; i++) {
          await gesture.moveBy(const Offset(0, -20));
          await tester.pump();
        }
        expect(
          tester.state<ScrollableState>(scrollable).position.pixels,
          greaterThan(0),
        );
        await gesture.up();
        expect(tester.takeException(), isNull);
      });
    }

    for (final handoff in ScrollDragHandoff.values) {
      testWidgets('$handoff hands off with a copied behavior', (tester) async {
        final starts = <bool>[];
        await tester.pumpWidget(
          ScrollConfiguration(
            behavior: const ScrollBehavior().copyWith(scrollbars: false),
            child: _TestScrollable(
              axis: Axis.vertical,
              reverse: false,
              handoffs: {AxisDirection.down: handoff},
              onStart: starts.add,
            ),
          ),
        );

        final scrollable = find.byType(Scrollable);
        await tester.drag(scrollable, const Offset(0, 120));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(starts, isNotEmpty);
        expect(tester.state<ScrollableState>(scrollable).position.pixels, 0);

        await tester.drag(scrollable, const Offset(0, -120));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          tester.state<ScrollableState>(scrollable).position.pixels,
          greaterThan(0),
        );
      });
    }

    testWidgets('updates physics across parent behavior types', (tester) async {
      for (final (behavior, physicsMatcher) in [
        (
          const ScrollBehavior().copyWith(
            physics: const ClampingScrollPhysics(),
          ),
          isA<ClampingScrollPhysics>(),
        ),
        (
          const _TypedScrollBehavior(ClampingScrollPhysics()),
          isA<ClampingScrollPhysics>(),
        ),
        (
          const _TypedScrollBehavior(BouncingScrollPhysics()),
          isA<BouncingScrollPhysics>(),
        ),
        (
          const ScrollBehavior().copyWith(
            physics: const BouncingScrollPhysics(),
          ),
          isA<BouncingScrollPhysics>(),
        ),
      ]) {
        await tester.pumpWidget(
          ScrollConfiguration(
            behavior: behavior,
            child: _TestScrollable(
              axis: Axis.vertical,
              reverse: false,
              offsetFromRest: () => 100,
              onStart: (_) {},
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        var physics = tester
            .state<ScrollableState>(find.byType(Scrollable))
            .position
            .physics;
        while (physics.parent != null) {
          physics = physics.parent!;
        }
        expect(physics, physicsMatcher);
      }
    });
  });

  group('coming back to rest', () {
    testWidgets(
        'a reversed drag stays with the detector until it is back where it '
        'began, then the list scrolls', (tester) async {
      final panel = _PanelState();
      await tester.pumpWidget(_Panel(state: panel));

      final gesture = await tester.startGesture(const Offset(150, 150));
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(0, 20));
        await tester.pump();
      }
      final pulled = panel.offset;
      expect(pulled, greaterThan(0));

      // A wobble back and on again never drops the drag.
      await gesture.moveBy(const Offset(0, -3));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
      expect(panel.offset, greaterThan(pulled));
      expect(panel.ends, isEmpty);

      // Halfway back the panel has followed, and the list hasn't moved.
      await gesture.moveBy(Offset(0, -panel.offset / 2));
      await tester.pump();
      expect(panel.offset, greaterThan(0));
      expect(panel.offset, lessThan(pulled));
      expect(panel.scroll.offset, 0);
      expect(panel.ends, isEmpty);

      // Past where it began the panel stops at rest, and the list takes the
      // same gesture.
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump();
      }
      expect(panel.offset, 0);
      expect(panel.ends, [true]);
      expect(panel.scroll.offset, greaterThan(0));

      // Back down again it scrolls to the top, then pulls the panel again.
      for (var i = 0; i < 15; i++) {
        await gesture.moveBy(const Offset(0, 20));
        await tester.pump();
      }
      expect(panel.scroll.offset, 0);
      expect(panel.offset, greaterThan(0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(panel.ends, [true, false]);
    });

    testWidgets(
        'a panel that stops short of the pointer gives the gesture back as '
        'soon as it is at rest', (tester) async {
      // The panel can only be pulled a little way, so the pointer travels
      // much further down than it does.
      final panel = _PanelState(reach: 30);
      await tester.pumpWidget(_Panel(state: panel, reportsOffset: true));

      final gesture = await tester.startGesture(const Offset(150, 150));
      for (var i = 0; i < 8; i++) {
        await gesture.moveBy(const Offset(0, 20));
        await tester.pump();
      }
      expect(panel.offset, 30);

      // It is back at rest long before the pointer is back where it began.
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump();
      }
      expect(panel.offset, 0);
      expect(panel.ends, [true]);
      expect(panel.scroll.offset, greaterThan(0));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets(
        'a panel away from rest when the gesture starts is dragged back '
        'before the list scrolls', (tester) async {
      // Left there by an earlier gesture, or resting there.
      final panel = _PanelState()..offset = 100;
      await tester.pumpWidget(_Panel(state: panel, reportsOffset: true));

      final gesture = await tester.startGesture(const Offset(150, 150));
      for (var i = 0; i < 4; i++) {
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump();
      }
      expect(panel.offset, lessThan(100));
      expect(panel.offset, greaterThan(0));
      expect(panel.scroll.offset, 0);

      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump();
      }
      expect(panel.offset, 0);
      expect(panel.scroll.offset, greaterThan(0));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets(
        'a drag passes through rest when the other direction hands off too',
        (tester) async {
      // A short list is at both of its edges, like the body of a card that
      // can be thrown away up or down.
      final panel = _PanelState();
      await tester.pumpWidget(
        _Panel(
          state: panel,
          itemCount: 3,
          up: ScrollDragHandoff.gestureStart,
        ),
      );

      final gesture = await tester.startGesture(const Offset(150, 150));
      for (var i = 0; i < 4; i++) {
        await gesture.moveBy(const Offset(0, 20));
        await tester.pump();
      }
      expect(panel.offset, greaterThan(0));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump();
      }
      expect(panel.offset, lessThan(0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(panel.ends.last, isFalse);
    });
  });

  testWidgets(
      'a text field survives a drag handed to the detector and back, '
      'and still takes input', (tester) async {
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    var panel = 0.0;
    var ended = false;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => StatefulBuilder(
          builder: (context, setState) => Transform.translate(
            offset: Offset(0, panel),
            child: ScrollDragDetector(
              down: ScrollDragHandoff.gestureStart,
              onVerticalDragUpdate: (details, _) =>
                  setState(() => panel += details.delta.dy),
              onVerticalDragEnd: (_, __) => ended = true,
              child: ListView(
                children: [
                  EditableText(
                    controller: text,
                    focusNode: focus,
                    style: const TextStyle(fontSize: 14),
                    cursorColor: const Color(0xFF000000),
                    backgroundCursorColor: const Color(0xFF808080),
                  ),
                  for (var i = 0; i < 40; i++)
                    SizedBox(height: 50, child: Text('Row $i')),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // Pull the list down past its top: the detector takes the drag and
    // moves the panel. Then push back up past where it started, without
    // lifting: the drag goes back to the list, which scrolls.
    final gesture = await tester.startGesture(const Offset(200, 300));
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
    }
    expect(panel, greaterThan(0));
    for (var i = 0; i < 16; i++) {
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump();
    }
    expect(ended, isTrue);
    expect(find.text('Row 0').hitTestable(), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // The field still works once it is scrolled back into view.
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(EditableText));
    await tester.enterText(find.byType(EditableText), 'still here');
    await tester.pump();
    expect(text.text, 'still here');
    expect(tester.takeException(), isNull);
  });
}

class _TypedScrollBehavior extends ScrollBehavior {
  const _TypedScrollBehavior(this.physics);

  final ScrollPhysics physics;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => physics;

  @override
  bool shouldNotify(covariant _TypedScrollBehavior oldDelegate) =>
      physics != oldDelegate.physics;
}

class _TestScrollable extends StatelessWidget {
  const _TestScrollable({
    required this.axis,
    required this.reverse,
    required this.onStart,
    this.onUpdate,
    this.onEnd,
    this.onEndDetails,
    this.callbackAxis,
    this.scrollBehavior,
    this.inheritScrollBehavior = false,
    this.controller,
    this.onLayout,
    this.handoffs = const {},
    this.offsetFromRest,
  });

  final Axis axis;
  final Axis? callbackAxis;
  final ScrollBehavior? scrollBehavior;
  final bool inheritScrollBehavior;
  final ScrollController? controller;
  final VoidCallback? onLayout;
  final bool reverse;
  final ValueChanged<bool> onStart;
  final ValueChanged<bool>? onUpdate;
  final ValueChanged<bool>? onEnd;
  final ValueChanged<DragEndDetails>? onEndDetails;
  final Map<AxisDirection, ScrollDragHandoff> handoffs;

  /// Where the dragged widget is along [axis].
  final ValueGetter<double>? offsetFromRest;

  @override
  Widget build(BuildContext context) {
    final effectiveCallbackAxis = callbackAxis ?? axis;
    final scrollable = !inheritScrollBehavior && scrollBehavior != null
        ? CustomScrollView(
            controller: controller,
            scrollBehavior: scrollBehavior,
            scrollDirection: axis,
            reverse: reverse,
            slivers: [
              SliverFixedExtentList(
                itemExtent: 40,
                delegate: SliverChildBuilderDelegate(
                  (context, index) => const SizedBox(),
                  childCount: 100,
                ),
              ),
            ],
          )
        : ListView.builder(
            controller: controller,
            scrollDirection: axis,
            reverse: reverse,
            itemExtent: 40,
            itemCount: 100,
            itemBuilder: (context, index) => const SizedBox(),
          );
    final detector = ScrollDragDetector(
      up: handoffs[AxisDirection.up],
      down: handoffs[AxisDirection.down],
      left: handoffs[AxisDirection.left],
      right: handoffs[AxisDirection.right],
      verticalOffsetFromRest: axis == Axis.vertical ? offsetFromRest : null,
      horizontalOffsetFromRest: axis == Axis.horizontal ? offsetFromRest : null,
      onVerticalDragStart: effectiveCallbackAxis == Axis.vertical
          ? (details, didScroll) => onStart(didScroll)
          : null,
      onVerticalDragUpdate: effectiveCallbackAxis == Axis.vertical
          ? (details, wouldScroll) => onUpdate?.call(wouldScroll)
          : null,
      onVerticalDragEnd: effectiveCallbackAxis == Axis.vertical
          ? (details, willScroll) {
              onEnd?.call(willScroll);
              onEndDetails?.call(details);
            }
          : null,
      onHorizontalDragStart: effectiveCallbackAxis == Axis.horizontal
          ? (details, didScroll) => onStart(didScroll)
          : null,
      onHorizontalDragUpdate: effectiveCallbackAxis == Axis.horizontal
          ? (details, wouldScroll) => onUpdate?.call(wouldScroll)
          : null,
      onHorizontalDragEnd: effectiveCallbackAxis == Axis.horizontal
          ? (details, willScroll) {
              onEnd?.call(willScroll);
              onEndDetails?.call(details);
            }
          : null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          onLayout?.call();
          return inheritScrollBehavior && scrollBehavior != null
              ? ScrollConfiguration(
                  behavior: scrollBehavior!,
                  child: scrollable,
                )
              : scrollable;
        },
      ),
    );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        width: 300,
        height: 300,
        child: detector,
      ),
    );
  }
}

/// Where a [_Panel] is, and what its detector told it.
class _PanelState {
  _PanelState({this.reach = double.infinity});

  /// How far the panel can be moved from rest, either way.
  final double reach;

  final scroll = ScrollController();

  /// How far below rest the panel is.
  double offset = 0;

  /// The `willScroll` of every drag end.
  final ends = <bool>[];
}

/// A list in a panel that is dragged down from rest, like a sheet.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.state,
    this.reportsOffset = false,
    this.itemCount = 100,
    this.up,
  });

  final _PanelState state;

  /// Whether the panel tells its detector where it is, rather than leaving it
  /// to follow the pointer.
  final bool reportsOffset;
  final int itemCount;
  final ScrollDragHandoff? up;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 300,
          height: 300,
          child: ScrollDragDetector(
            up: up,
            down: ScrollDragHandoff.gestureStart,
            verticalOffsetFromRest: reportsOffset ? () => state.offset : null,
            onVerticalDragUpdate: (details, _) {
              final next = state.offset + details.primaryDelta!;
              state.offset = next.clamp(
                up == null ? 0.0 : -state.reach,
                state.reach,
              );
            },
            onVerticalDragEnd: (_, willScroll) => state.ends.add(willScroll),
            child: ListView.builder(
              controller: state.scroll,
              itemExtent: 40,
              itemCount: itemCount,
              itemBuilder: (context, index) => const SizedBox(),
            ),
          ),
        ),
      ),
    );
  }
}
