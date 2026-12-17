import 'package:coil/coil.dart';
import 'package:coil_example/src/pages/components/composer_recipe_page.dart';
import 'package:coil_example/src/shell/settings.dart';
import 'package:coil_example/src/widgets/chat_composer.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final tier in [CatalogTier.touch, CatalogTier.pointer]) {
    testWidgets(
      'switching layouts and stopping a reply keep the draft '
      'and queued context (${tier.name})',
      (tester) async {
        final settings = CatalogSettings()..tier = tier;
        addTearDown(settings.dispose);
        await tester.pumpWidget(
          CatalogSettingsScope(
            settings: settings,
            child: WidgetsApp(
              color: CoilColors.light.background,
              builder: (_, child) => CatalogEnvironment(child: child!),
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (context, _, _) => Center(
                  child: SizedBox(
                    width: tier == CatalogTier.touch ? 256 : 680,
                    child: const SingleChildScrollView(child: ComposerStudy()),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final field = find.byType(EditableText);
        final editor = tester.state<EditableTextState>(field);
        final composer = find.byType(ChatComposer);
        Finder action(String label) => find
            .descendant(of: composer, matching: find.bySemanticsLabel(label))
            .hitTestable();

        void expectInlineFollowUp() {
          final input = tester.getRect(field);
          final stop = tester.getRect(action('Stop'));
          final queue = tester.getRect(action('Queue'));
          final row = tester
              .getRect(action('Add context'))
              .expandToInclude(queue);
          expect(row.contains(input.center), isTrue);
          expect(row.contains(stop.center), isTrue);
          expect(input.overlaps(stop), isFalse);
          expect(stop.overlaps(queue), isFalse);
          expect(editor.widget.focusNode.hasFocus, isTrue);
        }

        await tester.tap(find.text('Example'));
        await tester.pumpAndSettle();
        await tester.enterText(field, 'Use this photo.');
        await tester.tap(find.text('Workbench').hitTestable());
        await tester.pumpAndSettle();
        expect(tester.state<EditableTextState>(field), same(editor));
        expect(editor.widget.controller.text, 'Use this photo.');
        await tester.tap(find.text('Fold').hitTestable());
        await tester.pumpAndSettle();
        await tester.tap(action('Remove brief.pdf'));
        await tester.pumpAndSettle();
        await tester.tap(action('Send'));
        await tester.pumpAndSettle();
        expect(editor.widget.controller.text, isEmpty);
        expect(find.text('Use this photo.'), findsWidgets);
        expectInlineFollowUp();

        await tester.tap(action('Add context'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('notes.md').hitTestable());
        await tester.pumpAndSettle();
        await tester.tap(action('Queue'));
        await tester.pump();
        await tester.enterText(field, 'Unsent follow-up');
        await tester.tap(action('Stop'));
        await tester.pumpAndSettle();
        expect(editor.widget.controller.text, 'Unsent follow-up');
        expect(find.text('Queue paused'), findsOneWidget);
        await tester.tap(find.text('Resume').hitTestable());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.bySemanticsLabel('notes.md'), findsWidgets);
        expect(editor.widget.controller.text, 'Unsent follow-up');

        settings.rtl = true;
        await tester.enterText(field, 'Try it');
        await tester.pumpAndSettle();
        expectInlineFollowUp();
        if (tier == CatalogTier.touch) {
          await tester.tap(action('Queue'));
        } else {
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        }
        await tester.pumpAndSettle();
        expect(editor.widget.controller.text, isEmpty);
        expectInlineFollowUp();
        tester.testTextInput.enterText('Wait');
        await tester.pumpAndSettle();
        expectInlineFollowUp();
        await tester.tap(action('Stop'));
        await tester.pumpAndSettle();
        expect(editor.widget.controller.text, 'Wait');
        expect(find.text('Try it'), findsWidgets);
      },
      variant: TargetPlatformVariant.only(
        tier == CatalogTier.touch
            ? TargetPlatform.android
            : TargetPlatform.macOS,
      ),
    );
  }
}
