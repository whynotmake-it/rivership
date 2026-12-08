import 'dart:io';

import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaptest/snaptest.dart';
import 'package:turns/scroll.dart';
import 'package:turns_example/src/chapters/both_ends_chapter.dart';
import 'package:turns_example/src/chapters/jump_anywhere_chapter.dart';
import 'package:turns_example/src/chapters/pin_prompt_chapter.dart';
import 'package:turns_example/src/chapters/sticky_sections_chapter.dart';
import 'package:turns_example/src/chapters/streaming_markdown_chapter.dart';
import 'package:turns_example/src/course/chapter_page.dart';

/// Renders the README's images into `packages/turns/doc/readme/`:
///
/// ```sh
/// UPDATE_README_IMAGES=1 flutter test test/readme/readme_images_test.dart
/// ```
///
/// Each image is a chapter's stage, captured after the experiment ran, so
/// the README shows what the example measures.
final bool _update = Platform.environment['UPDATE_README_IMAGES'] == '1';

/// A plain 2x screen, so the images stay sharp on high-density displays.
final _screen = DeviceInfo.genericTablet(
  platform: TargetPlatform.macOS,
  id: 'readme',
  name: 'readme',
  screenSize: const Size(960, 900),
);

const _settings = SnaptestSettings(
  blockText: false,
  renderShadows: true,
  pathPrefix: '../../../doc/readme/',
);

Future<void> _wait(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _open(
  WidgetTester tester,
  Widget page, {
  Size size = const Size(960, 900),
}) async {
  tester.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final theme = CoilThemeData.light.copyWith(
    typography: CoilTypography.allo(),
  );
  await tester.pumpWidget(
    WidgetsApp(
      color: theme.colors.brand,
      debugShowCheckedModeBanner: false,
      builder: (context, _) => CoilTheme(
        data: theme,
        child: Builder(
          builder: (context) => ColoredBox(
            color: CoilTheme.of(context).colors.background,
            child: DefaultTextStyle(
              style: CoilTheme.textOf(context).body,
              child: page,
            ),
          ),
        ),
      ),
    ),
  );
  await _wait(tester, 600);
}

Future<void> _press(WidgetTester tester, String key, {int ms = 1500}) async {
  final button = find.byKey(Key(key));
  await tester.ensureVisible(button);
  await _wait(tester, 200);
  await tester.tap(button, warnIfMissed: false);
  await _wait(tester, ms);
}

Future<void> _snapStage(WidgetTester tester, String name) async {
  final stage = find.byType(ChapterStage);
  // In the middle of the page, clear of its scroll edge fades.
  await tester.ensureVisible(stage);
  await _wait(tester, 100);
  await Scrollable.ensureVisible(
    tester.element(stage),
    alignment: 0.5,
  );
  await _wait(tester, 200);
  await snap(name: name, crop: tester.getRect(stage), settings: _settings);
}

void main() {
  snapTest(
    'both ends',
    skip: !_update,
    devices: {_screen},
    settings: _settings,
    (tester) async {
      await _open(tester, const BothEndsChapter());
      await _press(tester, 'chapter.both_ends.older');
      await _snapStage(tester, 'both_ends');
    },
  );

  snapTest('jump', skip: !_update, devices: {_screen}, settings: _settings, (
    tester,
  ) async {
    await _open(tester, const JumpAnywhereChapter());
    await _press(tester, 'chapter.jump.go', ms: 2500);
    await _press(tester, 'chapter.jump.list');
    await _snapStage(tester, 'jump_anywhere');
  });

  snapTest('pin', skip: !_update, devices: {_screen}, settings: _settings, (
    tester,
  ) async {
    await _open(tester, const PinPromptChapter());
    await _press(tester, 'chapter.pin.send', ms: 8000);
    await _snapStage(tester, 'pin_the_prompt');
  });

  snapTest(
    'sections',
    skip: !_update,
    devices: {_screen},
    settings: _settings,
    (tester) async {
      await _open(tester, const StickySectionsChapter());
      final view = find.byType(TurnScrollView<String>).evaluate().isEmpty
          ? find.byWidgetPredicate((w) => w is TurnScrollView)
          : find.byType(TurnScrollView<String>);
      await tester.ensureVisible(find.byType(ChapterStage));
      await _wait(tester, 200);
      // Scroll back until one day pushes the floating pill of the next.
      await tester.drag(view.first, const Offset(0, 560));
      await _wait(tester, 1200);
      await _snapStage(tester, 'sticky_sections');
    },
  );

  snapTest(
    'markdown',
    skip: !_update,
    devices: {_screen},
    settings: _settings,
    (tester) async {
      await _open(tester, const StreamingMarkdownChapter());
      await _press(tester, 'chapter.markdown.play', ms: 9000);
      await _press(tester, 'chapter.markdown.play', ms: 300);
      await _snapStage(tester, 'streaming_markdown');
    },
  );
}
