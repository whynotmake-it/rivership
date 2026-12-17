import 'package:coil/coil.dart';
import 'package:coil_example/src/pages/components/activity_study.dart';
import 'package:coil_example/src/shell/settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('replay and a partial retry keep the disclosure in place', (
    tester,
  ) async {
    final settings = CatalogSettings()..tier = CatalogTier.pointer;
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      CatalogSettingsScope(
        settings: settings,
        child: WidgetsApp(
          color: CoilColors.light.background,
          builder: (_, _) => const CatalogEnvironment(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(24),
              child: ActivityStudy(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final disclosure = find.byType(CoilThinkingSteps);
    final anchor = tester.getTopLeft(disclosure);
    final summary = find.text('Checked 3 files');
    final answerStart = tester.getTopLeft(find.byType(CoilMarkdown)).dx;

    // Sample the handoffs, including the first frame after a timer fires.
    // A settled screenshot misses the jump when a result gets replaced.
    Future<void> advance({Finder? until}) async {
      await tester.pump();
      final clock = tester.binding.clock;
      final deadline = clock.fromNowBy(const Duration(seconds: 12));
      DateTime? settleBy;
      while (clock.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          tester.getTopLeft(disclosure),
          anchor,
          reason: 'Changes below the summary must not move its hit target',
        );
        if (until == null || until.evaluate().isNotEmpty) {
          settleBy ??= clock.fromNowBy(const Duration(milliseconds: 600));
        }
        if (settleBy != null && !clock.now().isBefore(settleBy)) return;
      }
      fail('Replay did not reach $until');
    }

    await tester.tap(summary);
    await advance();
    await tester.tap(find.text('Replay'));
    final searching = find.text('Finding stop handlers…');
    await advance(until: searching);
    expect(tester.getTopLeft(searching).dx, moreOrLessEquals(answerStart));
    expect(find.textContaining('Searching for'), findsNothing);
    await advance(until: find.text('Retry QueuedStack'));
    await tester.tap(find.text('1 read failed · 2 of 3'));
    await advance();
    await tester.tap(find.textContaining('chat_message_page.dart:'));
    await advance();
    final evidence = find.text('_stopStreaming()').hitTestable();
    expect(evidence, findsOneWidget);
    await tester.tap(find.text('Retry QueuedStack'));
    await advance(until: summary);
    expect(tester.getTopLeft(summary).dx, moreOrLessEquals(answerStart));
    expect(evidence, findsOneWidget, reason: 'Retry keeps the open source');
  });
}
