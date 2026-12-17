import 'package:coil/coil.dart';
import 'package:coil_example/src/app.dart';
import 'package:coil_example/src/shell/settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the reader keeps both toolbars usable over a scrolled story', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1200, 900);
    addTearDown(tester.view.reset);
    final settings = CatalogSettings()..tier = CatalogTier.pointer;
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      CoilCatalogApp(settings: settings, devTools: false),
    );
    await tester.pumpAndSettle();
    final entry = find.descendant(
      of: find.byType(CoilSidebar),
      matching: find.text('AppBar'),
    );
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    final title = find.text('A bend in the river');
    final position = Scrollable.of(tester.element(title)).position;
    final expanded = tester.getRect(title);
    final next = find.bySemanticsLabel('Next chapter');
    final control = tester.getRect(next);

    await tester.tap(find.text('Scroll down').hitTestable());
    await tester.pumpAndSettle();
    final pinned = tester.getRect(title);
    expect(pinned.height, lessThan(expanded.height));
    expect(tester.getRect(next), control);

    await tester.tap(find.text('Compact').hitTestable());
    await tester.pumpAndSettle();
    final compact = tester.getRect(title);
    final caption = find.text('Chapter 2 of 3');
    final subtitle = tester.getRect(caption);
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(tester.getRect(title), compact);
    expect(tester.getRect(caption), subtitle);
    expect(tester.getRect(next), control);
    final gradient = find.byWidgetPredicate(
      (w) => w is CoilSwitch && w.semanticLabel == 'Gradient',
    );
    for (var i = 0; i < 2; i++) {
      await tester.tap(gradient.hitTestable());
      await tester.pumpAndSettle();
      expect(position.pixels, position.maxScrollExtent);
      expect(tester.getRect(title), compact);
    }
    await tester.tap(next.hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Landfall').hitTestable(), findsOneWidget);
  });

  testWidgets('phone search opens a peer page; drawer returns home '
      'and settings remain reachable', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const CoilCatalogApp(devTools: false));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Search components'));
    await tester.pumpAndSettle();
    final search = find.descendant(
      of: find.byType(CoilCommandMenu),
      matching: find.byType(EditableText),
    );
    await tester.enterText(search, 'appb');
    await tester.pumpAndSettle();
    await tester.tap(find.text('AppBar').hitTestable());
    await tester.pumpAndSettle();
    final title = find.text('A bend in the river');
    final top = tester.getTopLeft(title);
    await tester.tap(find.text('Scroll down'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(title).dy, lessThan(top.dy));
    await tester.tap(find.text('Compact').hitTestable());
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(title).dy, lessThan(top.dy));
    await tester.tap(find.text('Large').hitTestable());
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(title), top);
    await tester.tap(find.bySemanticsLabel('Next chapter'));
    await tester.pumpAndSettle();
    expect(find.text('Landfall').hitTestable(), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Open catalog'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Find a component').hitTestable(), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Preview settings'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance').hitTestable(), findsWidgets);
  });

  testWidgets('a rotated phone preview still browses by drawer in RTL', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1200, 900);
    addTearDown(tester.view.reset);
    final settings = CatalogSettings()
      ..viewport = CatalogViewport.mobile
      ..device = CatalogDevice.pixel
      ..orientation = Orientation.landscape
      ..rtl = true;
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      CoilCatalogApp(settings: settings, devTools: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Open catalog'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Colors').hitTestable());
    await tester.pumpAndSettle();
    final heading = find.descendant(
      of: find.byType(CoilAppBar),
      matching: find.text('Colors'),
    );
    expect(
      tester.getSemantics(heading),
      isSemantics(label: 'Colors', isHeader: true),
    );
  });
}
