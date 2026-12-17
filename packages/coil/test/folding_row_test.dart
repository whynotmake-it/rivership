import 'dart:ui' show SemanticsAction;

import 'package:coil/coil.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/paint_probe.dart';
import 'src/select_harness.dart';

typedef _Frame = ({double width, double ink});

void main() {
  testWidgets('the first frame fits the compact controls, even while open', (
    tester,
  ) async {
    final width = ValueNotifier<double>(300);
    final sendWidth = ValueNotifier<double>(48);
    final label = ValueNotifier('Send to everyone');
    addTearDown(width.dispose);
    addTearDown(sendWidth.dispose);
    addTearDown(label.dispose);
    const spacing = 8.0;
    const attachWidth = 36.0;
    // Both items fit side by side at full width. With the controls in
    // place they may wrap onto two lines, taller than either control.
    const field = Wrap(
      children: [
        SizedBox(width: 110, height: 24),
        SizedBox(width: 110, height: 24),
      ],
    );
    const middle = SizedBox(width: double.infinity, height: 20);

    await tester.pumpWidget(
      testApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Center(
            child: ValueListenableBuilder(
              valueListenable: width,
              builder: (_, width, child) =>
                  SizedBox(width: width, child: child),
              child: CoilFoldingRow(
                spacing: spacing,
                leading: const SizedBox.square(dimension: attachWidth),
                trailing: ValueListenableBuilder(
                  valueListenable: sendWidth,
                  builder: (_, width, _) => SizedBox(width: width, height: 36),
                ),
                expandedLeading: const Text('Attach'),
                expandedContent: middle,
                expandedTrailing: ValueListenableBuilder(
                  valueListenable: label,
                  builder: (_, text, _) => Text(text),
                ),
                child: field,
              ),
            ),
          ),
        ),
      ),
    );

    void expectLayout({required bool inline}) {
      final compact = width.value - attachWidth - sendWidth.value - 2 * spacing;
      final editor = tester.getRect(find.byWidget(field));
      expect(editor.width, inline ? compact : width.value);
      if (inline) return;
      final model = tester.getRect(find.byWidget(middle));
      final attach = tester.getRect(find.text('Attach'));
      final send = tester.getRect(find.text(label.value));
      expect(editor.bottom, lessThanOrEqualTo(model.top));
      expect(model.left, attach.right + spacing);
      expect(model.right, send.left - spacing);
    }

    expectLayout(inline: false);
    label.value = 'Go';
    await tester.pump();
    expectLayout(inline: false);
    width.value = 350;
    await tester.pump();
    expectLayout(inline: true);

    // Only the compact button rebuilds. It must still be measured when hidden.
    sendWidth.value = 100;
    await tester.pump();
    expectLayout(inline: false);
    sendWidth.value = 48;
    await tester.pump();
    expectLayout(inline: true);
  });

  testWidgets('only the visible action takes taps, focus and screen reader '
      'actions across a fold', (tester) async {
    final inline = ValueNotifier(true);
    addTearDown(inline.dispose);
    String? pressed;
    Widget action(String label) => CoilButton(
      onPressed: () => pressed = label,
      child: Text(label),
    );

    await tester.pumpWidget(
      testApp(
        home: Center(
          child: ValueListenableBuilder(
            valueListenable: inline,
            builder: (_, fits, _) => CoilFoldingRow(
              forceExpanded: !fits,
              trailing: action('Send'),
              expandedTrailing: action('Send to team'),
              child: const Text('Draft'),
            ),
          ),
        ),
      ),
    );

    Future<void> checkAction(String active, String hidden) async {
      expect(find.semantics.byLabel(hidden), findsNothing);
      expect(
        find.text(hidden, skipOffstage: false).hitTestable(),
        findsNothing,
      );
      pressed = null;
      tester.semantics.performAction(
        find.semantics.byLabel(active),
        SemanticsAction.tap,
      );
      expect(pressed, active);
      pressed = null;
      await tester.tap(find.text(active));
      expect(pressed, active);
      pressed = null;
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(pressed, active);
    }

    await checkAction('Send', 'Send to team');
    inline.value = false;
    do {
      await tester.pump(const Duration(milliseconds: 16));
      final active = find.semantics.byLabel(RegExp('^Send')).evaluate().single;
      for (final label in ['Send', 'Send to team']) {
        expect(
          find.text(label, skipOffstage: false).hitTestable(),
          label == active.label ? findsOneWidget : findsNothing,
        );
      }
    } while (tester.binding.hasScheduledFrame);
    pressed = null;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(pressed, isNot('Send'), reason: 'The hidden button must lose focus');
    await checkAction('Send to team', 'Send');
  });

  testWidgets('Send grows and shrinks as the picker fades, even when '
      'the draft folds back mid-reveal', (tester) async {
    final inline = ValueNotifier(true);
    addTearDown(inline.dispose);
    const row = ValueKey('row');
    const send = ValueKey('send');
    const icon = CoilIcon(CoilIconRole.send);
    final picker = CoilButton(onPressed: () {}, child: const Text('Sonnet'));
    await tester.pumpWidget(
      testApp(
        home: Center(
          child: RepaintBoundary(
            key: row,
            child: ValueListenableBuilder(
              valueListenable: inline,
              builder: (_, fits, _) => CoilFoldingRow(
                forceExpanded: !fits,
                trailing: CoilButton.icon(
                  key: send,
                  semanticLabel: 'Send',
                  onPressed: () {},
                  icon: icon,
                ),
                expandedTrailing: CoilButton(
                  key: send,
                  onPressed: () {},
                  trailing: icon,
                  child: const Text('Send'),
                ),
                expandedContent: Align(
                  alignment: AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  child: picker,
                ),
                child: const SizedBox(height: 24),
              ),
            ),
          ),
        ),
      ),
    );

    final action = find.byKey(send, skipOffstage: false).hitTestable();
    final model = find.byWidget(picker, skipOffstage: false);
    // Sample actual paint on a transparent backdrop. A mounted button
    // behind zero opacity must not intercept taps or be announced.
    Future<double> inkAt(Finder button) async =>
        (await colorAt(tester, find.byKey(row), tester.getCenter(button))).a;

    Future<_Frame> frame() async {
      final sendAction = find.semantics.byLabel('Send').evaluate().single;
      final data = sendAction.getSemanticsData();
      expect(data.flagsCollection.isHidden, isFalse);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(action, findsOneWidget);
      expect(await inkAt(action), isPositive);
      final ink = model.evaluate().isEmpty ? 0.0 : await inkAt(model);
      final available = model.hitTestable().evaluate().isNotEmpty;
      if (available) expect(ink, isPositive);
      expect(
        find.semantics.byLabel('Sonnet'),
        available ? findsOne : findsNothing,
      );
      // The row scales the button in paint, not by resizing its label.
      final width =
          tester.getTopRight(action).dx - tester.getTopLeft(action).dx;
      return (width: width, ink: ink);
    }

    final compact = await frame();
    Future<List<_Frame>> fold({bool interrupt = false}) async {
      inline.value = !inline.value;
      final frames = <_Frame>[];
      do {
        await tester.pump(const Duration(milliseconds: 16));
        frames.add(await frame());
        if (interrupt && frames.last.ink > compact.ink) break;
      } while (tester.binding.hasScheduledFrame);
      return frames;
    }

    final opening = await fold();
    final expanded = opening.last;
    expect(model.hitTestable(), findsOneWidget);
    final closing = await fold();
    expect(model.hitTestable(), findsNothing);
    final growing = inExclusiveRange(compact.width, expanded.width);
    final fading = inExclusiveRange(compact.ink, expanded.ink);
    for (final frames in [opening, closing]) {
      expect(frames.map((f) => f.width), contains(growing));
      expect(frames.map((f) => f.ink), contains(fading));
    }
    expect(closing.last, compact);

    // Interrupt a real in-between frame rather than assuming a duration.
    await fold(interrupt: true);
    inline.value = true;
    await tester.pump();
    expect((await frame()).ink, fading);
    await tester.pumpAndSettle();
    expect(await frame(), compact);
  });

  testWidgets('a second Return during the slide can still paint into the '
      'padding above the draft', (tester) async {
    useScreen(tester, TestScreen.phone);
    final lines = ValueNotifier(1);
    addTearDown(lines.dispose);
    const field = ValueKey('draft');
    const padding = EdgeInsets.only(top: 12);
    final ink = CoilColors.light.foreground;
    await tester.pumpWidget(
      testApp(
        home: Align(
          alignment: Alignment.bottomCenter,
          child: RepaintBoundary(
            key: const ValueKey('surface'),
            child: ClipRSuperellipse(
              borderRadius: BorderRadius.circular(16),
              child: ValueListenableBuilder(
                valueListenable: lines,
                builder: (_, count, _) => CoilFoldingRow(
                  leading: const SizedBox.square(dimension: 40),
                  expandedPadding: padding,
                  child: SizedBox(
                    key: field,
                    height: count * 24.0,
                    // Stand in for a line moving above the editor's layout box.
                    child: Transform.translate(
                      offset: Offset(0, -padding.top),
                      child: RepaintBoundary(child: ColoredBox(color: ink)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    Rect draft() => tester.getRect(find.byKey(field));
    Future<void> checkPadding() async {
      final surface = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('surface')),
      );
      final gap = surface.globalToLocal(draft().topCenter).dy;
      expect(gap, isPositive);
      // Rasterize at device density: a huge clip can erase a composited
      // draft at 2x even when its layout and 1x paint are both correct.
      final painted = await tester.runAsync(() async {
        final ratio = tester.view.devicePixelRatio;
        final image = await surface.toImage(pixelRatio: ratio);
        final data = await image.toByteData();
        final x = image.width ~/ 2;
        final y = (gap * ratio / 2).floor();
        final pixel = y * image.width + x;
        image.dispose();
        return data!.getUint8(pixel * 4 + 3) > 0;
      });
      expect(painted, isTrue);
    }

    final inline = draft().left;
    lines.value++;
    do {
      await tester.pump(const Duration(milliseconds: 16));
    } while (draft().left == inline && tester.binding.hasScheduledFrame);
    lines.value++;
    await tester.pump();
    final sliding = draft().left;
    await checkPadding();
    await tester.pumpAndSettle();
    expect(sliding, inExclusiveRange(draft().left, inline));
    await checkPadding();
  });

  testWidgets('a bottom-anchored editor keeps its selection across the fold '
      'and its caret still as new lines arrive', (tester) async {
    final controller = TextEditingController(text: 'Draft');
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      testApp(
        home: Align(
          alignment: Alignment.bottomCenter,
          child: CoilTextFieldCore(
            controller: controller,
            focusNode: focus,
            minLines: 1,
            maxLines: 6,
            decorationBuilder: (_, field) => CoilFoldingRow(
              leading: const Text('Attach'),
              trailing: const Text('Send'),
              child: field,
            ),
          ),
        ),
      ),
    );
    final field = find.byType(EditableText);
    await tester.showKeyboard(field);
    const selected = TextEditingValue(
      text: 'Draft\n',
      selection: TextSelection(baseOffset: 0, extentOffset: 'Draft'.length),
    );
    tester.testTextInput.updateEditingValue(selected);
    await tester.pump();
    // The viewport may move, but the draft must not rewrap on every tick.
    final draft = tester.state<EditableTextState>(field);
    final width = draft.renderEditable.size.width;
    do {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.state<EditableTextState>(field), same(draft));
      expect(draft.renderEditable.size.width, width);
      expect(controller.value, selected);
      expect(focus.hasFocus, isTrue);
    } while (tester.binding.hasScheduledFrame);
    expect(
      tester.getBottomLeft(field).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.text('Send')).dy),
    );

    Offset caret() {
      final editor = tester.state<EditableTextState>(field).renderEditable;
      final rect = editor.getLocalRectForCaret(controller.selection.extent);
      return editor.localToGlobal(rect.topLeft);
    }

    tester.testTextInput.enterText(selected.text);
    await tester.pumpAndSettle();
    final start = caret();
    final top = tester.getTopLeft(field).dy;
    tester.testTextInput.enterText('${selected.text}More\n');
    await tester.pump();
    expect(tester.getTopLeft(field).dy, lessThan(top));
    expect(caret(), start);
    await tester.pumpAndSettle();
    expect(caret(), start);
  });
}
