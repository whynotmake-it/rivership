import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';
import 'package:turns/scroll.dart';

const _viewport = Size(390, 800);

bool _sticky(BuildContext context) => TurnSectionHeader.isStickyOf(context);

void main() {
  testWidgets(
    'the sticky header sits at stickyHeaderTopOffset, and scrollTo clears it '
    'wherever it is',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = _viewport;
      addTearDown(tester.view.reset);
      final controller = TurnScrollController();
      addTearDown(controller.dispose);

      Widget view({double? offset}) => Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: _viewport),
          child: TurnScrollView<int>.sectioned(
            controller: controller,
            itemCount: 100,
            itemId: (i) => 'm$i',
            sectionId: (i) => i ~/ 10,
            stickyHeaderTopOffset: offset,
            padding: const EdgeInsets.only(top: 100),
            autoScrollMotion: const Motion.instant(),
            sectionHeaderBuilder: (context, section) => SizedBox(
              key: ValueKey(
                'hdr:$section:${_sticky(context) ? 's' : 'i'}',
              ),
              height: 30,
            ),
            itemBuilder: (context, i) =>
                SizedBox(key: ValueKey('box:m$i'), height: 60),
          ),
        ),
      );

      for (final offset in [null, 20.0, 160.0]) {
        await tester.pumpWidget(view(offset: offset));
        await tester.pumpAndSettle();
        unawaited(controller.scrollTo('m45', animate: false));
        await tester.pumpAndSettle();

        final sticky = find.byKey(const ValueKey('hdr:4:s'));
        expect(sticky, findsOneWidget, reason: 'offset $offset');
        final stickyBox = tester.getRect(sticky);
        // Null means the top clearance (the 100 of padding).
        expect(stickyBox.top, closeTo(offset ?? 100, 1));
        // The item the view scrolled to is not under the overlay.
        final item = tester.getTopLeft(find.byKey(const ValueKey('box:m45')));
        expect(item.dy, greaterThanOrEqualTo(stickyBox.bottom - 1));
        // And not above the top clearance either.
        expect(item.dy, greaterThanOrEqualTo(100 - 1));
      }
    },
  );

  testWidgets(
    'a sticky header pushed out by the next one keeps moving with the content '
    'until it has left the view',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = _viewport;
      addTearDown(tester.view.reset);
      final controller = TurnScrollController();
      addTearDown(controller.dispose);
      const listTop = 100.0;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: _viewport),
            child: Padding(
              padding: const EdgeInsets.only(top: listTop),
              child: TurnScrollView<int>.sectioned(
                controller: controller,
                itemCount: 100,
                itemId: (i) => 'm$i',
                sectionId: (i) => i ~/ 10,
                // The sticky line sits below the top edge of the list.
                padding: const EdgeInsets.only(top: 10),
                autoScrollMotion: const Motion.instant(),
                sectionHeaderBuilder: (context, section) => SizedBox(
                  key: ValueKey(
                    'hdr:$section:${_sticky(context) ? 's' : 'i'}',
                  ),
                  height: 30,
                ),
                itemBuilder: (context, i) => const SizedBox(height: 60),
              ),
            ),
          ),
        ),
      );
      unawaited(controller.scrollTo('m45', animate: false));
      await tester.pumpAndSettle();

      final outgoing = find.byKey(const ValueKey('hdr:4:s'));
      double? last;
      // Scroll up 1px at a time until the header of section 4 is gone.
      while (outgoing.evaluate().isNotEmpty) {
        final rect = tester.getRect(outgoing);
        if (last != null) {
          expect(rect.top, lessThanOrEqualTo(last), reason: 'never jumps back');
          expect(rect.top, greaterThanOrEqualTo(last - 1.5), reason: 'no jump');
        }
        last = rect.top;
        controller.jumpTo(controller.position.pixels + 1);
        await tester.pump();
      }
      // It only went once nothing of it was left inside the list.
      expect(last! + 30, lessThanOrEqualTo(listTop + 1.5));
      expect(find.byKey(const ValueKey('hdr:5:s')), findsOneWidget);
    },
  );

  testWidgets(
    'a sticky header is as wide as its inline copy',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = _viewport;
      addTearDown(tester.view.reset);
      final controller = TurnScrollController();
      addTearDown(controller.dispose);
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
              // No width of its own: it takes what it is given.
              sectionHeaderBuilder: (context, section) => SizedBox(
                key: ValueKey('pill:$section:${_sticky(context)}'),
                height: 30,
              ),
              itemBuilder: (context, i) => const SizedBox(height: 60),
            ),
          ),
        ),
      );
      unawaited(controller.scrollTo('m45', animate: false));
      await tester.pumpAndSettle();

      final sticky = tester.getRect(find.byKey(const ValueKey('pill:4:true')));
      final inline = tester.getRect(find.byKey(const ValueKey('pill:5:false')));
      expect(sticky.left, closeTo(inline.left, 0.5));
      expect(sticky.width, closeTo(inline.width, 0.5));
    },
  );

  testWidgets(
    'with stickyHeaderClearsContent off, scrollTo rests an item at the top '
    'clearance, not below the sticky header',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = _viewport;
      addTearDown(tester.view.reset);
      final controller = TurnScrollController();
      addTearDown(controller.dispose);
      Widget view({required bool clears}) => Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: _viewport),
          child: TurnScrollView<int>.sectioned(
            controller: controller,
            itemCount: 100,
            itemId: (i) => 'm$i',
            sectionId: (i) => i ~/ 10,
            stickyHeaderClearsContent: clears,
            padding: const EdgeInsets.only(top: 40),
            autoScrollMotion: const Motion.instant(),
            sectionHeaderBuilder: (context, section) =>
                const SizedBox(height: 30),
            itemBuilder: (context, i) =>
                SizedBox(key: ValueKey('box:m$i'), height: 60),
          ),
        ),
      );
      double top() =>
          tester.getTopLeft(find.byKey(const ValueKey('box:m45'))).dy;

      await tester.pumpWidget(view(clears: true));
      unawaited(controller.scrollTo('m45', animate: false));
      await tester.pumpAndSettle();
      final clearing = top();

      await tester.pumpWidget(view(clears: false));
      unawaited(controller.scrollTo('m45', animate: false));
      await tester.pumpAndSettle();
      expect(top(), closeTo(40, 1));
      expect(clearing, greaterThan(40 + 1));
    },
  );
}
