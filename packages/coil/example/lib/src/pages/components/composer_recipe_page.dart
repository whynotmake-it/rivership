import 'dart:async';

import 'package:coil/coil.dart';
import 'package:coil_example/src/pages/components/composer_demo.dart';
import 'package:coil_example/src/pages/components/composer_recipe.dart';
import 'package:coil_example/src/registry.dart';
import 'package:coil_example/src/widgets/catalog_asset.dart';
import 'package:coil_example/src/widgets/catalog_page.dart';
import 'package:coil_example/src/widgets/chat_composer.dart';
import 'package:coil_example/src/widgets/chat_widgets.dart';
import 'package:coil_example/src/widgets/reference.dart';
import 'package:flutter/widgets.dart';

const composerRecipeEntry = CatalogEntry(
  slug: 'composer-recipe',
  title: 'Composer recipe',
  group: CatalogGroup.shellAndComposites,
  summary: 'Build a composer that moves its buttons below a longer message.',
  page: ComposerRecipePage.new,
);

class ComposerRecipePage extends StatelessWidget {
  const ComposerRecipePage({super.key});

  @override
  Widget build(BuildContext context) => const CatalogPage(
    title: 'Composer recipe',
    summary:
        'Add a line or attach a file to open Fold. Workbench keeps the '
        'toolbar open for the same draft.',
    hero: ComposerStudy(),
    notes: [
      CatalogNote(
        'Keyboard',
        'Enter sends on desktop. Shift+Enter adds a line. During IME '
            'composition, Enter confirms the candidate instead of sending.',
      ),
      CatalogNote(
        'Touch',
        'Return adds a line. Use the send button to submit.',
      ),
      CatalogNote(
        'Queue',
        'This preview simulates replies. Send a follow-up while a reply is '
            'running to queue it. Stop pauses the queue.',
      ),
    ],
    children: [
      _RecipeSource(),
    ],
  );
}

/// One conversation is the playground. Layout changes keep its draft,
/// transcript, pending replies and queue.
class ComposerStudy extends StatefulWidget {
  const ComposerStudy({super.key});

  @override
  State<ComposerStudy> createState() => _ComposerStudyState();
}

class _ComposerStudyState extends State<ComposerStudy> {
  final _draft = ChatDraftController();
  final _scroll = ScrollController();
  final _history = conversation(photo: demoFiles.first.image);
  var _workbench = false;
  var _queue = <ChatDraft>[];
  Timer? _timer;
  String _reply = '';

  bool get _running => _timer != null;
  bool get _paused => !_running && _queue.isNotEmpty;

  @override
  void dispose() {
    _timer?.cancel();
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _start(ChatDraft draft) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    final response = draft.mode == 'Plan'
        ? 'I’d start with a wide crop, keep the sun clear of the headline, '
              'then check the title at phone width before changing the layout.'
        : draft.files.isNotEmpty
        ? 'I’ll use ${draft.files.first.name} as the reference. I’ll keep '
              'the sun on the right so the headline has room on the left.'
        : 'I’ll try a wider crop. On phones the title will sit below the '
              'photo so the landscape stays visible.';
    final words = response.split(' ');
    var cursor = 0;
    setState(() {
      _history.add(draft.bubble(context));
      _reply = '';
      _timer = Timer.periodic(const Duration(milliseconds: 360), (timer) {
        setState(() => _reply = words.take(++cursor).join(' '));
        if (cursor == words.length) _finish();
      });
    });
  }

  void _finish({bool stopped = false}) {
    _timer?.cancel();
    setState(() {
      _timer = null;
      if (_reply.isNotEmpty) {
        _history.add(
          CoilChatMessage(
            sender: CoilChatSender.assistant,
            entrance: CoilChatMessageEntrance.none,
            child: Text(_reply),
          ),
        );
      }
      if (stopped) {
        _history.add(
          Semantics(
            liveRegion: true,
            child: Text(
              'Stopped',
              style: CoilTheme.textOf(context).muted.caption,
            ),
          ),
        );
      }
    });
    if (!stopped && _queue.isNotEmpty) _resume();
  }

  void _resume() {
    final next = _queue.first;
    _queue = _queue.sublist(1);
    _start(next);
  }

  void _example() {
    final followUp = _running || _paused;
    _draft.restore(
      ChatDraft(
        followUp
            ? 'Try a wider crop.'
            : 'Title on the left. Match the brief’s typography.',
        files: followUp ? const [] : demoFiles.take(2).toList(),
        mode: _draft.mode,
        model: _draft.model,
      ),
    );
    _draft.focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: CoilTabs<bool>(
                  size: CoilSize.compact,
                  value: _workbench,
                  onChanged: (value) => setState(() => _workbench = value),
                  tabs: const [
                    CoilTab(value: false, label: Text('Fold')),
                    CoilTab(value: true, label: Text('Workbench')),
                  ],
                ),
              ),
            ),
            ListenableBuilder(
              listenable: Listenable.merge([_draft, _draft.text]),
              builder: (context, _) => CoilButton(
                size: CoilSize.compact,
                variant: CoilButtonVariant.ghost,
                onPressed: _draft.empty ? _example : _draft.clear,
                child: Text(_draft.empty ? 'Example' : 'Clear'),
              ),
            ),
          ],
        ),
        chatPanel(
          context: context,
          transcript: CoilScrollArea(
            controller: _scroll,
            keyboard: false,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 12),
              controller: _scroll,
              reverse: true,
              children: [
                if (_running && _reply.isNotEmpty)
                  CoilChatMessage(
                    sender: CoilChatSender.assistant,
                    entrance: CoilChatMessageEntrance.none,
                    child: CoilMarkdown(
                      _reply,
                      streaming: true,
                      trailing: const ChatStreamingCaret(),
                    ),
                  ),
                for (final message in _history.reversed)
                  Padding(
                    key: ObjectKey(message),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: message,
                  ),
              ],
            ),
          ),
          editor: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (_queue.isNotEmpty)
                ChatQueue(
                  draft: _draft,
                  messages: _queue,
                  onChanged: (queue) => setState(() => _queue = queue),
                ),
              ChatComposer(
                draft: _draft,
                workbench: _workbench,
                onSend: _start,
                onStop: _running ? () => _finish(stopped: true) : null,
                onQueue: _running || _paused
                    ? (draft) => setState(() => _queue = [..._queue, draft])
                    : null,
                onResume: _paused ? _resume : null,
              ),
            ],
          ),
        ),
        if (_running || _paused)
          Text(
            _paused
                ? 'Edit a queued message or resume to send it.'
                : 'Queue a follow-up. Stop keeps your draft and the queue.',
            style: text.muted.caption,
          ),
      ],
    );
  }
}

class _RecipeSource extends StatefulWidget {
  const _RecipeSource();

  @override
  State<_RecipeSource> createState() => _RecipeSourceState();
}

class _RecipeSourceState extends State<_RecipeSource> {
  var _full = false;
  var _implementation = false;
  late final _recipe = _loadSource(
    'lib/src/pages/components/composer_recipe.dart',
  );
  late final _catalog = _loadSource('lib/src/widgets/chat_composer.dart');

  Future<String> _loadSource(String file) async {
    final bundle = DefaultAssetBundle.of(context);
    final path = await CatalogAsset.resolvePath(bundle, file);
    return bundle.loadString(path);
  }

  String _layout(String code) => code
      .split('// #docregion layout')
      .last
      .split('// #enddocregion layout')
      .first
      .replaceAll('\n      ', '\n')
      .trim();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FutureBuilder<String>(
        future: _recipe,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('Could not load recipe.');
          if (!snapshot.hasData) return const SizedBox.shrink();
          final code = snapshot.requireData;
          return UsageSnippet(
            header: Align(
              alignment: AlignmentDirectional.centerStart,
              child: CoilTabs<bool>(
                size: CoilSize.compact,
                value: _full,
                onChanged: (value) => setState(() => _full = value),
                tabs: const [
                  CoilTab(value: false, label: Text('Layout')),
                  CoilTab(value: true, label: Text('main.dart')),
                ],
              ),
            ),
            description: _full
                ? 'Add coil. Paste this file into lib/main.dart to run Fold '
                      'with a sample attachment and local sends.'
                : 'CoilTextFieldCore supplies the field. The actions reveal '
                      'the Send label when it fits. Workbench sets alwaysOpen. '
                      'Copy main.dart to run Fold.',
            code: _full ? code : _layout(code),
            maxHeight: _full ? 360 : 320,
          );
        },
      ),
      const SizedBox(height: 12),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: CoilButton(
          size: CoilSize.compact,
          variant: CoilButtonVariant.ghost,
          onPressed: () => setState(() => _implementation = !_implementation),
          child: Text(
            _implementation
                ? 'Hide catalog implementation'
                : 'View catalog implementation',
          ),
        ),
      ),
      if (_implementation)
        FutureBuilder<String>(
          future: _catalog,
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Text('Could not load source.');
            if (!snapshot.hasData) return const SizedBox.shrink();
            return UsageSnippet(
              header: Text(
                'chat_composer.dart',
                style: CoilTheme.textOf(context).subtitle,
              ),
              description:
                  'The catalog adds the Workbench frame, file menu '
                  'and queue controls to foldComposer. This file depends on '
                  'the catalog and isn’t standalone.',
              code: snapshot.requireData,
              maxHeight: 320,
            );
          },
        ),
    ],
  );
}
