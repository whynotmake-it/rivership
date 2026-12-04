import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';
import 'package:turns/src/scroll/turn_extent_estimator.dart';

const _viewport = Size(390, 800);

void main() {
  testWidgets(
    'items measured earlier keep their real height in the estimate of what '
    'is below after scrolling away',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = _viewport;
      addTearDown(tester.view.reset);
      final controller = TurnScrollController();
      addTearDown(controller.dispose);

      // A history of short prompts, then a long stretch of tall replies near
      // the end. The mean of what gets measured can't describe both.
      const count = 200;
      const spacing = 12.0;
      const bottomPadding = 20.0;
      final heights = [
        for (var i = 0; i < count; i++)
          if (i < 100) 40.0 else 400.0 + i % 7 * 40,
      ];
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: _viewport),
            child: TurnScrollView(
              controller: controller,
              itemCount: count,
              itemId: (i) => 'm$i',
              itemSpacing: spacing,
              padding: const EdgeInsets.fromLTRB(16, 40, 16, bottomPadding),
              autoScrollMotion: const Motion.instant(),
              itemBuilder: (context, i) =>
                  SizedBox(key: ValueKey('box:m$i'), height: heights[i]),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Walk back up through the tall replies, then peek at the very top.
      for (var i = count - 4; i >= 100; i -= 2) {
        unawaited(controller.scrollTo('m$i', animate: false));
        await tester.pumpAndSettle();
      }
      unawaited(controller.scrollTo('m0', animate: false));
      await tester.pumpAndSettle();

      // Sit in the tall stretch, with most of it below, unbuilt.
      unawaited(controller.scrollTo('m110', animate: false));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('box:m199')), findsNothing);

      final top =
          tester.getTopLeft(find.byKey(const ValueKey('box:m110'))).dy -
          tester.getTopLeft(find.byType(TurnScrollView)).dy;
      var below = bottomPadding;
      for (var i = 110; i < count; i++) {
        below += heights[i] + (i < count - 1 ? spacing : 0);
      }
      // What is left to scroll: everything from m110's top down, minus what
      // already fits in the viewport below that top.
      final actual = below - (_viewport.height - top);
      final estimated =
          controller.position.maxScrollExtent - controller.position.pixels;
      expect(
        (estimated - actual).abs() / actual,
        lessThan(0.02),
        reason: 'estimated $estimated left to scroll, actual $actual',
      );
    },
  );

  test(
    'incremental appends, updates, and rebuilds match a fresh rebuild',
    () {
      final ids = <String>[];
      final sections = <int>[];
      final itemExtents = <Object, double>{};
      final headerExtents = <Object, double>{};

      void growTo(int target) {
        while (ids.length < target) {
          final i = ids.length;
          ids.add('id-$i');
          sections.add(i ~/ 7 + (i % 13 == 0 ? 1 : 0));
        }
      }

      Object itemIdAt(int i) => ids[i];
      bool isSectionStartAt(int i) => i == 0 || sections[i] != sections[i - 1];
      double? extentOf(Object id) => itemExtents[id];
      double? headerExtentOf(Object id) => headerExtents[id];

      final inc = TurnExtentEstimator();

      void expectMatchesFreshRebuild(String stage) {
        final ref = TurnExtentEstimator()
          ..rebuild(
            count: ids.length,
            itemId: itemIdAt,
            spacing: 12,
            extentOf: extentOf,
            headerExtentOf: headerExtentOf,
            isSectionStart: isSectionStartAt,
            headerSpacing: 6,
          );

        expect(inc.count, ref.count, reason: stage);
        expect(inc.isStale, isFalse, reason: stage);
        expect(
          inc.meanItemExtent,
          moreOrLessEquals(ref.meanItemExtent, epsilon: 1e-9),
          reason: stage,
        );
        expect(
          inc.meanHeaderExtent,
          moreOrLessEquals(ref.meanHeaderExtent, epsilon: 1e-9),
          reason: stage,
        );
        for (var i = 0; i < ids.length; i++) {
          expect(
            inc.itemExtentAt(i),
            moreOrLessEquals(ref.itemExtentAt(i), epsilon: 1e-9),
            reason: '$stage item $i',
          );
          expect(
            inc.headerExtraAt(i),
            moreOrLessEquals(ref.headerExtraAt(i), epsilon: 1e-9),
            reason: '$stage header $i',
          );
        }
        final bounds = <int>{
          0,
          if (inc.count > 16) 16,
          if (inc.count > 32) 32,
          if (inc.count > 64) 64,
          if (inc.count > 128) 128,
          inc.count ~/ 2,
          inc.count,
        }.toList()..sort();
        for (final from in bounds) {
          for (final to in bounds) {
            expect(
              inc.rangeExtent(from, to),
              moreOrLessEquals(ref.rangeExtent(from, to), epsilon: 1e-9),
              reason: '$stage range($from, $to)',
            );
          }
        }
      }

      growTo(5);
      itemExtents['id-0'] = 50;
      itemExtents['id-2'] = 0;
      headerExtents['id-0'] = 24;
      inc.rebuild(
        count: ids.length,
        itemId: itemIdAt,
        spacing: 12,
        extentOf: extentOf,
        headerExtentOf: headerExtentOf,
        isSectionStart: isSectionStartAt,
        headerSpacing: 6,
      );
      expectMatchesFreshRebuild('initial-5');

      // Cross power-of-two capacity boundaries with pre-measured and
      // post-append measurements.
      for (final target in [16, 17, 32, 33, 64, 65, 130, 300]) {
        final prevCount = ids.length;
        growTo(target);
        for (var i = prevCount; i < target; i += 3) {
          itemExtents[ids[i]] = 44 + (i % 7) * 9.0;
          if (isSectionStartAt(i)) {
            headerExtents[ids[i]] = 20 + (i % 5) * 4.0;
          }
        }
        inc.append(
          newCount: ids.length,
          itemId: itemIdAt,
          extentOf: extentOf,
          headerExtentOf: headerExtentOf,
          isSectionStart: isSectionStartAt,
        );
        expectMatchesFreshRebuild('append-$target');

        for (var i = 0; i < target; i += 19) {
          final nextItem = i % 38 == 0 ? 0.0 : 58 + (i % 11) * 5.0;
          itemExtents[ids[i]] = nextItem;
          inc.setItemExtent(i, nextItem);
          if (isSectionStartAt(i)) {
            final nextHeader = 28 + (i % 3) * 6.0;
            headerExtents[ids[i]] = nextHeader;
            inc.setHeaderExtent(i, nextHeader);
          }
        }
        expectMatchesFreshRebuild('update-$target');
      }

      // Shrink well below 1/4 capacity and regrow via append.
      ids.removeRange(20, ids.length);
      sections.removeRange(20, sections.length);
      inc
        ..markStale()
        ..rebuild(
          count: ids.length,
          itemId: itemIdAt,
          spacing: 12,
          extentOf: extentOf,
          headerExtentOf: headerExtentOf,
          isSectionStart: isSectionStartAt,
          headerSpacing: 6,
        );
      expectMatchesFreshRebuild('shrink-20');

      growTo(100);
      inc.append(
        newCount: ids.length,
        itemId: itemIdAt,
        extentOf: extentOf,
        headerExtentOf: headerExtentOf,
        isSectionStart: isSectionStartAt,
      );
      expectMatchesFreshRebuild('regrow-100');
    },
  );
}
