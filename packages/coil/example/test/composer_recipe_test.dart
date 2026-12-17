import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:coil_example/src/app.dart';
import 'package:coil_example/src/pages/components/composer_recipe.dart'
    as recipe;
import 'package:coil_example/src/pages/components/composer_recipe_page.dart';
import 'package:coil_example/src/pages/home_page.dart';
import 'package:coil_example/src/shell/routes.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.macOS,
  });
  testWidgets('a draft that fits only above the toolbar stays unfolded', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(800, 844);
    addTearDown(tester.view.reset);
    recipe.main();
    await tester.pumpAndSettle();
    final field = find.byType(EditableText);
    final attach = find.bySemanticsLabel('Attach brief.pdf');
    final editor = tester.state<EditableTextState>(field);
    final compact = tester.getSize(field);
    const text = 'Try a different cover';
    await tester.enterText(field, text);
    await tester.pumpAndSettle();
    expect(tester.getSize(field), compact);

    // Narrow the window until the last word needs the space under a button.
    final caret = editor.renderEditable.getLocalRectForCaret(
      editor.widget.controller.selection.extent,
    );
    final chrome = tester.view.physicalSize.width - compact.width;
    final width = chrome + caret.left - tester.getSize(attach).width / 2;
    tester.view.physicalSize = Size(width, 844);
    await tester.pumpAndSettle();
    expect(tester.getRect(field).bottom, lessThan(tester.getRect(attach).top));
    expect(tester.getSize(field).height, compact.height);
    expect(tester.state<EditableTextState>(field), same(editor));
    expect(editor.widget.controller.text, text);

    await tester.enterText(field, 'Shorter');
    await tester.pumpAndSettle();
    expect(tester.getCenter(field).dy, tester.getCenter(attach).dy);
    expect(editor.widget.focusNode.hasFocus, isTrue);
  }, variant: platforms);

  testWidgets('attach, choose a model and send in the standalone Fold', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    recipe.main();
    await tester.pumpAndSettle();
    final field = find.byType(EditableText);
    final draft = tester.widget<EditableText>(field).controller;
    Finder picker(String model) =>
        find.bySemanticsLabel(RegExp(RegExp.escape(model))).hitTestable();

    void expectBesideSend(String model) {
      final menu = tester.getRect(picker(model));
      final send = tester.getRect(find.bySemanticsLabel('Send').hitTestable());
      expect(menu.center.dy, send.center.dy);
      expect(menu.right, lessThanOrEqualTo(send.left));
      expect(send.left - menu.right, lessThan(send.height));
    }

    await tester.enterText(field, 'Hi');
    await tester.pumpAndSettle();
    expectBesideSend('Sonnet 4.6');
    await tester.tap(picker('Sonnet 4.6'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Opus 4.6').hitTestable());
    await tester.pumpAndSettle();
    expect(draft.text, 'Hi');

    await tester.enterText(field, '  First line\nSecond line  ');
    await tester.pumpAndSettle();
    expectBesideSend('Opus 4.6');
    await tester.tap(picker('Opus 4.6'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sonnet 4.6').hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send').hitTestable());
    await tester.pumpAndSettle();
    expect(draft.text, isEmpty);
    expect(find.text('First line\nSecond line'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Attach brief.pdf'));
    await tester.pumpAndSettle();
    expectBesideSend('Sonnet 4.6');
    await tester.tap(find.text('Send').hitTestable());
    await tester.pumpAndSettle();
    expect(draft.text, isEmpty);
    expect(find.bySemanticsLabel('brief.pdf'), findsOneWidget);
  });

  testWidgets('copy the running Fold layout, standalone file and catalog', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1200, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const CoilCatalogApp(devTools: false));
    await tester.pumpAndSettle();
    final router = AutoRouter.of(tester.element(find.byType(HomePage)));
    unawaited(router.push(NamedRoute(catalogRouteName(composerRecipeEntry))));
    await tester.pumpAndSettle();

    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );

    Future<void> tap(Finder target) async {
      await Scrollable.ensureVisible(
        tester.element(target.first),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(target.hitTestable());
      await tester.pumpAndSettle();
    }

    Future<void> copy(String path) async {
      clipboard = null;
      await tap(find.bySemanticsLabel('Copy code').last);
      expect(clipboard, (await rootBundle.loadString(path)).trim());
      expect(find.text(clipboard!), findsOneWidget);
    }

    final field = find.byType(EditableText);
    await tester.enterText(field, 'Hello from the catalog');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(field).controller.text, isEmpty);
    expect(find.text('Hello from the catalog'), findsOneWidget);
    await tap(find.bySemanticsLabel('Copy code'));
    expect(clipboard, contains('CoilFoldingRow('));
    expect(find.text(clipboard!), findsOneWidget);
    await tap(find.text('main.dart').hitTestable());
    await copy('lib/src/pages/components/composer_recipe.dart');

    await tap(find.text('Workbench'));
    await tap(find.text('View catalog implementation'));
    await copy('lib/src/widgets/chat_composer.dart');
    await tap(find.text('Fold'));
    await copy('lib/src/widgets/chat_composer.dart');
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
