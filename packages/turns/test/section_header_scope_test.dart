import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';

const _viewport = Size(390, 800);

void main() {
  testWidgets(
    'a header reads its role and position from context: the sticky copy '
    'takes over from the inline header at the same slot offset, and reading '
    'only the role does not rebuild a header while scrolling',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = _viewport;
      addTearDown(tester.view.reset);
      final controller = TurnScrollController();
      addTearDown(controller.dispose);

      // Per role and section: the latest slot offset, and how often the
      // header itself was built.
      final slot = <String, double>{};
      final push = <String, double>{};
      final builds = <String, int>{};
      String role(BuildContext context, int section) {
        final header = TurnSectionHeader.maybeOf(context)!;
        final kind = header.isSticky
            ? 'sticky'
            : header.isStuck
            ? 'stuck'
            : 'inline';
        return '$kind:$section';
      }

      Widget header(BuildContext context, int section) {
        // The maybe variants: the same header also works outside a view.
        final isSticky = TurnSectionHeader.maybeIsStickyOf(context) ?? false;
        final isStuck = TurnSectionHeader.maybeIsStuckOf(context) ?? false;
        final key = isSticky
            ? 'sticky:$section'
            : isStuck
            ? 'stuck:$section'
            : 'inline:$section';
        builds.update(key, (n) => n + 1, ifAbsent: () => 1);
        return SizedBox(
          height: 30,
          // Only this part follows the scroll.
          child: Builder(
            builder: (context) {
              if (TurnSectionHeader.maybeSlotOffsetOf(context) case final s?) {
                final at = role(context, section);
                slot[at] = s;
                push[at] = TurnSectionHeader.pushOffsetOf(context);
              }
              return const SizedBox.expand();
            },
          ),
        );
      }

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: _viewport),
            child: TurnScrollView<int>.sectioned(
              controller: controller,
              itemCount: 100,
              itemId: (i) => 'm$i',
              sectionId: (i) => i ~/ 10,
              padding: const EdgeInsets.only(top: 10),
              autoScrollMotion: const Motion.instant(),
              sectionHeaderBuilder: header,
              // One header widget for all three roles.
              stuckSectionHeaderBuilder: header,
              itemBuilder: (context, i) => const SizedBox(height: 60),
            ),
          ),
        ),
      );
      unawaited(controller.scrollTo('m40', animate: false));
      await tester.pumpAndSettle();
      expect(slot['sticky:4'], lessThanOrEqualTo(0));
      expect(slot['stuck:4'], slot['sticky:4']);

      // Scroll 1px at a time until section 5 sticks.
      double? lastInline;
      double? stickyPushBefore;
      while (!slot.containsKey('sticky:5')) {
        lastInline = slot['inline:5'];
        stickyPushBefore = push['sticky:4'];
        controller.jumpTo(controller.position.pixels + 1);
        await tester.pump();
      }
      // The inline header reached the sticky line, the previous sticky copy
      // was pushed off it, and the new sticky copy starts where the inline
      // header was.
      expect(lastInline, closeTo(0, 1.5));
      expect(stickyPushBefore, closeTo(-30, 1.5));
      expect(slot['sticky:5'], closeTo(0, 1.5));
      expect(push['sticky:5'], 0);

      // Scrolling on, the sticky copy reports its section scrolling past.
      final handover = slot['sticky:5']!;
      final inlineBuilds = builds['inline:6'];
      final inlineSlot = slot['inline:6'];
      expect(inlineBuilds, isNotNull);
      controller.jumpTo(controller.position.pixels + 20);
      await tester.pump();
      expect(slot['sticky:5'], closeTo(handover - 20, 1.5));

      // A header further down followed, without being rebuilt.
      expect(slot['inline:6'], closeTo(inlineSlot! - 20, 1.5));
      expect(builds['inline:6'], inlineBuilds);

      // The same header, outside a scroll view: inline, nothing to follow.
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(builder: (context) => header(context, 0)),
        ),
      );
      expect(builds['inline:0'], isNotNull);
    },
  );

  testWidgets(
    'the sticky header is moved, not rebuilt, while the next one pushes it',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = _viewport;
      addTearDown(tester.view.reset);
      final controller = TurnScrollController();
      addTearDown(controller.dispose);
      final stickyBuilds = <int, int>{};
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: _viewport),
            child: TurnScrollView<int>.sectioned(
              controller: controller,
              itemCount: 100,
              itemId: (i) => 'm$i',
              sectionId: (i) => i ~/ 10,
              autoScrollMotion: const Motion.instant(),
              sectionHeaderBuilder: (context, section) {
                if (TurnSectionHeader.isStickyOf(context)) {
                  stickyBuilds.update(section, (n) => n + 1, ifAbsent: () => 1);
                }
                return SizedBox(key: ValueKey('hdr:$section'), height: 30);
              },
              itemBuilder: (context, i) => const SizedBox(height: 60),
            ),
          ),
        ),
      );
      unawaited(controller.scrollTo('m45', animate: false));
      await tester.pumpAndSettle();
      final before = stickyBuilds[4];

      // Scroll 1px at a time until section 5's header has pushed section 4's
      // off the sticky line.
      while (!stickyBuilds.containsKey(5)) {
        controller.jumpTo(controller.position.pixels + 1);
        await tester.pump();
      }
      expect(stickyBuilds[4], before);
    },
  );
}
