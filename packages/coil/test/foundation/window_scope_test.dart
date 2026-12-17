import 'package:coil/coil.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _appearance(ValueChanged<bool> report) => Builder(
  builder: (context) {
    report(CoilWindowScope.activeOf(context));
    return const SizedBox();
  },
);

void main() {
  testWidgets(
    'a window scope updates a route and its open overlay together',
    (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      late bool page;
      late bool popup;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          navigatorKey: navigator,
          builder: (_, child) => CoilWindowScope(
            child: CoilTheme(data: CoilThemeData.light, child: child!),
          ),
          onGenerateRoute: (settings) => PageRouteBuilder<void>(
            settings: settings,
            pageBuilder: (_, _, _) => CoilTheme.override(
              transform: (theme) => theme.copyWith(shape: CoilShape.pill),
              child: _appearance((active) => page = active),
            ),
          ),
        ),
      );
      final entry = OverlayEntry(
        builder: (_) => _appearance((active) => popup = active),
      );
      navigator.currentState!.overlay!.insert(entry);
      await tester.pump();
      expect((page, popup), (true, true));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect((page, popup), (false, false));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect((page, popup), (true, true));
      entry
        ..remove()
        ..dispose();
    },
    variant: TargetPlatformVariant.desktop(),
  );

  testWidgets(
    'window overrides survive nested themes and release to current activity',
    (tester) async {
      late bool first;
      late bool second;
      final editor = CoilTheme(
        data: CoilThemeData.light,
        child: _appearance((active) => first = active),
      );
      final preview = _appearance((active) => second = active);
      Future<void> windows({bool? editorActive, bool? previewActive}) =>
          tester.pumpWidget(
            Column(
              children: [
                CoilWindowScope(active: editorActive, child: editor),
                CoilWindowScope(active: previewActive, child: preview),
              ],
            ),
          );

      await windows(editorActive: false, previewActive: true);
      expect((first, second), (false, true));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect((first, second), (false, true));

      await windows(editorActive: true, previewActive: false);
      expect((first, second), (true, false));
      await windows(previewActive: false);
      expect((first, second), (false, false));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect((first, second), (true, false));

      await windows(editorActive: false);
      expect((first, second), (false, true));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'only scoped content follows desktop lifecycle without a theme',
    (tester) async {
      late bool outside;
      late bool window;
      late bool preview;
      final previewContent = _appearance((active) => preview = active);
      final content = _appearance((active) => window = active);
      Widget app({bool? windowActive, bool? previewActive}) => Column(
        children: [
          _appearance((active) => outside = active),
          CoilWindowScope(
            active: windowActive,
            child: Column(
              children: [
                content,
                CoilWindowScope(active: previewActive, child: previewContent),
              ],
            ),
          ),
        ],
      );
      await tester.pumpWidget(app());
      expect((window, preview), (true, true));
      await tester.pumpWidget(app(windowActive: false, previewActive: true));
      expect((window, preview), (false, true));
      await tester.pumpWidget(app(windowActive: false));
      expect((window, preview), (false, false));
      await tester.pumpWidget(app());
      for (final state in [
        AppLifecycleState.resumed,
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.detached,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        // Flutter normally stops scheduling frames while hidden or detached.
        tester.binding.scheduleForcedFrame();
        await tester.pump();
        expect(outside, isTrue);
        expect(preview, window);
        expect(
          window,
          state == AppLifecycleState.resumed ||
              state == AppLifecycleState.detached,
          reason: state.name,
        );
      }
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'phone interruptions do not deactivate a window, but a host can',
    (tester) async {
      late bool window;
      final child = _appearance((active) => window = active);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpWidget(CoilWindowScope(child: child));
      expect(window, isTrue);
      await tester.pumpWidget(CoilWindowScope(active: false, child: child));
      expect(window, isFalse);
      await tester.pumpWidget(CoilWindowScope(child: child));
      expect(window, isTrue);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    },
    variant: TargetPlatformVariant.mobile(),
  );
}
