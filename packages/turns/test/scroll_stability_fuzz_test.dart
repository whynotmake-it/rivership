// Seeded fuzzing of everything a thread does while it is scrolled: rows
// resize, come, go, get a new identity or a new subtree, in every state the
// scroll position can be in. Each family states one promise and checks it on
// every frame.
//
// A failure names its seed. Run more seeds, or one, with
// `--dart-define=FUZZ_SEEDS=500` and `--dart-define=FUZZ_FIRST=1234`.
import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fuzz/world.dart';

const _seeds = int.fromEnvironment('FUZZ_SEEDS', defaultValue: 60);
const _first = int.fromEnvironment('FUZZ_FIRST');

/// How far a row may be from where it is promised to be.
const _tolerance = 1.0;

enum _Motion {
  idle,
  held,
  drag,
  dragRelease,
  fling,
  wheel,
  animateTo,
  scrollTo,
}

class _Frame {
  _Frame(
    World world,
    this.lo,
    this.hi, {
    required this.above,
    required this.below,
    required this.animating,
  }) : rows = world.onScreen(),
       fromTop = world.fromTop,
       fromBottom = world.fromBottom;

  final Map<int, Rect> rows;
  final double fromTop;
  final double fromBottom;

  /// The rows no change so far lies between and the screen: [lo]..[hi].
  final int lo;
  final int hi;

  /// Whether anything changed above or below the screen so far.
  final bool above;
  final bool below;

  /// Whether the animation the scroll started is still running.
  final bool animating;
}

class _Trace {
  final frames = <_Frame>[];
  late Map<int, Rect> landed;
  late double fromTop;
  late double fromBottom;
  Object? error;
  late World world;
  late _Motion motion;
  int? target;
  bool animating = false;
  Rect? landedTarget;
}

/// Scrolls a thread in one of the ways a thread is scrolled, from somewhere
/// drawn from [seed]. With [mutate], rows off screen change while it does.
Future<_Trace> _scroll(
  WidgetTester tester,
  int seed, {
  required bool mutate,
  bool onScreenToo = false,
}) async {
  final trace = _Trace();
  final world = trace.world = World(tester, seed);
  // Drives the scrolling: drawn the same with and without mutations.
  final script = Random(seed * 31 + 7);
  final motion = trace.motion = _motionOf(seed);
  await world.open();
  final position = world.position;
  final extent = position.maxScrollExtent - position.minScrollExtent;
  final start = switch (script.nextInt(7)) {
    0 => 0.0,
    1 => extent,
    2 => -position.minScrollExtent,
    3 => extent - 40,
    _ => script.nextDouble() * extent,
  };
  world.controller.jumpTo(position.minScrollExtent + start);
  await tester.pumpAndSettle();

  final direction = script.nextBool() ? 1.0 : -1.0;
  final releaseAt = 8 + script.nextInt(12);
  TestGesture? finger;
  switch (motion) {
    case _Motion.idle || _Motion.wheel:
      break;
    case _Motion.held:
      finger = await tester.startGesture(viewport.center(Offset.zero));
      await tester.pump(frame);
    case _Motion.drag || _Motion.dragRelease:
      finger = await tester.startGesture(viewport.center(Offset.zero));
      await finger.moveBy(Offset(0, 30 * direction));
      await tester.pump(frame);
    case _Motion.fling:
      await tester.fling(
        find.byType(Scrollable),
        Offset(0, direction * (60 + script.nextInt(140))),
        600 + script.nextInt(6000).toDouble(),
      );
    case _Motion.animateTo:
      final to = (position.pixels + direction * (200 + script.nextInt(2500)))
          .clamp(position.minScrollExtent, position.maxScrollExtent);
      trace.animating = true;
      unawaited(
        world.controller
            .animateTo(
              to,
              duration: Duration(milliseconds: 250 + script.nextInt(600)),
              curve: Curves.easeInOut,
            )
            .whenComplete(() => trace.animating = false),
      );
    case _Motion.scrollTo:
      final base = world.ids.where((id) => id < 100000).toList();
      trace.target = base[script.nextInt(base.length)];
      unawaited(world.controller.scrollTo(trace.target!));
  }

  var lo = -1 << 30;
  var hi = 1 << 30;
  var above = false;
  var below = false;
  for (var i = 0; i < 48; i++) {
    final changes = script.nextInt(3) == 0;
    final side = script.nextBool() ? Side.above : Side.below;
    if (changes && mutate) {
      for (var n = world.random.nextInt(3) == 0 ? 2 : 1; n > 0; n--) {
        final at = onScreenToo && world.random.nextBool()
            ? Side.onScreen
            : n == 2
            ? Side.values[world.random.nextInt(2)]
            : side;
        final before = List.of(world.ids);
        final touched = world.mutate(at, margin: 160);
        if (touched == null) continue;
        world.log.last = 'frame $i, ${at.name}: ${world.log.last}';
        if (at == Side.above) {
          above = true;
          for (var j = touched.to; j < before.length; j++) {
            if (before[j] < 100000) {
              lo = max(lo, before[j]);
              break;
            }
          }
        } else if (at == Side.below) {
          below = true;
          for (var j = touched.from - 1; j >= 0; j--) {
            if (before[j] < 100000) {
              hi = min(hi, before[j]);
              break;
            }
          }
        }
      }
    }
    switch (motion) {
      case _Motion.drag:
        await finger!.moveBy(Offset(0, direction * script.nextInt(40) - 8));
      case _Motion.dragRelease when i < releaseAt:
        await finger!.moveBy(Offset(0, direction * (10 + script.nextInt(30))));
      case _Motion.dragRelease when i == releaseAt:
        await finger!.up();
        finger = null;
      case _Motion.wheel when script.nextBool():
        await wheel(tester, direction * (20 + script.nextInt(120)));
      case _:
        break;
    }
    await tester.pump(frame);
    trace.error ??= tester.takeException();
    trace.frames.add(
      _Frame(
        world,
        lo,
        hi,
        above: above,
        below: below,
        animating: trace.animating,
      ),
    );
  }
  await finger?.up();
  try {
    await tester.pumpAndSettle();
  } on Object catch (error) {
    trace.error ??= error;
  }
  trace
    ..error ??= tester.takeException()
    ..landed = world.onScreen()
    // A row with no height is on no screen, and still somewhere.
    ..landedTarget = switch (trace.target) {
      final target? => world.rectOf(target),
      null => null,
    }
    ..fromTop = world.fromTop
    ..fromBottom = world.fromBottom;
  // Leave nothing of this thread for the next one of the same test.
  await tester.pumpWidget(const SizedBox());
  return trace;
}

_Motion _motionOf(int seed) => _Motion.values[seed % _Motion.values.length];

/// What is wrong with a thread at rest, whatever happened to it: it is past
/// an edge, or its rows are not one after the other across the screen.
String? _atRestFault(_Trace trace) {
  if (trace.error case final error?) return 'threw: $error';
  if (trace.fromTop < -_tolerance || trace.fromBottom < -_tolerance) {
    return 'rests past an edge: ${trace.fromTop} from the top, '
        '${trace.fromBottom} from the bottom';
  }
  final rows = trace.landed.values.toList();
  if (rows.isEmpty) return 'rests on a blank screen';
  final spacing = trace.world.config.spacing;
  for (var i = 1; i < rows.length; i++) {
    final gap = rows[i].top - rows[i - 1].bottom;
    if ((gap - spacing).abs() > _tolerance) {
      return 'rows are $gap apart at ${rows[i].top}';
    }
  }
  if (rows.first.top > spacing + _tolerance && trace.fromTop > _tolerance) {
    return 'blank above ${rows.first.top}';
  }
  if (rows.last.bottom + spacing < viewport.height - _tolerance &&
      trace.fromBottom > _tolerance) {
    return 'blank below ${rows.last.bottom}';
  }
  return null;
}

void main() {
  group('rows off screen never move the rows on screen', () {
    // The same scroll runs twice, once while rows off screen change. Until
    // the scroll reaches an edge a change moved, every row a change is not
    // between and the screen is, on every frame, where it is without them.
    for (var seed = _first; seed < _first + _seeds; seed++) {
      testWidgets('seed $seed, ${_motionOf(seed).name}', (tester) async {
        final control = await _scroll(tester, seed, mutate: false);
        final actual = await _scroll(tester, seed, mutate: true);
        final about =
            '${actual.motion.name}, ${actual.world.config}\n'
            '${actual.world.log.join('\n')}';
        expect(_atRestFault(control), isNull, reason: 'control: $about');
        expect(_atRestFault(actual), isNull, reason: about);

        if (actual.motion == _Motion.scrollTo) {
          // A flight is aimed again as the thread changes: it is where it
          // lands that is promised.
          final target = actual.target!;
          final wanted = control.landed[target];
          final landed = actual.landedTarget;
          final atEdge = [control, actual].any(
            (t) => t.fromTop < 1 || t.fromBottom < 1,
          );
          if (wanted != null && !atEdge && actual.world.ids.contains(target)) {
            expect(landed, isNotNull, reason: 'lost its target: $about');
            expect(
              landed!.top,
              closeTo(wanted.top, _tolerance),
              reason: 'landed off its target: $about',
            );
          }
          return;
        }
        for (var i = 0; i < actual.frames.length; i++) {
          final (a, c) = (actual.frames[i], control.frames[i]);
          final reachedTop = a.fromTop < 1 || c.fromTop < 1;
          final reachedBottom = a.fromBottom < 1 || c.fromBottom < 1;
          if ((a.above && reachedTop) || (a.below && reachedBottom)) break;
          // Where the view goes once the animation is over is the view's
          // business: back to a bottom it follows, say.
          if (actual.motion == _Motion.animateTo &&
              !(a.animating && c.animating)) {
            break;
          }
          for (final MapEntry(key: id, value: wanted) in c.rows.entries) {
            final row = a.rows[id];
            if (id < a.lo || id > a.hi || id >= 100000) continue;
            // A row that is gone, or only just on screen, has nowhere to be.
            if (!actual.world.ids.contains(id)) continue;
            if (row == null &&
                (wanted.bottom < _tolerance ||
                    wanted.top > viewport.height - _tolerance)) {
              continue;
            }
            expect(
              row?.top,
              closeTo(wanted.top, _tolerance),
              reason: 'row $id on frame $i: $about',
            );
          }
        }
      });
    }
  });

  group('whatever changes, the thread comes to rest whole', () {
    for (var seed = _first; seed < _first + _seeds; seed++) {
      testWidgets('seed $seed, ${_motionOf(seed).name}', (tester) async {
        final trace = await _scroll(
          tester,
          seed,
          mutate: true,
          onScreenToo: true,
        );
        expect(
          _atRestFault(trace),
          isNull,
          reason:
              '${trace.motion.name}, ${trace.world.config}\n'
              '${trace.world.log.join('\n')}',
        );
      });
    }
  });

  group('a held row stays where it is until the next scroll', () {
    for (var seed = _first; seed < _first + _seeds; seed++) {
      testWidgets('seed $seed', (tester) async {
        final world = World(tester, seed);
        final script = Random(seed * 19 + 5);
        await world.open();
        final position = world.position;
        for (var step = 0; step < 6; step++) {
          // Hold a row at rest somewhere, or on the way there.
          final extent = position.maxScrollExtent - position.minScrollExtent;
          switch (script.nextInt(3)) {
            case 0:
              world.controller.jumpTo(position.maxScrollExtent);
            case 1:
              world.controller.jumpTo(
                position.minScrollExtent + script.nextDouble() * extent,
              );
            case 2:
              final to = world.ids[script.nextInt(world.ids.length)];
              unawaited(world.controller.scrollTo(to));
              await tester.pump(frame);
              await tester.pump(frame * 5);
          }
          // A hold stops a flight, but lets a spring back into range run.
          if (!position.isScrollingNotifier.value ||
              !world.controller.isAutoScrolling.value ||
              script.nextBool()) {
            await tester.pumpAndSettle();
          }
          final shown = [
            for (final MapEntry(key: id, value: row)
                in world.onScreen().entries)
              if (row.height > 0) id,
          ];
          if (shown.isEmpty) continue;
          final held = shown[script.nextInt(shown.length)];
          world.controller.hold(held);
          var top = world.rectOf(held)!.top;
          final mark = world.log.length;
          for (var change = 0; change < 5; change++) {
            world.mutate(Side.values[script.nextInt(3)]);
            if (!world.ids.contains(held)) break;
            await tester.pump(frame);
            expect(tester.takeException(), isNull);
            // The row itself may shrink until nothing of it is on screen.
            if (top + world.heights[held]! <= 0) break;
            if (world.fromTop <= 0.5 ||
                world.fromBottom <= 0.5 ||
                world.ids.last == held) {
              // At either end, or with nothing below the row any more, there
              // may be too little left to keep it there. It is held where the
              // view comes to rest.
              await tester.pumpAndSettle();
            } else {
              expect(
                world.rectOf(held)?.top,
                closeTo(top, _tolerance),
                reason:
                    'step $step, holding $held, ${world.config}\n'
                    '${world.log.skip(mark).join('\n')}',
              );
            }
            final row = world.rectOf(held);
            if (row == null || row.bottom <= 0 || row.top >= viewport.height) {
              break;
            }
            top = row.top;
          }
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  for (final underFinger in [false, true]) {
    final when = underFinger ? 'under a resting finger' : 'at rest';
    group('$when, the row at the reading line stays where it is', () {
      for (var seed = _first; seed < _first + _seeds; seed++) {
        testWidgets('seed $seed', (tester) async {
          final world = World(tester, seed);
          final script = Random(seed * 17 + 3);
          final config = world.config;
          await world.open();
          final position = world.position;
          int? flewTo;
          for (var step = 0; step < 10; step++) {
            final extent = position.maxScrollExtent - position.minScrollExtent;
            var how = 'stays';
            switch (script.nextInt(7)) {
              case 0:
                how = 'jumps to the bottom';
                world.controller.jumpTo(position.maxScrollExtent);
              case 1:
                how = 'jumps';
                world.controller.jumpTo(
                  position.minScrollExtent + script.nextDouble() * extent,
                );
              case 2:
                how = 'drags';
                await tester.drag(
                  find.byType(Scrollable),
                  Offset(0, script.nextInt(800) - 400),
                );
              case 3:
                how = 'flings';
                await tester.fling(
                  find.byType(Scrollable),
                  Offset(0, script.nextBool() ? 120 : -120),
                  500 + script.nextInt(4000).toDouble(),
                );
              case 4:
                how = 'wheels';
                await wheel(tester, script.nextInt(600) - 300);
              case 5:
                how = 'flies to a row';
                final id = world.ids[script.nextInt(world.ids.length)];
                flewTo = id;
                unawaited(world.controller.scrollTo(id));
            }
            if (how != 'stays' && how != 'flies to a row') flewTo = null;
            await tester.pumpAndSettle();
            final held = underFinger;
            final finger = held
                ? await tester.startGesture(viewport.center(Offset.zero))
                : null;
            if (held) {
              // A touch is a scroll: the row flown to is no longer special.
              flewTo = null;
              await tester.pump(frame);
            }

            final before = world.onScreen();
            final atBottom = world.fromBottom <= 0.5;
            // With no reading line, it is the top edge.
            final line = ((config.holdReadingAt ?? 0) * viewport.height).clamp(
              1.0,
              viewport.height - 1,
            );
            // The row at the line, of those that start on screen: the one
            // across it, or else the nearest. Only when none starts on
            // screen, the one that covers it. None when that is a close call.
            int? reading;
            var nearest = double.infinity;
            var runnerUp = double.infinity;
            for (final MapEntry(key: id, value: row) in before.entries) {
              if (row.top < 0) continue;
              final distance = row.top > line
                  ? row.top - line
                  : row.bottom > line
                  ? 0.0
                  : line - row.bottom;
              if (distance < nearest) {
                runnerUp = nearest;
                nearest = distance;
                reading = id;
              } else if (distance < runnerUp) {
                runnerUp = distance;
              }
            }
            // Rows are held with the spacing below them.
            if (runnerUp - nearest < 2 + config.spacing) reading = null;
            if (before.length == 1) reading = before.keys.single;
            // A row the thread flew to is what the reader is looking at.
            if (flewTo != null && world.rectOf(flewTo) != null) {
              reading = flewTo;
            }
            final readingWas = reading == null ? null : world.rectOf(reading);
            final heightWas = world.heights[reading];
            var touchedNewest = false;
            final mark = world.log.length;
            for (var n = 1 + script.nextInt(2); n > 0; n--) {
              // The last row on screen is the newest there is to see.
              final count = (world.visibleRange()?.$2 ?? world.ids.length) + 1;
              final touched = world.mutate(
                n == 2 ? Side.values[script.nextInt(3)] : Side.onScreen,
              );
              if (touched == null) continue;
              touchedNewest |= touched.to >= count;
            }
            final touchedReading = world.heights[reading] != heightWas;
            final about =
                'step $step, ${held ? 'under a finger' : 'at rest'} after it '
                '$how, $config reading=$reading flewTo=$flewTo '
                'rows=${before.map((k, v) => MapEntry(k, v.top.round()))}\n'
                '${world.log.skip(mark).join('\n')}';

            await tester.pump(frame);
            expect(tester.takeException(), isNull, reason: about);
            final after = world.onScreen();
            final clamped = world.fromTop <= 0.5 || world.fromBottom <= 0.5;

            if (atBottom && config.followBottom) {
              // Only a following view gives priority to the newest message.
              if (!touchedNewest && !held) {
                await tester.pumpAndSettle();
                expect(
                  world.fromBottom,
                  closeTo(0, _tolerance),
                  reason: 'left the bottom: $about',
                );
              }
            } else if (reading != null &&
                world.ids.contains(reading) &&
                // A row cut off by the top that shrank may be off screen,
                // where a row has no place to speak of.
                !(touchedReading &&
                    readingWas!.top < 0 &&
                    !after.containsKey(reading)) &&
                !clamped) {
              expect(
                world.rectOf(reading)?.top,
                closeTo(readingWas!.top, _tolerance),
                reason:
                    'the reading line moved: $about\n'
                    'now ${after.map((k, v) => MapEntry(k, v.top.round()))}, '
                    '${world.fromTop.round()} from the top, '
                    '${world.fromBottom.round()} from the bottom',
              );
            }
            await finger?.up();
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: about);
          }
        });
      }
    });
  }
}
