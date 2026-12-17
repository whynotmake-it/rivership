import 'package:coil/coil.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/select_harness.dart';

Future<TestGesture> _mouse(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  return mouse;
}

Rect _bubble(WidgetTester tester) =>
    tester.getRect(find.byType(CoilTooltipBubble));

Widget _button(String name, {double width = 200}) => CoilTooltip(
  message: Text(name, semanticsLabel: 'Show $name'),
  child: SizedBox(
    width: width,
    height: 48,
    child: CoilButton.icon(
      semanticLabel: name,
      icon: const SizedBox.shrink(),
      onPressed: () {},
    ),
  ),
);

void main() {
  testWidgets('opens at the latest hover, follows through a sweep and '
      'settles between cursor and center without bobbing', (tester) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(testApp(home: Center(child: _button('Details'))));
    final control = find.bySemanticsLabel('Details');
    final anchor = tester.getRect(control);
    final mouse = await _mouse(tester);
    final left = anchor.centerLeft + const Offset(12, 0);
    await mouse.moveTo(anchor.center);
    await mouse.moveTo(left);
    await tester.pump(CoilTooltipAnchor.hoverDelay);
    await tester.pumpAndSettle();
    final start = _bubble(tester);
    expect(start.center.dx, inExclusiveRange(left.dx, anchor.center.dx));
    expect(start.bottom, lessThan(anchor.top));

    // Keep changing the destination before the spring has time to settle.
    // It must make progress during input, not just after the last sample.
    var previous = start;
    for (final delta in const [
      Offset(10, -12),
      Offset(30, 12),
      Offset(55, -12),
      Offset(80, 12),
    ]) {
      final cursor = anchor.center + delta;
      await mouse.moveTo(cursor);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final moving = _bubble(tester);
      expect(moving.center.dx, inExclusiveRange(previous.center.dx, cursor.dx));
      expect(moving.bottom, previous.bottom);
      previous = moving;
    }
    await tester.pumpAndSettle();
    final end = _bubble(tester);
    expect(end.center.dx, inExclusiveRange(previous.center.dx, anchor.right));
    expect(end.center.dx, greaterThan(anchor.center.dx));
    expect(end.bottom, start.bottom);

    // Only the button announces the hint, even after tracking and repaint.
    final node = tester.getSemantics(control);
    expect(node.getSemanticsData().tooltip, 'Show Details');
    expect(find.bySemanticsLabel('Show Details'), findsNothing);
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(_bubble(tester).center.dx, anchor.center.dx);
  });

  testWidgets('the group takes the new button’s pointer and keeps a '
      'stronger hold on small buttons', (tester) async {
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(
      testApp(
        home: Center(
          child: CoilTooltipGroup(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [_button('First', width: 40), _button('Second')],
            ),
          ),
        ),
      ),
    );
    final small = tester.getRect(find.bySemanticsLabel('First'));
    final wide = tester.getRect(find.bySemanticsLabel('Second'));
    final mouse = await _mouse(tester);
    final bias = Offset(small.width / 3, 0);
    await mouse.moveTo(small.center + bias);
    await tester.pump(CoilTooltipAnchor.hoverDelay);
    await tester.pumpAndSettle();
    final lean = _bubble(tester).center.dx - small.center.dx;
    expect(lean, inExclusiveRange(0, bias.dx));

    await mouse.moveTo(wide.center + bias);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(
      _bubble(tester).center.dx,
      inExclusiveRange(small.center.dx + lean, wide.center.dx + bias.dx),
    );
    await tester.pumpAndSettle();
    expect(
      _bubble(tester).center.dx - wide.center.dx,
      inExclusiveRange(lean, bias.dx),
    );
    await mouse.moveTo(wide.center - bias);
    await tester.pumpAndSettle();
    expect(_bubble(tester).center.dx, lessThan(wide.center.dx));
    expect(find.text('First'), findsNothing);
  });

  testWidgets('a scaled RTL trigger flips once, then follows vertically '
      'inside the safe area', (tester) async {
    useScreen(tester, TestScreen.phone);
    await tester.pumpWidget(
      testApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Align(
            alignment: Alignment.centerRight,
            child: Transform.scale(
              scale: 1.5,
              alignment: Alignment.centerRight,
              child: const CoilTooltip(
                side: CoilTooltipSide.start,
                message: Text('Resize'),
                child: SizedBox(width: 32, height: 540),
              ),
            ),
          ),
        ),
      ),
    );
    const screen = TestScreen.phone;
    final safe = screen.padding.deflateRect(Offset.zero & screen.size);
    final middle = Offset(safe.right - 12, screen.size.height / 2);
    final mouse = await _mouse(tester);
    await mouse.moveTo(middle);
    await tester.pump(CoilTooltipAnchor.hoverDelay);
    await tester.pumpAndSettle();
    final start = _bubble(tester);
    expect(start.right, lessThan(middle.dx));
    await mouse.moveTo(Offset(middle.dx, safe.top));
    await tester.pumpAndSettle();
    final top = _bubble(tester);
    expect(top.top, greaterThan(safe.top));
    expect(top.bottom, lessThan(start.top));
    expect(top.right, start.right);
    await mouse.moveTo(Offset(middle.dx, safe.bottom));
    await tester.pumpAndSettle();
    final bottom = _bubble(tester);
    expect(bottom.bottom, lessThan(safe.bottom));
    expect(bottom.top, greaterThan(start.bottom));
    expect(bottom.right, start.right);
  });

  testWidgets('reduced motion pins the label even across a hover sweep', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    useScreen(tester, TestScreen.desktop);
    await tester.pumpWidget(testApp(home: Center(child: _button('History'))));
    final anchor = tester.getRect(find.bySemanticsLabel('History'));
    final mouse = await _mouse(tester);
    await mouse.moveTo(anchor.centerLeft + const Offset(4, 0));
    await tester.pump(CoilTooltipAnchor.hoverDelay);
    await tester.pumpAndSettle();
    final start = _bubble(tester);
    expect(start.center.dx, anchor.center.dx);
    await mouse.moveTo(anchor.centerRight - const Offset(4, 0));
    await tester.pumpAndSettle();
    expect(_bubble(tester), start);
  });
}
