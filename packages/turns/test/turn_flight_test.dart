import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaptest/snaptest.dart';
import 'package:turns/turns.dart';

/// Every golden is a sheet of one flight, frame by frame, left to right and
/// top to bottom. Its first frame is the last one before the text leaves.
void main() {
  // Real glyphs, so the sheets read as text. Only this file's isolate loads
  // them: the other tests measure Ahem.
  setUpAll(loadFonts);

  group('TurnFlight golden sheets', () {
    testWidgets('a draft flies into its bubble and reflows', (tester) async {
      final chat = _Chat(draft: 'Words reflow into the bubble as they fly');
      await _recordFlight(
        tester,
        'send',
        chat: chat,
        build: (chat) => _ChatLayout(chat: chat),
        script: (frame) {
          if (frame == 0) chat.send();
        },
      );
    });

    testWidgets('without a carrier, only the words fly', (tester) async {
      final chat = _Chat(draft: 'The bubble waits for its words');
      await _recordFlight(
        tester,
        'no_carrier',
        chat: chat,
        build: (chat) => _ChatLayout(chat: chat, carries: false),
        script: (frame) {
          if (frame == 0) chat.send();
        },
      );
    });

    testWidgets('the bubble grows around its text and what sits below it', (
      tester,
    ) async {
      final chat = _Chat(draft: 'A timestamp rides along below');
      await _recordFlight(
        tester,
        'timestamp',
        chat: chat,
        build: (chat) => _ChatLayout(chat: chat, timestamp: true),
        script: (frame) {
          if (frame == 0) chat.send();
        },
      );
    });

    testWidgets('a long draft flies from where its editor scrolled', (
      tester,
    ) async {
      final chat = _Chat(
        draft:
            'Only the lines you can see in the field leave from it. '
            'The rest fade in where they land, in the bubble.',
      );
      await _recordFlight(
        tester,
        'scrolled_editor',
        chat: chat,
        build: (chat) => _ChatLayout(chat: chat, editorLines: 2, scrolls: true),
        before: () => chat.editorScroll.jumpTo(
          chat.editorScroll.position.maxScrollExtent,
        ),
        script: (frame) {
          if (frame == 0) chat.send();
        },
      );
    });

    testWidgets('markdown syntax fades while the words fly', (tester) async {
      final chat = _Chat(draft: '**Bold** words _lean_');
      await _recordFlight(
        tester,
        'markdown',
        chat: chat,
        build: (chat) => _ChatLayout(
          chat: chat,
          text: (message) => const Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Bold',
                  style: TextStyle(backgroundColor: Color(0xFFFFD54F)),
                ),
                TextSpan(text: ' words '),
                TextSpan(
                  text: 'lean',
                  style: TextStyle(
                    backgroundColor: Color(0xFF80DEEA),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            style: _bubbleText,
          ),
        ),
        script: (frame) {
          if (frame == 0) chat.send();
        },
      );
    });

    testWidgets('one draft lands in several paragraphs', (tester) async {
      final chat = _Chat(draft: 'First paragraph\n\nSecond one');
      await _recordFlight(
        tester,
        'paragraphs',
        chat: chat,
        build: (chat) => _ChatLayout(
          chat: chat,
          text: (message) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final paragraph in message.text.split('\n\n'))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(paragraph, style: _bubbleText),
                ),
            ],
          ),
        ),
        script: (frame) {
          if (frame == 0) chat.send();
        },
      );
    });

    testWidgets('text follows its bubble while the list scrolls', (
      tester,
    ) async {
      final chat = _Chat(draft: 'Scrolled along', history: 8);
      await _recordFlight(
        tester,
        'scroll_during_flight',
        chat: chat,
        build: (chat) => _ChatLayout(chat: chat, scrolls: true),
        script: (frame) {
          if (frame == 0) chat.send();
          // The reader scrolls back through the history mid-flight, taking
          // the bubble down and under the composer.
          if (frame >= 4 && frame < 24) {
            chat.list.jumpTo(chat.list.offset + 6);
          }
        },
      );
    });

    testWidgets('text follows its bubble as the layout moves it', (
      tester,
    ) async {
      final chat = _Chat(draft: 'Pushed down');
      await _recordFlight(
        tester,
        'layout_moves',
        chat: chat,
        build: (chat) => _ChatLayout(chat: chat),
        script: (frame) {
          if (frame == 0) chat.send();
          if (frame >= 3 && frame < 15) chat.update(() => chat.header += 5);
        },
      );
    });

    testWidgets('text lands at the scale its bubble is painted at', (
      tester,
    ) async {
      final chat = _Chat(draft: 'Scaled down landing');
      await _recordFlight(
        tester,
        'scaled_target',
        chat: chat,
        build: (chat) => _ChatLayout(chat: chat, bubbleScale: 0.6),
        script: (frame) {
          if (frame == 0) chat.send();
        },
      );
    });

    testWidgets('a bubble that leaves the tree flies to its new place', (
      tester,
    ) async {
      final chat = _Chat(draft: '', sentLeft: ['Moves across']);
      await _recordFlight(
        tester,
        'unmounted_source',
        chat: chat,
        build: (chat) => _ChatLayout(chat: chat, composer: false),
        script: (frame) {
          if (frame == 0) chat.moveAcross();
        },
      );
    });

    testWidgets('text redirects when its bubble moves mid-flight', (
      tester,
    ) async {
      final chat = _Chat(draft: 'Changed my mind');
      await _recordFlight(
        tester,
        'redirected',
        chat: chat,
        build: (chat) => _ChatLayout(chat: chat),
        script: (frame) {
          if (frame == 0) chat.send();
          if (frame == 8) chat.moveBack();
        },
      );
    });

    testWidgets('text fades where it was when its bubble leaves mid-flight', (
      tester,
    ) async {
      final chat = _Chat(draft: 'Deleted mid-flight');
      await _recordFlight(
        tester,
        'target_unmounted',
        chat: chat,
        build: (chat) => _ChatLayout(chat: chat),
        script: (frame) {
          if (frame == 0) chat.send();
          if (frame == 8) chat.update(chat.sent.clear);
        },
      );
    });

    testWidgets('text fades in place when nothing takes its id', (
      tester,
    ) async {
      final chat = _Chat(draft: 'Nowhere to go');
      await _recordFlight(
        tester,
        'no_target',
        chat: chat,
        build: (chat) => _ChatLayout(chat: chat),
        script: (frame) {
          if (frame == 0) chat.discard();
        },
      );
    });
  });

  group('TurnFlight', () {
    testWidgets('the bubble animates in as the text lands in it', (
      tester,
    ) async {
      final chat = _Chat(draft: 'Hello there');
      final progress = <(double, AnimationStatus)>[];
      Animation<double>? carried;
      await tester.pumpWidget(
        _wrap(
          ListenableBuilder(
            listenable: chat,
            builder: (context, _) => _ChatLayout(
              chat: chat,
              onProgress: (p) => progress.add((p.value, (carried = p).status)),
            ),
          ),
        ),
      );

      chat.send();
      await tester.pumpAndSettle();

      // It starts where the text left, passes through, and rests once the
      // text landed.
      final landing = [
        for (final (value, status) in progress)
          if (status == AnimationStatus.forward) value,
      ];
      expect(landing.first, 0);
      expect(landing, contains(inExclusiveRange(0.2, 0.8)));
      // Rebuilds stop with the value; the status completes once the bubble
      // has its size too.
      expect(
        (carried!.value, carried!.status),
        (1.0, AnimationStatus.completed),
      );
      expect(find.text('Hello there'), findsOneWidget);

      // The composer isn't carried by anything.
      final editor = tester.element(find.byType(EditableText));
      expect(TurnFlightCarrier.maybeOf(editor), isNull);
      expect(() => TurnFlightCarrier.of(editor), throwsFlutterError);
    });

    testWidgets('nothing flies with reduced motion', (tester) async {
      final chat = _Chat(draft: 'Hello there');
      final progress = <(double, AnimationStatus)>[];
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _wrap(
            ListenableBuilder(
              listenable: chat,
              builder: (context, _) => _ChatLayout(
                chat: chat,
                onProgress: (p) => progress.add((p.value, p.status)),
              ),
            ),
          ),
        ),
      );

      chat.send();
      await tester.pump();
      expect(progress, everyElement((1.0, AnimationStatus.completed)));
      expect(find.text('Hello there'), findsOneWidget);
      // No flight is left to settle.
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('edited text flies back into the bubble that shares its id', (
      tester,
    ) async {
      final chat = _Chat(draft: 'First try');
      final progress = <(double, AnimationStatus)>[];
      Animation<double>? carried;
      await tester.pumpWidget(
        _wrap(
          ListenableBuilder(
            listenable: chat,
            builder: (context, _) => _ChatLayout(
              chat: chat,
              onProgress: (p) => progress.add((p.value, (carried = p).status)),
            ),
          ),
        ),
      );
      chat.send();
      await tester.pumpAndSettle();

      // Editing gives the composer the message's id: both hold it, and
      // nothing flies until the edit is saved.
      var seen = progress.length;
      chat.edit();
      await tester.pumpAndSettle();
      expect(
        progress.skip(seen),
        everyElement((1.0, AnimationStatus.completed)),
      );

      chat.editor.text = 'Second try';
      await tester.pump();
      seen = progress.length;
      chat.saveEdit();
      await tester.pumpAndSettle();
      expect(
        progress.skip(seen).map((p) => p.$2),
        contains(AnimationStatus.forward),
      );
      // Rebuilds stop with the value; the status completes once the bubble
      // has its size too.
      expect(
        (carried!.value, carried!.status),
        (1.0, AnimationStatus.completed),
      );
      expect(find.text('Second try'), findsOneWidget);
    });
  });
}

const _frame = Size(300, 240);
const _interval = Duration(microseconds: 16667);
// Glyphs rasterize differently on macOS and Linux, so the sheets paint each
// run of text as a solid block instead: invisible glyphs on a background.
const _composerText = TextStyle(
  fontFamily: 'FlutterTest',
  fontSize: 13,
  color: Color(0x00000000),
  backgroundColor: Color(0xFF263238),
);
const _bubbleText = TextStyle(
  fontFamily: 'FlutterTest',
  fontSize: 17,
  color: Color(0x00000000),
  backgroundColor: Color(0xFFFFFFFF),
);

/// Records a flight into a golden sheet: one frame before [script] first
/// runs, then [frames] frames, calling [script] before each.
Future<void> _recordFlight(
  WidgetTester tester,
  String name, {
  required _Chat chat,
  required Widget Function(_Chat chat) build,
  required void Function(int frame) script,
  void Function()? before,
  int frames = 39,
}) async {
  final sheet = AnimationSheetBuilder(frameSize: _frame);
  addTearDown(sheet.dispose);
  final app = sheet.record(
    _wrap(
      ListenableBuilder(
        listenable: chat,
        builder: (context, _) => build(chat),
      ),
    ),
  );
  await tester.pumpWidget(app);
  before?.call();
  await tester.pump(_interval);
  for (var frame = 0; frame < frames; frame++) {
    script(frame);
    await tester.pump(_interval);
  }
  await expectLater(
    sheet.collate(5),
    matchesGoldenFile('goldens/turn_flight_$name.png'),
  );
}

Widget _wrap(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Overlay(
    initialEntries: [
      OverlayEntry(
        builder: (context) => ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: child,
        ),
      ),
    ],
  ),
);

@immutable
class _Message {
  const _Message(this.id, this.text);

  final Object id;
  final String text;
}

/// A chat: a composer whose draft id becomes the id of what it sends.
class _Chat extends ChangeNotifier {
  _Chat({
    required String draft,
    int history = 0,
    List<String> sentLeft = const [],
  }) : editor = TextEditingController(text: draft),
       history = [
         for (var i = 0; i < history; i++) _Message('old-$i', 'Earlier $i'),
       ],
       left = [
         for (final (i, text) in sentLeft.indexed) _Message('left-$i', text),
       ];

  static const composerKey = Key('composer');

  final TextEditingController editor;
  final editorScroll = ScrollController();
  final list = ScrollController();
  final focus = FocusNode();
  final List<_Message> history;
  final sent = <_Message>[];
  final List<_Message> left;
  int draftId = 0;
  double header = 0;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  void send() => update(() {
    sent.add(_Message(draftId, editor.text));
    draftId++;
    editor.clear();
  });

  void discard() => update(() {
    draftId++;
    editor.clear();
  });

  void moveAcross() => update(() {
    sent.addAll(left);
    left.clear();
  });

  void moveBack() => update(() {
    left.addAll(sent);
    sent.clear();
  });

  void edit() => update(() {
    final message = sent.last;
    draftId = message.id as int;
    editor.text = message.text;
  });

  void saveEdit() => update(() {
    sent.last = _Message(sent.last.id, editor.text);
    draftId = sent.length + 100;
    editor.clear();
  });
}

class _ChatLayout extends StatelessWidget {
  const _ChatLayout({
    required this.chat,
    this.text,
    this.editorLines,
    this.scrolls = false,
    this.composer = true,
    this.bubbleScale = 1,
    this.carries = true,
    this.timestamp = false,
    this.onProgress,
  });

  final _Chat chat;
  final Widget Function(_Message message)? text;
  final int? editorLines;
  final bool scrolls;
  final bool composer;
  final double bubbleScale;

  /// Whether the bubbles fly with their text.
  final bool carries;

  /// Whether a time sits below the text in the bubble.
  final bool timestamp;
  final ValueChanged<Animation<double>>? onProgress;

  @override
  Widget build(BuildContext context) {
    final bubbles = [
      for (final message in chat.history) _bubble(message, mine: false),
      for (final message in chat.sent) _bubble(message, mine: true),
    ];
    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 110,
                child: Column(
                  children: [
                    for (final message in chat.left)
                      _bubble(message, mine: false),
                  ],
                ),
              ),
              Expanded(
                child: scrolls
                    ? ListView(
                        controller: chat.list,
                        reverse: true,
                        padding: const EdgeInsets.all(8),
                        children: bubbles.reversed.toList(),
                      )
                    : Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          children: [
                            SizedBox(height: chat.header),
                            ...bubbles,
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
        if (composer)
          Container(
            key: _Chat.composerKey,
            margin: const EdgeInsets.all(8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFB0BEC5)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: TurnFlight(
              id: chat.draftId,
              child: EditableText(
                controller: chat.editor,
                focusNode: chat.focus,
                scrollController: chat.editorScroll,
                style: _composerText,
                cursorColor: const Color(0xFF000000),
                backgroundCursorColor: const Color(0xFF000000),
                maxLines: editorLines,
                minLines: editorLines == null ? null : 1,
              ),
            ),
          ),
      ],
    );
  }

  Widget _bubble(_Message message, {required bool mine}) {
    final flight = TurnFlight(
      id: message.id,
      child:
          this.text?.call(message) ??
          Text(
            message.text,
            style: mine ? _bubbleText : _bubbleText.copyWith(fontSize: 12),
          ),
    );
    final text = timestamp
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              flight,
              Text(
                '12:04',
                style: _bubbleText.copyWith(
                  fontSize: 10,
                  backgroundColor: const Color(0xB3FFFFFF),
                ),
              ),
            ],
          )
        : flight;
    final Widget bubble;
    if (!carries) {
      bubble = _Bubble(mine: mine, child: text);
    } else if (mine) {
      // Through the builder, with a listener that rebuilds.
      bubble = TurnFlightCarrier.builder(
        builder: (context, progress, child) => AnimatedBuilder(
          animation: progress,
          builder: (context, child) {
            onProgress?.call(progress);
            return _Bubble(
              mine: mine,
              opacity: progress.value.clamp(0.0, 1.0),
              child: child!,
            );
          },
          child: child,
        ),
        child: text,
      );
    } else {
      // Through TurnFlightCarrier.of, deep inside.
      bubble = TurnFlightCarrier(
        child: _Bubble(mine: mine, fades: true, child: text),
      );
    }
    return Padding(
      // Keyed by id, as a TurnFlight that took over its neighbor's id would
      // fly.
      key: ValueKey(message.id),
      padding: const EdgeInsets.only(bottom: 6),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 150),
          child: bubbleScale == 1
              ? bubble
              : Transform.scale(
                  scale: bubbleScale,
                  alignment: Alignment.topRight,
                  child: bubble,
                ),
        ),
      ),
    );
  }
}

/// A bubble whose decoration fades in with the text that lands in it, while
/// the text itself shows as the flight shows it.
class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.mine,
    required this.child,
    this.fades = false,
    this.opacity = 1,
  });

  final bool mine;
  final bool fades;
  final double opacity;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    Widget bubble(double opacity) {
      final color = mine ? const Color(0xFF1E88E5) : const Color(0xFF78909C);
      return DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(alpha: opacity),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: child,
        ),
      );
    }

    if (!fades) return bubble(opacity);
    final progress = TurnFlightCarrier.of(context);
    return AnimatedBuilder(
      animation: progress,
      builder: (context, _) => bubble(progress.value.clamp(0.0, 1.0)),
    );
  }
}
