import 'dart:async';

import 'package:coil/coil.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/paint_probe.dart';
import 'src/select_harness.dart';

void main() {
  testWidgets('a large bar respects wheel and driven scroll positions and '
      'keeps the heading readable on a short page', (tester) async {
    useScreen(tester, TestScreen.phone);
    final controller = ScrollController();
    final body = ValueNotifier<double>(1800);
    final snap = ValueNotifier(true);
    addTearDown(controller.dispose);
    addTearDown(body.dispose);
    addTearDown(snap.dispose);
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.touch,
        home: CustomScrollView(
          controller: controller,
          slivers: [
            ValueListenableBuilder(
              valueListenable: snap,
              builder: (_, enabled, _) => CoilAppBar.sliver(
                title: const Text('Library'),
                large: true,
                snap: enabled,
              ),
            ),
            SliverToBoxAdapter(
              child: ValueListenableBuilder(
                valueListenable: body,
                builder: (_, height, _) => SizedBox(height: height),
              ),
            ),
          ],
        ),
      ),
    );
    final bar = tester.renderObject<RenderSliver>(find.byType(CoilAppBar));
    final travel =
        bar.geometry!.scrollExtent - bar.geometry!.maxScrollObstructionExtent;
    final position = controller.position..pointerScroll(travel / 4);
    await tester.pumpAndSettle();
    expect(position.pixels, moreOrLessEquals(travel / 4));
    unawaited(
      controller.animateTo(
        travel * 0.75,
        duration: const Duration(milliseconds: 100),
        curve: Curves.linear,
      ),
    );
    await tester.pumpAndSettle();
    expect(position.pixels, moreOrLessEquals(travel * 0.75));

    // A host with its own scroll physics can opt out even for a drag.
    snap.value = false;
    await tester.pumpAndSettle();
    final delta = Offset(0, travel / 4);
    position.drag(DragStartDetails(), () {})
      ..update(
        DragUpdateDetails(
          globalPosition: delta,
          delta: delta,
          primaryDelta: delta.dy,
        ),
      )
      ..end(DragEndDetails(primaryVelocity: 0));
    final released = position.pixels;
    await tester.pumpAndSettle();
    expect(position.pixels, moreOrLessEquals(released));

    // Resize so the last possible scroll offset is the title handoff.
    snap.value = true;
    body.value -= position.maxScrollExtent - travel / 2;
    await tester.pumpAndSettle();
    controller.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('Library')),
      isSemantics(label: 'Library', isHeader: true),
    );
  });

  for (final large in [false, true]) {
    testWidgets(
      '${large ? 'large' : 'compact'} bar without a gradient separates '
      'only content scrolling underneath',
      (tester) async {
        useScreen(tester, TestScreen.phone);
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          testApp(
            tier: CoilTier.touch,
            home: CustomScrollView(
              controller: controller,
              slivers: [
                CoilAppBar.sliver(
                  large: large,
                  title: const Text('Library'),
                  style: const CoilAppBarStyle(fadeExtent: 0),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 2000)),
              ],
            ),
          ),
        );
        final bar = tester.renderObject<RenderSliver>(find.byType(CoilAppBar));
        final geometry = bar.geometry!;
        final height = geometry.scrollExtent;
        final pinned = geometry.maxScrollObstructionExtent;
        final boundary = find.byKey(appBoundary);
        Future<Color> edge(double bottom) =>
            colorAt(tester, boundary, Offset(20, bottom - 0.5));

        final page = await edge(height);
        expect(isNear(page, CoilColors.light.background), isTrue);
        controller.jumpTo(height - pinned);
        await tester.pumpAndSettle();
        expect(isNear(await edge(pinned), page), isTrue);
        controller.jumpTo(height);
        await tester.pumpAndSettle();
        expect(isNear(await edge(pinned), page), isFalse);
        expect(isNear(await edge(pinned - 2), page), isTrue);
        controller.jumpTo(0);
        await tester.pumpAndSettle();
        expect(isNear(await edge(height), page), isTrue);
      },
    );
  }

  for (final palette in [CoilColors.light, CoilColors.dark]) {
    for (final large in [false, true]) {
      testWidgets(
        '${palette.brightness.name} ${large ? 'large' : 'compact'} content '
        'passes under the toolbar without obscuring its subtitle',
        (tester) async {
          useScreen(tester, TestScreen.phone);
          final controller = ScrollController();
          addTearDown(controller.dispose);
          await tester.pumpWidget(
            testApp(
              tier: CoilTier.touch,
              colors: palette,
              home: CustomScrollView(
                controller: controller,
                slivers: [
                  CoilAppBar.sliver(
                    large: large,
                    centerTitle: true,
                    title: const Text('Library'),
                    subtitle: const Text('On this device'),
                  ),
                  SliverToBoxAdapter(
                    child: ColoredBox(
                      color: palette.foreground,
                      child: const SizedBox(height: 2000),
                    ),
                  ),
                ],
              ),
            ),
          );
          final bar = tester.renderObject<RenderSliver>(
            find.byType(CoilAppBar),
          );
          final geometry = bar.geometry!;
          final bottom = geometry.maxScrollObstructionExtent;
          final boundary = find.byKey(appBoundary);
          final caption = find.text('On this device');
          controller.jumpTo(geometry.scrollExtent);
          await tester.pumpAndSettle();
          // Sample beside the text at its lowest baseline, then inside the
          // bottom padding. Only actual ink behind the bar can tint it.
          final rect = tester.getRect(caption);
          final beside = Offset(rect.left / 2, rect.bottom);
          final behind = await colorAt(tester, boundary, beside);
          final edge = await colorAt(
            tester,
            boundary,
            Offset(beside.dx, (rect.bottom + bottom) / 2),
          );
          expect(isNear(edge, palette.background), isFalse);
          final color = DefaultTextStyle.of(
            tester.element(caption),
          ).style.color!;
          expect(
            CoilColorMix.contrastRatio(color, behind),
            greaterThanOrEqualTo(4.5),
          );
        },
      );
    }

    testWidgets('the ${palette.brightness.name} gradient leaves the first '
        'line readable at the snap and strengthens under scroll', (
      tester,
    ) async {
      useScreen(tester, TestScreen.phone);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final boundary = find.byKey(appBoundary);
      final ink = palette.foreground;
      final page = palette.background;
      await tester.pumpWidget(
        testApp(
          tier: CoilTier.touch,
          colors: palette,
          home: CustomScrollView(
            controller: controller,
            slivers: [
              const CoilAppBar.sliver(large: true, title: Text('Library')),
              // Solid text-colored ink lets us sample the fade independently
              // of font rasterization, even after the content moves.
              SliverToBoxAdapter(
                child: ColoredBox(
                  color: ink,
                  child: const SizedBox(height: 2000),
                ),
              ),
            ],
          ),
        ),
      );
      final bar = tester.renderObject<RenderSliver>(find.byType(CoilAppBar));
      final geometry = bar.geometry!;
      final pinned = geometry.maxScrollObstructionExtent;
      final travel = geometry.scrollExtent - pinned;
      final line = tester.getSize(find.text('Library')).height;
      final first = Offset(20, pinned + line / 2);
      final deeper = first + Offset(0, line * 4);
      controller.jumpTo(travel);
      await tester.pump();
      final snapped = await colorAt(tester, boundary, first);
      expect(isNear(snapped, ink), isFalse, reason: 'already fading at snap');
      expect(
        CoilColorMix.contrastRatio(page, snapped),
        greaterThanOrEqualTo(4.5),
      );
      // Scrolling only part of a line should already give the toolbar
      // its full protection, regardless of the phone's top safe area.
      controller.jumpTo(travel + line / 2);
      await tester.pump();
      final covered = await colorAt(tester, boundary, first);
      controller.jumpTo(travel + pinned);
      await tester.pump();
      final under = await colorAt(tester, boundary, first);
      final tail = await colorAt(tester, boundary, deeper);
      expect(isNear(covered, under), isTrue);
      expect(
        CoilColorMix.contrastRatio(page, under),
        lessThan(CoilColorMix.contrastRatio(page, snapped)),
      );
      expect(
        isNear(tail, ink),
        isFalse,
        reason: 'fade reaches past four lines',
      );
      expect(CoilColorMix.contrastRatio(page, tail), greaterThanOrEqualTo(4.5));
    });
  }

  testWidgets('a single heading follows the list both ways, '
      'leaving navigation pinned and usable', (tester) async {
    useScreen(tester, TestScreen.phone);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var searched = false;
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.touch,
        home: CoilAdaptiveScope(
          platform: TargetPlatform.iOS,
          child: CustomScrollView(
            controller: controller,
            slivers: [
              CoilAppBar.sliver(
                large: true,
                title: const Text('Library'),
                subtitle: const Text('On this device'),
                actions: [
                  CoilButton.icon(
                    variant: CoilButtonVariant.ghost,
                    semanticLabel: 'Search',
                    onPressed: () => searched = true,
                    icon: const CoilIcon(CoilIconRole.check),
                  ),
                ],
              ),
              SliverList.builder(
                itemCount: 80,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Book $i'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final action = find.bySemanticsLabel('Search');
    final subtitle = find.semantics.byLabel('On this device');
    Rect heading() {
      final title = find.bySemanticsLabel('Library');
      expect(
        tester.getSemantics(title),
        isSemantics(label: 'Library', isHeader: true),
      );
      return tester.getRect(find.text('Library'));
    }

    final start = heading();
    final caption = find.text('On this device');
    final captionTop = tester.getTopLeft(caption).dy;
    final firstBook = tester.getTopLeft(find.text('Book 0')).dy;
    final control = tester.getRect(action);
    expect(start.top, greaterThan(control.bottom));
    expect(start.left, tester.getTopLeft(find.text('Book 0')).dx);
    expect(subtitle, findsOne);

    final drag = controller.position.drag(DragStartDetails(), () {});
    final delta = Offset(0, -start.height / 4);
    drag.update(
      DragUpdateDetails(
        globalPosition: delta,
        delta: delta,
        primaryDelta: delta.dy,
      ),
    );
    await tester.pump();
    final midway = heading();
    expect(midway.left, start.left, reason: 'anchored to the gutter');
    final scrolled = firstBook - tester.getTopLeft(find.text('Book 0')).dy;
    expect(scrolled, greaterThan(0));
    expect(start.top - midway.top, closeTo(scrolled, 0.01));
    final shrink = midway.width / start.width;
    expect(
      tester.getTopLeft(caption).dy - midway.top,
      closeTo((captionTop - start.top) * shrink, 0.01),
      reason: 'both lines scale around the same point',
    );
    expect(midway.width, lessThan(start.width), reason: 'shrinks as it fades');
    expect(midway.height, lessThan(start.height));
    expect(tester.getRect(action), control);
    expect(subtitle, findsOne);

    drag.end(DragEndDetails(primaryVelocity: 0));
    await tester.pumpAndSettle();
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    final settled = heading();
    expect(settled.top, lessThan(midway.top));
    expect(settled.height, lessThan(midway.height));
    expect(subtitle, findsOne);
    expect(
      settled.center.dx,
      tester.getCenter(find.byType(CustomScrollView)).dx,
    );
    expect(tester.getRect(action), control);
    await tester.tap(action);
    expect(searched, isTrue);
    controller.jumpTo(0);
    await tester.pumpAndSettle();
    expect(heading(), start);
    expect(subtitle, findsOne);

    // Release on either side of the midpoint without adding fling velocity.
    final position = controller.position;
    Future<void> release(double distance) async {
      final drag = position.drag(
        DragStartDetails(),
        () {},
      );
      final delta = Offset(0, -distance);
      drag.update(
        DragUpdateDetails(
          globalPosition: delta,
          delta: delta,
          primaryDelta: delta.dy,
        ),
      );
      await tester.pump();
      drag.end(DragEndDetails(primaryVelocity: 0));
      await tester.pumpAndSettle();
    }

    await release(start.height / 3);
    expect(heading(), start);
    expect(position.pixels, closeTo(0, 0.1));
    await release(start.height);
    expect(heading(), settled);
    final closed = position.pixels;
    await release(-start.height / 4);
    expect(position.pixels, closeTo(closed, 0.1));
    await release(start.height * 3);
    expect(position.pixels, greaterThan(closed));
  });

  testWidgets('reduced motion skips the flight across an RTL toolbar '
      'and enlarged text still clears the controls', (tester) async {
    useScreen(tester, TestScreen.phone);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    const name = 'Recently downloaded';
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.touch,
        home: MediaQuery(
          data: const MediaQueryData(
            disableAnimations: true,
            textScaler: TextScaler.linear(2),
          ),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: CoilAdaptiveScope(
              platform: TargetPlatform.android,
              child: CustomScrollView(
                controller: controller,
                slivers: [
                  CoilAppBar.sliver(
                    large: true,
                    title: const Text(name),
                    leading: CoilButton.icon(
                      semanticLabel: 'Folders',
                      icon: const CoilIcon(CoilIconRole.chevronStart),
                      onPressed: () {},
                    ),
                    actions: [
                      CoilButton.icon(
                        semanticLabel: 'Filter',
                        icon: const CoilIcon(CoilIconRole.check),
                        onPressed: () {},
                      ),
                    ],
                  ),
                  SliverList.builder(
                    itemCount: 80,
                    itemBuilder: (_, i) => Padding(
                      padding: const EdgeInsets.all(16),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text('Book $i'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final title = find.text(name);
    final start = tester.getRect(title);
    final folders = tester.getRect(find.bySemanticsLabel('Folders'));
    final filter = tester.getRect(find.bySemanticsLabel('Filter'));
    expect(start.right, tester.getTopRight(find.text('Book 0')).dx);

    controller.jumpTo(start.height / 8);
    await tester.pump();
    final moving = tester.getRect(title);
    expect(moving.size, start.size);
    expect(moving.right, start.right);
    expect(moving.top, closeTo(start.top - controller.offset, 0.01));
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    final compact = tester.getRect(title);
    expect(compact.right, lessThan(folders.left));
    expect(compact.left, greaterThan(filter.right));
    expect(compact.top, lessThan(start.top));
    expect(
      tester.getSemantics(title),
      isSemantics(label: name, isHeader: true),
    );
  });

  testWidgets('Back honors a pop veto; Close dismisses a full-screen editor', (
    tester,
  ) async {
    useScreen(tester, TestScreen.phone);
    final dirty = ValueNotifier(true);
    addTearDown(dirty.dispose);
    var blocked = false;
    await tester.pumpWidget(
      testApp(
        tier: CoilTier.touch,
        home: const Column(children: [CoilAppBar(title: Text('Inbox'))]),
      ),
    );
    final navigator = Navigator.of(tester.element(find.text('Inbox')));
    final back = find.bySemanticsLabel('Back');
    final close = find.bySemanticsLabel('Close editor');
    expect(back, findsNothing, reason: 'No way back on the root page');

    unawaited(
      navigator.push(
        PageRouteBuilder<void>(
          pageBuilder: (context, _, _) => ValueListenableBuilder(
            valueListenable: dirty,
            builder: (context, editing, child) => PopScope<void>(
              canPop: !editing,
              onPopInvokedWithResult: (popped, _) => blocked = !popped,
              child: child!,
            ),
            child: const Column(children: [CoilAppBar(title: Text('Draft'))]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(blocked, isTrue);
    expect(navigator.canPop(), isTrue);

    unawaited(
      navigator.push(
        PageRouteBuilder<void>(
          fullscreenDialog: true,
          pageBuilder: (context, _, _) => const Column(
            children: [
              CoilAppBar(title: Text('Editor'), closeLabel: 'Close editor'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(close);
    await tester.pumpAndSettle();
    dirty.value = false;
    await tester.pump();
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(navigator.canPop(), isFalse);
    expect(blocked, isFalse);
  });

  testWidgets('the platform pin moves the heading, not its actions; '
      'large RTL text clears the cutout and keeps every action usable', (
    tester,
  ) async {
    useScreen(tester, TestScreen.phone);
    const safe = EdgeInsets.only(top: 32, left: 45, right: 8);
    const title = 'Reading queue';
    final presses = <String>[];
    CoilButton button(String label) => CoilButton.icon(
      semanticLabel: label,
      icon: const CoilIcon(CoilIconRole.check),
      onPressed: () => presses.add(label),
    );

    Future<void> show(TargetPlatform platform, double scale) async {
      await tester.pumpWidget(
        CoilTheme(
          data: CoilThemeData(typography: CoilTypography.allo()),
          child: MediaQuery(
            data: MediaQueryData(
              padding: safe,
              viewPadding: safe,
              textScaler: TextScaler.linear(scale),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: CoilAdaptiveScope(
                platform: platform,
                child: Column(
                  children: [
                    CoilAppBar(
                      leading: button('Folders'),
                      title: const Text(title),
                      subtitle: const Text('Unread'),
                      actions: [button('Search'), button('Add')],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Rect control(String name) => tester.getRect(find.bySemanticsLabel(name));
    Rect heading() => tester.getRect(find.text(title));
    await show(TargetPlatform.iOS, 1);
    final center = safe
        .deflateRect(tester.getRect(find.byType(CoilAppBar)))
        .center;
    expect(heading().center.dx, moreOrLessEquals(center.dx));
    expect(control('Folders').left, greaterThan(heading().right));
    expect(control('Search').right, lessThan(heading().left));
    await show(TargetPlatform.android, 1);
    expect(heading().center.dx, greaterThan(center.dx));
    for (final scale in [1.5, 2.0]) {
      await show(TargetPlatform.android, scale);
      for (final name in ['Folders', 'Search', 'Add']) {
        expect(control(name).top, greaterThanOrEqualTo(safe.top));
        expect(control(name).left, greaterThanOrEqualTo(safe.left));
        expect(control(name).overlaps(heading()), isFalse);
        await tester.tap(find.bySemanticsLabel(name));
      }
      expect(presses, ['Folders', 'Search', 'Add']);
      presses.clear();
    }
    expect(heading().top, greaterThan(control('Folders').bottom));
    expect(
      tester.getSemantics(find.text(title)),
      isSemantics(label: title, isHeader: true),
    );
  });
}
