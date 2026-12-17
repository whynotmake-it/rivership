import 'package:coil/coil.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor/motor.dart';

import 'src/golden_sheet.dart';
import 'src/paint_probe.dart';
import 'src/test_icons.dart';

const _hoverRed = Color(0xFFFF0000);
const _selectedBlue = Color(0xFF0000FF);
const _white = Color(0xFFFFFFFF);
final _boundary = find.byKey(const ValueKey('boundary'));

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xFF000000),
  builder: (context, _) => CoilTheme(
    data: CoilThemeData.light.copyWith(tier: CoilTier.pointer),
    child: RepaintBoundary(
      key: const ValueKey('boundary'),
      child: ColoredBox(
        color: _white,
        child: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  ),
);

void main() {
  testWidgets('trackpad hover glides between rows without a mouse enter', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Center(
          child: CoilHoverRegion(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CoilHoverItem(index: 0, child: Text('Inbox')),
                CoilHoverItem(index: 1, child: Text('Sent')),
              ],
            ),
          ),
        ),
      ),
    );

    Future<CoilHoverState> hover(String row, PointerDeviceKind kind) async {
      final target = find.text(row);
      await tester.sendEventToBinding(
        PointerHoverEvent(kind: kind, position: tester.getCenter(target)),
      );
      await tester.pump();
      return CoilHoverRegion.maybeOf(tester.element(target))!;
    }

    final touch = await hover('Inbox', PointerDeviceKind.touch);
    expect(touch.pointerInside, isFalse);
    expect(touch.activeIndex, isNull);

    final inbox = await hover('Inbox', PointerDeviceKind.trackpad);
    expect(inbox.pointerInside, isTrue);
    expect(inbox.activeIndex, 0);
    final sent = await hover('Sent', PointerDeviceKind.trackpad);
    expect(sent.activeIndex, 1);
    expect(sent.session, inbox.session);
  });

  testWidgets(
    'dead space between unequal items splits equally from edge to edge, '
    'excludes independent controls, ignores trailing empty space, and '
    'respects nearest: false',
    (tester) async {
      final activeByName = <String, bool>{};
      final activeViaScope = <String, bool>{};

      Widget row(String name, double height, {bool enabled = true}) =>
          CoilHoverItem(
            enabled: enabled,
            builder: (context, active, _) {
              activeByName[name] = active;
              return Builder(
                builder: (context) {
                  activeViaScope[name] = CoilHoverItem.isActiveOf(context);
                  return SizedBox(
                    key: ValueKey('row-$name'),
                    height: height,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(name),
                    ),
                  );
                },
              );
            },
          );

      Widget buildList({bool nearest = true}) => _app(
        SizedBox(
          width: 240,
          child: CoilHoverHighlight(
            nearest: nearest,
            color: _hoverRed,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Tall item (height 80) followed by disabled item (30) +
                // decorative heading (30) before a short item (24).
                // Total dead space is 60px: edge midpoint is 30px below A,
                // whereas center-based distance would skew heavily toward C.
                row('A', 80),
                row('Disabled', 30, enabled: false),
                const SizedBox(height: 30, child: Text('Section')),
                row('C', 24),
                const CoilHoverExclude(
                  child: SizedBox(
                    key: ValueKey('excluded'),
                    height: 32,
                    child: Text('Interactive toggle'),
                  ),
                ),
                const CoilButton(
                  key: ValueKey('disabled-button'),
                  onPressed: null,
                  child: Text('Disabled action'),
                ),
                row('D', 24),
                // Empty space past the last registered item.
                const SizedBox(key: ValueKey('tail'), height: 120),
              ],
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildList());
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(400, 400));

      final rectA = tester.getRect(find.byKey(const ValueKey('row-A')));
      final rectC = tester.getRect(find.byKey(const ValueKey('row-C')));
      final rectD = tester.getRect(find.byKey(const ValueKey('row-D')));
      final rectExcluded = tester.getRect(
        find.byKey(const ValueKey('excluded')),
      );
      final rectDisabledBtn = tester.getRect(
        find.byKey(const ValueKey('disabled-button')),
      );
      final rectTail = tester.getRect(find.byKey(const ValueKey('tail')));
      final edgeMidpoint = (rectA.bottom + rectC.top) / 2;

      // Hover A directly.
      await mouse.moveTo(rectA.center);
      await tester.pump();
      expect(activeByName['A'], isTrue);
      expect(activeViaScope['A'], isTrue);
      final session = CoilHoverRegion.maybeOf(
        tester.element(find.text('A')),
      )!.session;

      // Just above the edge midpoint (inside dead space): A stays active.
      await mouse.moveTo(Offset(rectA.center.dx, edgeMidpoint - 2));
      await tester.pump();
      expect(activeByName['A'], isTrue);
      expect(activeByName['C'], isFalse);

      // Just below the edge midpoint: hover glides straight to C in the same
      // session (no fade-out/fade-in reset).
      await mouse.moveTo(Offset(rectA.center.dx, edgeMidpoint + 2));
      await tester.pump();
      expect(activeByName['A'], isFalse);
      expect(activeByName['C'], isTrue);
      expect(
        CoilHoverRegion.maybeOf(tester.element(find.text('C')))!.session,
        session,
      );

      // Over CoilHoverExclude: neither C nor D is lit.
      await mouse.moveTo(rectExcluded.center);
      await tester.pump();
      expect(activeByName['C'], isFalse);
      expect(activeByName['D'], isFalse);

      // Independent controls don't become gaps when disabled.
      await mouse.moveTo(
        Offset(rectDisabledBtn.center.dx, rectDisabledBtn.bottom - 2),
      );
      await tester.pump();
      expect(activeByName['D'], isFalse);

      // Over trailing empty space past the last item: nothing is lit.
      await mouse.moveTo(rectTail.center);
      await tester.pump();
      expect(activeByName['D'], isFalse);
      expect(
        CoilHoverRegion.maybeOf(tester.element(find.text('D')))!.activeIndex,
        isNull,
      );

      // With nearest: false, dead space between A and C lights neither.
      await tester.pumpWidget(buildList(nearest: false));
      await mouse.moveTo(Offset(rectA.center.dx, edgeMidpoint - 2));
      await tester.pump();
      expect(activeByName['A'], isFalse);
      expect(activeByName['C'], isFalse);
      await mouse.moveTo(rectD.center);
      await tester.pump();
      expect(activeByName['D'], isTrue);
    },
  );

  testWidgets(
    'CoilHoverHighlight masks selectedColor strictly onto selection '
    'background pixels even mid-glide, rebuilds only affected items, and '
    'isolates nested highlights',
    (tester) async {
      const selectionGreen = Color(0xFF00AA00);
      final builds = <String, int>{};
      var firstSelected = false;
      late StateSetter setOuterState;

      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              setOuterState = setState;
              return SizedBox(
                width: 240,
                child: CoilHoverHighlight(
                  color: _hoverRed,
                  selectedColor: _selectedBlue,
                  glideMotion: const Motion.linear(Duration(milliseconds: 200)),
                  background: [
                    CoilHighlight(
                      key: const ValueKey('selection'),
                      target: firstSelected ? 0 : null,
                      fadeIn: false,
                      motion: const Motion.instant(),
                      exitMotion: const Motion.instant(),
                      exitTravelMotion: const Motion.instant(),
                      fade: const Motion.instant(),
                      decoration: const ShapeDecoration(
                        color: selectionGreen,
                        shape: RoundedSuperellipseBorder(),
                      ),
                    ),
                  ],
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, name) in ['One', 'Two', 'Three'].indexed)
                        CoilHoverItem(
                          index: i,
                          builder: (context, active, child) {
                            builds[name] = (builds[name] ?? 0) + 1;
                            return SizedBox(
                              key: ValueKey('item-$name'),
                              height: 36,
                              child: child,
                            );
                          },
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(name),
                          ),
                        ),
                      // Nested standalone highlight keeps its own region and
                      // never leaks into the outer highlight.
                      CoilHoverHighlight(
                        axis: CoilHoverAxis.x,
                        child: Row(
                          children: [
                            for (final tab in ['Left', 'Right'])
                              Expanded(
                                child: CoilHoverItem(
                                  child: SizedBox(
                                    key: ValueKey('tab-$tab'),
                                    height: 32,
                                    child: Center(child: Text(tab)),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(400, 400));

      Rect rectOf(String key) => tester.getRect(find.byKey(ValueKey(key)));
      Offset rightOf(String key) =>
          rectOf(key).centerRight - const Offset(4, 0);

      // Hover One (unselected): neutral hover color paints behind it.
      await mouse.moveTo(rightOf('item-One'));
      await settle(tester);
      expect(
        isNear(
          await colorAt(tester, _boundary, rightOf('item-One')),
          _hoverRed,
        ),
        isTrue,
      );

      // Selecting One paints its selection pill and composites selectedColor
      // onto it via srcATop.
      setOuterState(() => firstSelected = true);
      await settle(tester);
      expect(
        isNear(
          await colorAt(tester, _boundary, rightOf('item-One')),
          _selectedBlue,
        ),
        isTrue,
      );

      // Moving from One to Two rebuilds One and Two, not Three.
      builds.clear();
      await mouse.moveTo(rightOf('item-Two'));
      await tester.pump();
      expect(builds['One'], 1);
      expect(builds['Two'], 1);
      expect(builds['Three'], isNull);

      // Settled on Two (unselected): Two gets neutral hover, One returns to
      // its unhovered selection fill.
      await settle(tester);
      expect(
        isNear(
          await colorAt(tester, _boundary, rightOf('item-Two')),
          _hoverRed,
        ),
        isTrue,
      );
      expect(
        isNear(
          await colorAt(tester, _boundary, rightOf('item-One')),
          selectionGreen,
        ),
        isTrue,
      );

      // Mid-glide from Two (unselected) back to One (selected): the half of
      // the gliding box still over Two stays neutral _hoverRed (never flashes
      // _selectedBlue), while the half crossing onto One paints _selectedBlue.
      await mouse.moveTo(rightOf('item-One'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final one = rectOf('item-One');
      final two = rectOf('item-Two');
      final probeX = one.right - 4;
      expect(
        isNear(
          await colorAt(tester, _boundary, Offset(probeX, two.top + 6)),
          _hoverRed,
        ),
        isTrue,
        reason: 'unselected item never flashes selection.hover mid-glide',
      );
      expect(
        isNear(
          await colorAt(tester, _boundary, Offset(probeX, one.bottom - 6)),
          _selectedBlue,
        ),
        isTrue,
        reason: 'selected item receives selection.hover where box overlaps it',
      );

      // Moving into the nested CoilHoverHighlight clears the outer region and
      // lights the nested item instead.
      await mouse.moveTo(
        tester.getCenter(find.byKey(const ValueKey('tab-Left'))),
      );
      await settle(tester);
      expect(
        CoilHoverRegion.maybeOf(tester.element(find.text('One')))!.activeIndex,
        isNull,
      );
      expect(
        CoilHoverRegion.maybeOf(tester.element(find.text('Left')))!.activeIndex,
        isNotNull,
      );
    },
  );

  testWidgets('a trackpad pull past a group header never reverses mid-drag', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScrollConfiguration(
          behavior: const ScrollBehavior().copyWith(
            physics: const BouncingScrollPhysics(),
          ),
          child: SizedBox(
            width: 240,
            height: 300,
            child: CoilSidebar(
              children: [
                CoilSidebarGroup(
                  label: const Text('Foundations'),
                  onExpandedChanged: (_) {},
                  child: CoilSidebarMenu(
                    items: [
                      for (var i = 0; i < 20; i++)
                        CoilSidebarItem(
                          label: Text('Row $i'),
                          onPressed: () {},
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final first = find.text('Row 0');
    final point = tester.getCenter(first);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer();
    await mouse.moveTo(point);
    await tester.pumpAndSettle();
    final trackpad = await tester.createGesture(
      kind: PointerDeviceKind.trackpad,
    );
    await trackpad.panZoomStart(point);
    var previous = point.dy;
    for (final pull in [20, 64, 100, 154, 207, 250]) {
      await trackpad.panZoomUpdate(point, pan: Offset(0, pull.toDouble()));
      await tester.pump(const Duration(milliseconds: 16));
      final current = tester.getCenter(first).dy;
      expect(current, greaterThanOrEqualTo(previous));
      previous = current;
    }
    expect(
      tester.getCenter(find.text('Foundations')).dy,
      greaterThan(point.dy),
    );
    await trackpad.panZoomEnd();
    await tester.pumpAndSettle();
    expect(tester.getCenter(first), point);
  });

  testWidgets(
    'CoilSidebar shares one gliding hover across groups, separators, '
    'static labels, and disabled rows while excluding collapsible headers, '
    'header actions, and collapsed groups',
    (tester) async {
      var archiveOpen = true;
      var scopeNearest = false;
      late StateSetter setOuterState;

      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              setOuterState = setState;
              Widget sidebar = CoilSidebar(
                children: [
                  CoilSidebarGroup(
                    label: const Text('Workspace'),
                    child: CoilSidebarMenu(
                      items: [
                        CoilSidebarItem(
                          label: const Text('Chat'),
                          selected: true,
                          onPressed: () {},
                        ),
                        const CoilSidebarItem(label: Text('Archived')),
                        CoilSidebarItem(
                          label: const Text('Agents'),
                          onPressed: () {},
                        ),
                      ],
                    ),
                  ),
                  const CoilSidebarSeparator(),
                  CoilSidebarGroup(
                    label: const Text('Projects'),
                    child: CoilSidebarMenu(
                      items: [
                        CoilSidebarItem(
                          label: const Text('Rivership'),
                          actions: [
                            CoilAction(
                              label: const Text('Pin'),
                              searchText: 'Pin',
                              leading: const TestIcon(TestGlyph.plus),
                              onPressed: () {},
                            ),
                          ],
                          onPressed: () {},
                        ),
                        CoilSidebarItem(
                          label: const Text('Motor'),
                          onPressed: () {},
                        ),
                      ],
                    ),
                  ),
                  CoilSidebarGroup(
                    label: const Text('Archive'),
                    expanded: archiveOpen,
                    onExpandedChanged: (open) =>
                        setState(() => archiveOpen = open),
                    actions: [
                      CoilSidebarAction(
                        icon: const TestIcon(TestGlyph.plus),
                        semanticLabel: 'New archive',
                        onPressed: () {},
                      ),
                    ],
                    child: CoilSidebarMenu(
                      items: [
                        CoilSidebarItem(
                          label: const Text('Old thread'),
                          onPressed: () {},
                        ),
                      ],
                    ),
                  ),
                ],
              );
              if (!scopeNearest) {
                sidebar = CoilHoverScope(nearest: false, child: sidebar);
              }
              return SizedBox(width: 256, height: 520, child: sidebar);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      bool isLit(String label) =>
          CoilHoverItem.isActiveOf(tester.element(find.text(label)));
      int sessionOf(String label) =>
          CoilHoverRegion.maybeOf(tester.element(find.text(label)))!.session;

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(400, 400));

      final chatRect = tester.getRect(
        find
            .ancestor(
              of: find.text('Chat'),
              matching: find.byType(CoilHoverItem),
            )
            .first,
      );
      final agentsRect = tester.getRect(
        find
            .ancestor(
              of: find.text('Agents'),
              matching: find.byType(CoilHoverItem),
            )
            .first,
      );
      final rivershipRect = tester.getRect(
        find
            .ancestor(
              of: find.text('Rivership'),
              matching: find.byType(CoilHoverItem),
            )
            .first,
      );

      // With an explicit nearest: false scope, the
      // disabled row and cross-group separator stay unlit.
      final disabledMid = (chatRect.bottom + agentsRect.top) / 2;
      final groupMid = (agentsRect.bottom + rivershipRect.top) / 2;
      await mouse.moveTo(chatRect.center);
      await tester.pump();
      expect(isLit('Chat'), isTrue);
      await mouse.moveTo(Offset(chatRect.center.dx, disabledMid));
      await tester.pump();
      expect(isLit('Chat'), isFalse);
      expect(isLit('Agents'), isFalse);
      await mouse.moveTo(Offset(agentsRect.center.dx, groupMid));
      await tester.pump();
      expect(isLit('Agents'), isFalse);
      expect(isLit('Rivership'), isFalse);

      // By default, hovering Chat then sweeping
      // across the disabled Archived row glides straight to Agents in one
      // session.
      setOuterState(() => scopeNearest = true);
      await tester.pumpAndSettle();

      await mouse.moveTo(chatRect.center);
      await tester.pump();
      expect(isLit('Chat'), isTrue);
      final session = sessionOf('Chat');

      await mouse.moveTo(Offset(chatRect.center.dx, disabledMid - 2));
      await tester.pump();
      expect(isLit('Chat'), isTrue);
      await mouse.moveTo(Offset(chatRect.center.dx, disabledMid + 2));
      await tester.pump();
      expect(isLit('Agents'), isTrue);
      expect(sessionOf('Agents'), session);

      // Sweep across the separator and static "Projects" heading into group 2:
      // shared hover glides directly from Agents to Rivership without reset.
      await mouse.moveTo(Offset(agentsRect.center.dx, groupMid - 2));
      await tester.pump();
      expect(isLit('Agents'), isTrue);
      await mouse.moveTo(Offset(agentsRect.center.dx, groupMid + 2));
      await tester.pump();
      expect(isLit('Rivership'), isTrue);
      expect(sessionOf('Rivership'), session);

      // Hovering a row-level action button keeps its row lit.
      await mouse.moveTo(rivershipRect.center);
      await tester.pumpAndSettle();
      await mouse.moveTo(tester.getCenter(find.bySemanticsLabel('Pin')));
      await tester.pump();
      expect(isLit('Rivership'), isTrue);

      // Hovering the collapsible group toggle or its header action excludes
      // dead-space snapping so neighboring rows do not falsely light.
      await mouse.moveTo(tester.getCenter(find.text('Archive')));
      await tester.pump();
      expect(isLit('Motor'), isFalse);
      expect(isLit('Old thread'), isFalse);

      await mouse.moveTo(
        tester.getCenter(find.bySemanticsLabel('New archive')),
      );
      await tester.pump();
      expect(isLit('Motor'), isFalse);
      expect(isLit('Old thread'), isFalse);

      // Collapsing the Archive group suspends its hidden row so hovering below
      // the header never lights Old thread.
      final oldThreadCenter = tester.getCenter(find.text('Old thread'));
      setOuterState(() => archiveOpen = false);
      await tester.pumpAndSettle();
      await mouse.moveTo(oldThreadCenter);
      await tester.pump();
      expect(isLit('Old thread'), isFalse);
      expect(isLit('Motor'), isFalse);
    },
  );

  testWidgets(
    'horizontal CoilHoverHighlight splits separators and disabled items '
    'equally and leaves trailing width unlit',
    (tester) async {
      final active = <String, bool>{};
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 400,
            child: CoilHoverHighlight(
              axis: CoilHoverAxis.x,
              nearest: true,
              child: Row(
                children: [
                  CoilHoverItem(
                    builder: (context, lit, _) {
                      active['Wide'] = lit;
                      return const SizedBox(
                        key: ValueKey('wide'),
                        width: 120,
                        height: 32,
                        child: Text('Wide'),
                      );
                    },
                  ),
                  const SizedBox(width: 20, child: Center(child: Text('/'))),
                  const CoilHoverItem(
                    enabled: false,
                    child: SizedBox(width: 40, height: 32, child: Text('Off')),
                  ),
                  CoilHoverItem(
                    builder: (context, lit, _) {
                      active['Short'] = lit;
                      return const SizedBox(
                        key: ValueKey('short'),
                        width: 40,
                        height: 32,
                        child: Text('Short'),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(500, 500));

      final wide = tester.getRect(find.byKey(const ValueKey('wide')));
      final short = tester.getRect(find.byKey(const ValueKey('short')));
      final midX = (wide.right + short.left) / 2;

      await mouse.moveTo(Offset(midX - 2, wide.center.dy));
      await tester.pump();
      expect(active['Wide'], isTrue);
      expect(active['Short'], isFalse);

      await mouse.moveTo(Offset(midX + 2, wide.center.dy));
      await tester.pump();
      expect(active['Wide'], isFalse);
      expect(active['Short'], isTrue);

      // Trailing empty width past Short stays unlit.
      await mouse.moveTo(Offset(short.right + 40, wide.center.dy));
      await tester.pump();
      expect(active['Short'], isFalse);
    },
  );

  testWidgets(
    'CoilSidebar glides selection across groups without flashing '
    'selection.hover early on a hovered target and keeps simultaneous '
    'multi-group selections',
    (tester) async {
      const selectionFill = Color(0xFF0000FF);
      const selectionHover = Color(0xFF00FFFF);
      var selected = 'Alpha';
      var secondarySelected = false;
      late StateSetter setOuterState;

      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => CoilTheme(
            data: CoilThemeData.light.copyWith(
              tier: CoilTier.pointer,
              colors: CoilThemeData.light.colors.copyWith(
                hover: _hoverRed,
                selection: const CoilColorRole(
                  fill: selectionFill,
                  hover: selectionHover,
                  pressed: selectionFill,
                  on: _white,
                  onMuted: _white,
                ),
              ),
            ),
            child: RepaintBoundary(
              key: const ValueKey('boundary'),
              child: ColoredBox(
                color: _white,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 240,
                    height: 360,
                    child: StatefulBuilder(
                      builder: (context, setState) {
                        setOuterState = setState;
                        return CoilSidebar(
                          style: CoilSidebarStyle(
                            motions: {
                              CoilSidebarTrack.selection: const Motion.linear(
                                Duration(milliseconds: 200),
                              ),
                            },
                          ),
                          children: [
                            CoilSidebarGroup(
                              label: const Text('First'),
                              child: CoilSidebarMenu(
                                items: [
                                  CoilSidebarItem(
                                    label: const Text('Alpha'),
                                    selected: selected == 'Alpha',
                                    onPressed: () =>
                                        setState(() => selected = 'Alpha'),
                                  ),
                                ],
                              ),
                            ),
                            CoilSidebarGroup(
                              label: const Text('Second'),
                              child: CoilSidebarMenu(
                                items: [
                                  CoilSidebarItem(
                                    label: const Text('Beta'),
                                    selected:
                                        selected == 'Beta' || secondarySelected,
                                    onPressed: () =>
                                        setState(() => selected = 'Beta'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Rect rowRect(String label) => tester.getRect(
        find
            .ancestor(
              of: find.text(label),
              matching: find.byType(CoilHoverItem),
            )
            .first,
      );

      final alpha = rowRect('Alpha');
      final beta = rowRect('Beta');
      final probeX = alpha.right - 6;

      // Initially Alpha has the selection fill and Beta does not.
      expect(
        isNear(
          await colorAt(tester, _boundary, Offset(probeX, alpha.center.dy)),
          selectionFill,
        ),
        isTrue,
      );
      expect(
        isNear(
          await colorAt(tester, _boundary, Offset(probeX, beta.center.dy)),
          _white,
        ),
        isTrue,
      );

      // Hover Beta (unselected) so its neutral hover plate is lit, then select
      // Beta: halfway through the 200ms selection glide the pill sits at the
      // midpoint and Beta stays calm neutral hover (no premature selection
      // hover flash). Once landed, Beta illuminates to selectionHover.
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(400, 400));
      await mouse.moveTo(beta.center);
      await tester.pumpAndSettle();
      expect(
        isNear(
          await colorAt(tester, _boundary, Offset(probeX, beta.center.dy)),
          _hoverRed,
        ),
        isTrue,
      );

      setOuterState(() => selected = 'Beta');
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final midpoint = Offset(probeX, (alpha.center.dy + beta.center.dy) / 2);
      expect(
        isNear(await colorAt(tester, _boundary, midpoint), selectionFill),
        isTrue,
        reason: 'selection pill glides across groups instead of jumping',
      );
      expect(
        isNear(
          await colorAt(tester, _boundary, Offset(probeX, beta.center.dy)),
          _hoverRed,
        ),
        isTrue,
        reason: 'hovered target stays neutral until the selection pill lands',
      );

      await tester.pumpAndSettle();
      expect(
        isNear(
          await colorAt(tester, _boundary, Offset(probeX, beta.center.dy)),
          selectionHover,
        ),
        isTrue,
      );
      expect(
        isNear(
          await colorAt(tester, _boundary, Offset(probeX, alpha.center.dy)),
          _white,
        ),
        isTrue,
      );

      // Move pointer away and select items in both groups simultaneously.
      await mouse.moveTo(const Offset(400, 400));
      setOuterState(() {
        selected = 'Alpha';
        secondarySelected = true;
      });
      await tester.pumpAndSettle();
      expect(
        isNear(
          await colorAt(tester, _boundary, Offset(probeX, alpha.center.dy)),
          selectionFill,
        ),
        isTrue,
      );
      expect(
        isNear(
          await colorAt(tester, _boundary, Offset(probeX, beta.center.dy)),
          selectionFill,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'default nearest: false holds across 4 px seams and routes seam clicks, '
    'while nearest: true routes gaps but never forwards disabled-row clicks '
    'to the lit item without double-firing or stealing excluded controls',
    (tester) async {
      final hits = <String>[];
      var buttonHits = 0;

      Widget buildList({
        bool nearest = false,
        bool gapClick = true,
        double? gapClickMaxDistance,
      }) => _app(
        SizedBox(
          width: 240,
          child: CoilHoverHighlight(
            nearest: nearest,
            gapClick: gapClick,
            gapClickMaxDistance: gapClickMaxDistance,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CoilHoverItem(
                  child: CoilInteraction(
                    onPressed: () => hits.add('A'),
                    builder: (context, states, _) => const SizedBox(
                      key: ValueKey('gap-A'),
                      height: 32,
                      child: Text('A'),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                CoilHoverItem(
                  child: CoilInteraction(
                    onPressed: () => hits.add('B'),
                    builder: (context, states, _) => const SizedBox(
                      key: ValueKey('gap-B'),
                      height: 32,
                      child: Text('B'),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                CoilHoverItem(
                  enabled: false,
                  child: CoilInteraction(
                    onPressed: null,
                    builder: (context, states, _) => const SizedBox(
                      key: ValueKey('gap-disabled'),
                      height: 28,
                      child: Text('Disabled'),
                    ),
                  ),
                ),
                CoilHoverItem(
                  child: CoilInteraction(
                    onPressed: () => hits.add('C'),
                    builder: (context, states, _) => const SizedBox(
                      key: ValueKey('gap-C'),
                      height: 32,
                      child: Text('C'),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                CoilButton(
                  onPressed: () => buttonHits++,
                  child: const Text('Independent'),
                ),
                const SizedBox(height: 8),
                CoilHoverItem(
                  child: CoilInteraction(
                    onPressed: () => hits.add('D'),
                    builder: (context, states, _) => const SizedBox(
                      key: ValueKey('gap-D'),
                      height: 32,
                      child: Text('D'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildList());

      Rect rectOf(String key) => tester.getRect(find.byKey(ValueKey(key)));
      bool isLit(String text) =>
          CoilHoverItem.isActiveOf(tester.element(find.text(text)));

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(400, 400));

      Future<void> mouseClick(Offset at) async {
        await mouse.moveTo(at);
        await tester.pump();
        await mouse.down(at);
        await tester.pump();
        await mouse.up();
        await tester.pumpAndSettle();
      }

      final rectA = rectOf('gap-A');
      final rectB = rectOf('gap-B');
      final rectDisabled = rectOf('gap-disabled');
      final rectC = rectOf('gap-C');
      final seamAB = Offset(rectA.center.dx, (rectA.bottom + rectB.top) / 2);
      final wideGapBC = Offset(rectB.center.dx, rectB.bottom + 12);

      // Default nearest: false — hovering A then moving into the 2 px seam
      // between A and B keeps A lit and routes a click in the seam to A.
      await mouse.moveTo(rectA.center);
      await tester.pump();
      expect(isLit('A'), isTrue);
      await mouse.moveTo(seamAB);
      await tester.pump();
      expect(isLit('A'), isTrue, reason: '4 px seam holds active item');

      await mouseClick(seamAB);
      expect(hits, ['A']);

      // Direct click inside B invokes B once (no double-firing from region).
      hits.clear();
      await mouseClick(rectB.center);
      expect(hits, ['B']);

      // Wider 24 px gap clears highlight under default nearest: false and
      // clicking there does nothing.
      hits.clear();
      await mouse.moveTo(wideGapBC);
      await tester.pump();
      expect(isLit('B'), isFalse);
      expect(isLit('C'), isFalse);
      await mouseClick(wideGapBC);
      expect(hits, isEmpty);

      // Only real gaps forward clicks. Disabled rows can share the highlight.
      await tester.pumpWidget(buildList(nearest: true));
      await tester.pump();

      hits.clear();
      await mouseClick(Offset(rectB.center.dx, rectB.bottom + 6));
      expect(hits, ['B'], reason: 'upper half of gap clicks B');

      hits.clear();
      await mouseClick(Offset(rectDisabled.center.dx, rectDisabled.bottom - 4));
      expect(hits, isEmpty, reason: 'a disabled row is not a gap');

      // Direct click on C still fires only once.
      hits.clear();
      await mouseClick(rectC.center);
      expect(hits, ['C']);

      // Excluded independent CoilButton keeps its own click.
      hits.clear();
      buttonHits = 0;
      await mouseClick(tester.getCenter(find.text('Independent')));
      expect(buttonHits, 1);
      expect(hits, isEmpty);

      // Touch taps in a gap never route through gapClick.
      hits.clear();
      await tester.tapAt(Offset(rectB.center.dx, rectB.bottom + 6));
      await tester.pumpAndSettle();
      expect(hits, isEmpty);

      // gapClickMaxDistance caps reach while keeping close gaps clickable.
      await tester.pumpWidget(
        buildList(nearest: true, gapClickMaxDistance: 4),
      );
      await tester.pump();
      hits.clear();
      await mouseClick(Offset(rectB.center.dx, rectB.bottom + 10));
      expect(hits, isEmpty);
      await mouseClick(Offset(rectB.center.dx, rectB.bottom + 2));
      expect(hits, ['B']);

      // gapClick: false keeps gaps non-clickable even when nearest: true.
      await tester.pumpWidget(buildList(nearest: true, gapClick: false));
      await tester.pump();
      hits.clear();
      await mouseClick(Offset(rectB.center.dx, rectB.bottom + 2));
      expect(hits, isEmpty);

      // CoilHoverScope propagates into standalone CoilHoverHighlight, nested
      // scopes merge unset fields, and explicit region parameters win.
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 240,
            child: CoilHoverScope(
              nearest: true,
              child: CoilHoverScope(
                gapClick: false,
                child: CoilHoverHighlight(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CoilHoverItem(
                        child: CoilInteraction(
                          onPressed: () => hits.add('S1'),
                          builder: (context, states, _) => const SizedBox(
                            key: ValueKey('scope-1'),
                            height: 32,
                            child: Text('S1'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      CoilHoverItem(
                        child: CoilInteraction(
                          onPressed: () => hits.add('S2'),
                          builder: (context, states, _) => const SizedBox(
                            key: ValueKey('scope-2'),
                            height: 32,
                            child: Text('S2'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final rectS1 = rectOf('scope-1');
      final scopeGap = Offset(rectS1.center.dx, rectS1.bottom + 4);
      hits.clear();
      await mouse.moveTo(scopeGap);
      await tester.pump();
      expect(
        isLit('S1'),
        isTrue,
        reason: 'inner CoilHoverScope inherits outer nearest: true',
      );
      await mouseClick(scopeGap);
      expect(
        hits,
        isEmpty,
        reason: 'inner CoilHoverScope overrides gapClick: false',
      );

      // Explicit nearest: false on CoilHoverHighlight overrides an enclosing
      // CoilHoverScope(nearest: true).
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 240,
            child: CoilHoverScope(
              nearest: true,
              child: CoilHoverHighlight(
                nearest: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CoilHoverItem(
                      child: CoilInteraction(
                        onPressed: () => hits.add('S1'),
                        builder: (context, states, _) => const SizedBox(
                          key: ValueKey('scope-1'),
                          height: 32,
                          child: Text('S1'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    CoilHoverItem(
                      child: CoilInteraction(
                        onPressed: () => hits.add('S2'),
                        builder: (context, states, _) => const SizedBox(
                          key: ValueKey('scope-2'),
                          height: 32,
                          child: Text('S2'),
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
      await tester.pump();
      await mouse.moveTo(scopeGap);
      await tester.pump();
      expect(isLit('S1'), isFalse);
      expect(isLit('S2'), isFalse);

      // CoilSidebar opts into cross-group gap clicks unless scoped out.
      var picked = 'First';
      var actionHits = 0;
      var sidebarNearest = false;
      late StateSetter setSidebarState;
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 240,
            height: 300,
            child: StatefulBuilder(
              builder: (context, setState) {
                setSidebarState = setState;
                Widget sidebar = CoilSidebar(
                  children: [
                    CoilSidebarGroup(
                      label: const Text('Group One'),
                      child: CoilSidebarMenu(
                        items: [
                          CoilSidebarItem(
                            label: const Text('First'),
                            selected: picked == 'First',
                            actions: [
                              CoilAction(
                                label: const Text('Pin'),
                                searchText: 'Pin',
                                leading: const TestIcon(TestGlyph.plus),
                                onPressed: () => actionHits++,
                              ),
                            ],
                            onPressed: () => setState(() => picked = 'First'),
                          ),
                        ],
                      ),
                    ),
                    const CoilSidebarSeparator(),
                    CoilSidebarGroup(
                      label: const Text('Group Two'),
                      child: CoilSidebarMenu(
                        items: [
                          CoilSidebarItem(
                            label: const Text('Second'),
                            selected: picked == 'Second',
                            onPressed: () => setState(() => picked = 'Second'),
                          ),
                          const CoilSidebarItem(label: Text('Unavailable')),
                        ],
                      ),
                    ),
                  ],
                );
                if (!sidebarNearest) {
                  sidebar = CoilHoverScope(nearest: false, child: sidebar);
                }
                return sidebar;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // With nearest off, clicking Group Two's static label does nothing.
      final groupTwoLabel = tester.getCenter(find.text('Group Two'));
      await mouseClick(groupTwoLabel);
      expect(picked, 'First');

      // By default the label lights and picks Second.
      setSidebarState(() => sidebarNearest = true);
      await tester.pumpAndSettle();
      await mouseClick(tester.getCenter(find.text('Unavailable')));
      expect(picked, 'First');
      await mouseClick(groupTwoLabel);
      expect(picked, 'Second');

      // Clicking a row's own inline action button activates the action (not
      // the row selection).
      final firstRow = tester.getCenter(find.text('First'));
      await mouse.moveTo(firstRow);
      await tester.pumpAndSettle();
      await mouseClick(tester.getCenter(find.bySemanticsLabel('Pin')));
      expect(actionHits, 1);
      expect(picked, 'Second');
    },
  );
}
