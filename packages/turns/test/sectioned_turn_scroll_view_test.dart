import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';

class _SectionedItem {
  const _SectionedItem({
    required this.id,
    required this.section,
    required this.height,
  });

  final String id;
  final DateTime section;
  final double height;
}

String _formatDay(DateTime d) => '${d.year}-${d.month}-${d.day}';

bool _sticky(BuildContext context) => TurnSectionHeader.isStickyOf(context);

void main() {
  testWidgets(
    'TurnScrollView.sectioned renders inline headers outside TurnScrollItem, '
    'opens O(1) mid-section at #3421 with sticky header pinned, pushes up on '
    'section transitions, hides underlying inline header, and works across '
    'the center seam',
    (tester) async {
      const viewport = Size(390, 800);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = viewport;
      addTearDown(tester.view.reset);

      // 5000 items grouped into 500 sections of 10 items each (typed DateTime).
      // Item 3421 is inside section 342 (items 3420..3429).
      final baseDate = DateTime(2025);
      final items = [
        for (var i = 0; i < 5000; i++)
          _SectionedItem(
            id: 'm$i',
            section: baseDate.add(Duration(days: i ~/ 10)),
            height: 80,
          ),
      ];

      final controller = TurnScrollController();
      addTearDown(controller.dispose);

      // effectiveTop = safe(20) + padding(40) = 60.
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(
              size: viewport,
              padding: EdgeInsets.only(top: 20, bottom: 16),
            ),
            child: TurnScrollView<DateTime>.sectioned(
              controller: controller,
              itemCount: items.length,
              itemId: (i) => items[i].id,
              sectionId: (i) => items[i].section,
              initialItemId: 'm3421',
              padding: const EdgeInsets.fromLTRB(16, 40, 16, 80),
              itemSpacing: 20,
              sectionHeaderSpacing: 12,
              autoScrollMotion: const Motion.instant(),
              sectionHeaderBuilder: (context, DateTime day) => SizedBox(
                key: ValueKey(
                  'hdr:${_formatDay(day)}:'
                  '${_sticky(context) ? 'pinned' : 'inline'}',
                ),
                height: 32,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(_formatDay(day)),
                ),
              ),
              itemBuilder: (context, i) => SizedBox(
                key: ValueKey('box:${items[i].id}'),
                height: items[i].height,
                child: Text(items[i].id),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. O(1) virtualization: neither start nor end was built.
      expect(find.byKey(const ValueKey('box:m0')), findsNothing);
      expect(find.byKey(const ValueKey('box:m4999')), findsNothing);

      // 2. Immediately pins section 342 at topClearance (60) with
      //    isPinned == true even though item 3420 (section 342's start) was
      //    above center, and clears m3421 below the sticky header
      //    (60 + 32 + 12 = 104).
      final day342 = _formatDay(baseDate.add(const Duration(days: 342)));
      final day343 = _formatDay(baseDate.add(const Duration(days: 343)));
      final day341 = _formatDay(baseDate.add(const Duration(days: 341)));

      final stickyDay342 = find.byKey(ValueKey('hdr:$day342:pinned'));
      expect(stickyDay342, findsOneWidget);
      final pinnedTop = tester.getTopLeft(stickyDay342).dy;
      expect(pinnedTop, closeTo(60, 1));
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('box:m3421'))).dy,
        closeTo(104, 1.5),
      );

      // Sticky overlay ignores pointers by default so dragging directly on it
      // scrolls the list smoothly.
      final pixelsBeforeHeaderDrag = controller.position.pixels;
      await tester.dragFrom(
        tester.getCenter(stickyDay342),
        const Offset(0, -80),
      );
      await tester.pumpAndSettle();
      expect(controller.position.pixels, greaterThan(pixelsBeforeHeaderDrag));

      // 3. scrollTo section-start item 'm3430' lands cleanly below the sticky
      //    header (60 + 32 + 12 = 104) while hiding its inline header via
      //    Visibility.maintain so floating pills never double-render.
      final to3430 = controller.scrollTo('m3430', animate: false);
      await tester.pumpAndSettle();
      expect(await to3430, isTrue);

      expect(
        tester.getTopLeft(find.byKey(const ValueKey('box:m3430'))).dy,
        closeTo(104, 1.5),
      );
      expect(find.byKey(ValueKey('hdr:$day343:pinned')), findsOneWidget);
      final hiddenVisibilities = tester
          .widgetList<Visibility>(find.byType(Visibility))
          .where((v) => !v.visible)
          .toList();
      expect(hiddenVisibilities, isNotEmpty);

      // 4. Push-up transition: back up 16px so day343's inline header sits
      //    halfway into the 32px sticky zone (at y = 60 + 16 = 76).
      controller.jumpTo(controller.position.pixels - 16);
      await tester.pump();
      await tester.pump();

      // Now day342 is active with isPinned == true and pushed up by -16px
      // (top at 60 - 16 = 44), flush against day343's visible inline header
      // (isPinned == false) at 76.
      final day342Pinned = find.byKey(ValueKey('hdr:$day342:pinned'));
      final day343Inline = find.byKey(ValueKey('hdr:$day343:inline'));
      expect(day342Pinned, findsOneWidget);
      expect(day343Inline, findsOneWidget);
      expect(find.byKey(ValueKey('hdr:$day343:pinned')), findsNothing);
      expect(tester.getTopLeft(day343Inline).dy, closeTo(76, 1.5));
      expect(tester.getTopLeft(day342Pinned).dy, closeTo(44, 1.5));

      // 5. Scroll UP across the center seam (into items < 3421, i.e., above
      //    center in section 341!): sticky header switches seamlessly to
      //    day341 above center!
      final to3415 = controller.scrollTo('m3415', animate: false);
      await tester.pumpAndSettle();
      expect(await to3415, isTrue);

      final day341Pinned = find.byKey(ValueKey('hdr:$day341:pinned'));
      expect(day341Pinned, findsOneWidget);
      expect(tester.getTopLeft(day341Pinned).dy, closeTo(60, 1.5));
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('box:m3415'))).dy,
        closeTo(104, 1.5),
      );
    },
  );

  testWidgets(
    'TurnScrollView.sectioned hides sticky overlay while leadingSlivers push '
    'section 0 below topClearance, and supports stickySectionHeaders: false',
    (tester) async {
      const viewport = Size(390, 800);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = viewport;
      addTearDown(tester.view.reset);

      final controller = TurnScrollController();
      addTearDown(controller.dispose);

      Widget buildView({required bool sticky}) => Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: viewport),
          child: TurnScrollView<String>.sectioned(
            controller: controller,
            itemCount: 20,
            itemId: (i) => 'i$i',
            sectionId: (i) => i < 10 ? 'Older' : 'Today',
            stickySectionHeaders: sticky,
            initialAtBottom: false,
            padding: const EdgeInsets.only(top: 20),
            itemSpacing: 16,
            leadingSlivers: const [
              SliverToBoxAdapter(child: SizedBox(height: 150)),
            ],
            sectionHeaderBuilder: (context, section) => SizedBox(
              key: ValueKey(
                'sec:$section:${_sticky(context) ? 'pinned' : 'inline'}',
              ),
              height: 30,
              child: Text(section),
            ),
            itemBuilder: (context, i) => SizedBox(
              key: ValueKey('item:i$i'),
              height: 80,
              child: Text('i$i'),
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildView(sticky: true));
      await tester.pumpAndSettle();

      // Leading sliver (150px) pushes 'Older' inline header to y = 170.
      // Only the inline header (isPinned == false) exists — no sticky overlay!
      expect(find.byKey(const ValueKey('sec:Older:inline')), findsOneWidget);
      expect(find.byKey(const ValueKey('sec:Older:pinned')), findsNothing);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('sec:Older:inline'))).dy,
        closeTo(170, 1),
      );

      // Scroll down 200px so 'Older' passes topClearance (20): sticky overlay
      // pins 'Older' (isPinned == true) at y = 20.
      controller.jumpTo(200);
      await tester.pump();
      await tester.pump();
      final olderPinned = find.byKey(const ValueKey('sec:Older:pinned'));
      expect(olderPinned, findsOneWidget);
      expect(tester.getTopLeft(olderPinned).dy, closeTo(20, 1));

      // Disable sticky headers: no sticky overlay rendered
      // (`isPinned` is never true).
      await tester.pumpWidget(buildView(sticky: false));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sec:Older:pinned')), findsNothing);
      expect(
        tester
            .widgetList<Visibility>(find.byType(Visibility))
            .where((v) => !v.visible),
        isEmpty,
      );
    },
  );

  testWidgets(
    'applyTopPadding: false and applyBottomPadding: false omit MediaQuery '
    'safe-area insets while preserving explicit padding and syncing the '
    'sticky header position',
    (tester) async {
      const viewport = Size(390, 800);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = viewport;
      addTearDown(tester.view.reset);

      final controller = TurnScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(
              size: viewport,
              padding: EdgeInsets.only(top: 59, bottom: 34),
            ),
            child: TurnScrollView<String>.sectioned(
              controller: controller,
              itemCount: 30,
              itemId: (i) => 'm$i',
              sectionId: (i) => i < 15 ? 'Yesterday' : 'Today',
              applyTopPadding: false,
              applyBottomPadding: false,
              padding: const EdgeInsets.only(bottom: 100),
              itemSpacing: 16,
              sectionHeaderBuilder: (context, section) => SizedBox(
                key: ValueKey(
                  'pill:$section:${_sticky(context) ? 'pinned' : 'inline'}',
                ),
                height: 32,
                child: Text(section),
              ),
              itemBuilder: (context, i) => SizedBox(
                key: ValueKey('msg:m$i'),
                height: 80,
                child: Text('m$i'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Sticky header pins at y == 0 (NOT 59 from MediaQuery.padding.top).
      final todayPinned = find.byKey(const ValueKey('pill:Today:pinned'));
      expect(todayPinned, findsOneWidget);
      expect(tester.getTopLeft(todayPinned).dy, closeTo(0, 1));

      // Last item sits cleanly 100px above viewport bottom (800 - 100 = 700),
      // preserving explicit padding.bottom without adding MediaQuery 34px.
      expect(
        tester.getBottomLeft(find.byKey(const ValueKey('msg:m29'))).dy,
        closeTo(700, 1.5),
      );
    },
  );

  testWidgets(
    'deep in a day taller than the screen, scrolled to from the newest '
    'message, the sticky header names that day',
    (tester) async {
      const viewport = Size(390, 800);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = viewport;
      addTearDown(tester.view.reset);

      // 40 days of 60 messages: every day is several screens tall, so deep
      // in one no inline header is on screen.
      const perDay = 60;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: viewport),
            child: TurnScrollView<int>.sectioned(
              itemCount: 40 * perDay,
              itemId: (i) => i,
              sectionId: (i) => i ~/ perDay,
              itemSpacing: 0,
              sectionHeaderBuilder: (context, day) => SizedBox(
                key: ValueKey(_sticky(context) ? 'pinned' : 'inline:$day'),
                height: 32,
                child: Text('day $day'),
              ),
              itemBuilder: (context, i) =>
                  SizedBox(height: 80, child: Text('m$i')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      int topItem() {
        final visible = [
          for (final element in find.textContaining('m').evaluate())
            if ((element.widget as Text).data case final data?
                when data.startsWith('m'))
              (
                index: int.parse(data.substring(1)),
                rect: tester.getRect(find.byWidget(element.widget)),
              ),
        ].where((item) => item.rect.bottom > 40 && item.rect.top < 800);
        return visible.reduce((a, b) => a.rect.top < b.rect.top ? a : b).index;
      }

      final inlineHeader = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('inline:'),
      );
      bool inlineHeaderOnScreen() => inlineHeader.evaluate().any((element) {
        final rect = tester.getRect(find.byWidget(element.widget));
        return rect.bottom > 0 && rect.top < 800;
      });

      // Scroll back through the history, a screen at a time, and check the
      // sticky header wherever no inline header is there to go by.
      var checked = 0;
      for (var drag = 0; drag < 60; drag++) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, 700));
        await tester.pumpAndSettle();
        if (inlineHeaderOnScreen()) continue;
        final day = topItem() ~/ perDay;
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('pinned')),
            matching: find.text('day $day'),
          ),
          findsOneWidget,
          reason: 'with m${topItem()} at the top',
        );
        checked++;
      }
      expect(checked, greaterThan(20));
    },
  );
}
