import 'package:coil/coil.dart';
import 'package:coil_example/src/pages/components/composer_demo.dart';
import 'package:coil_example/src/pages/components/composer_recipe.dart';
import 'package:coil_example/src/widgets/icons.dart';
import 'package:flutter/widgets.dart';
import 'package:turns/turns.dart';

const _modes = ['Edit', 'Plan'];

/// A snapshot, not a reference to the next message's editor.
@immutable
class ChatDraft {
  ChatDraft(
    this.text, {
    this.files = const [],
    String? model,
    String? mode,
    this.flightId,
  }) : model = model ?? models.first,
       mode = mode ?? _modes.first;

  final String text;
  final List<DemoFile> files;
  final String model;
  final String mode;
  final Object? flightId;

  CoilQueuedMessage get _queued => CoilQueuedMessage(
    id: this,
    attachments: [
      for (final file in files) demoThumbnail(file, dimension: 24),
    ],
    child: text.isEmpty ? null : Text(text),
  );

  /// History and queued sends don't have a departing editor. Live sends
  /// use the draft ID, never the ID of the transcript row.
  Widget bubble(
    BuildContext context, {
    String? time,
    List<CoilChatMessageAction> actions = const [],
    CoilChatMessageEntrance entrance = CoilChatMessageEntrance.animated,
  }) {
    final id = flightId;
    final message = CoilChatMessage(
      sender: CoilChatSender.user,
      entrance: id == null ? entrance : CoilChatMessageEntrance.none,
      time: time == null ? null : Text(time),
      timeLabel: time,
      actions: actions,
      attachments: [
        for (final file in files) demoThumbnail(file, dimension: 40),
      ],
      child: text.isEmpty
          ? null
          : id == null
          ? Text(text)
          : TurnFlight(
              id: id,
              motion: CoilTheme.motionOf(context).standard,
              child: Text(text),
            ),
    );
    return id == null ? message : TurnFlightCarrier(child: message);
  }
}

/// Each example owns its draft so editing a queued item can restore the
/// text, files and choices together.
class ChatDraftController extends ChangeNotifier {
  final text = TextEditingController();
  final focus = FocusNode();
  List<DemoFile> _files = const [];
  String model = models.first;
  String mode = _modes.first;
  Object _id = Object();

  List<DemoFile> get files => _files;
  bool get empty => text.text.isEmpty && files.isEmpty;
  bool get canSubmit => text.text.trim().isNotEmpty || files.isNotEmpty;

  void toggle(DemoFile file) {
    _files = files.contains(file)
        ? files.where((item) => item != file).toList()
        : [...files, file];
    notifyListeners();
  }

  void restore(ChatDraft draft) {
    _files = draft.files;
    model = draft.model;
    mode = draft.mode;
    text.value = TextEditingValue(
      text: draft.text,
      selection: TextSelection.collapsed(offset: draft.text.length),
    );
    notifyListeners();
  }

  void clear() {
    _files = const [];
    text.clear();
    notifyListeners();
  }

  // #docregion send
  ChatDraft take({required bool queue}) {
    final fly = !queue && text.text.trim().isNotEmpty;
    final draft = ChatDraft(
      text.text.trim(),
      files: files,
      mode: mode,
      model: model,
      flightId: fly ? _id : null,
    );
    if (fly) _id = Object();
    clear();
    focus.requestFocus();
    return draft;
  }
  // #enddocregion send

  @override
  void dispose() {
    focus.dispose();
    text.dispose();
    super.dispose();
  }
}

/// The host chooses when to run a queued draft. Editing puts the whole
/// draft back, without silently overwriting unsent text or attachments.
class ChatQueue extends StatefulWidget {
  const ChatQueue({
    required this.messages,
    required this.onChanged,
    required this.draft,
    super.key,
    this.child,
  });

  final List<ChatDraft> messages;
  final ValueChanged<List<ChatDraft>> onChanged;
  final ChatDraftController draft;
  final Widget? child;

  @override
  State<ChatQueue> createState() => _ChatQueueState();
}

class _ChatQueueState extends State<ChatQueue> {
  bool _blocked = false;

  void _edit(CoilQueuedMessage message) {
    if (!widget.draft.empty) {
      setState(() => _blocked = true);
      return;
    }
    widget.draft
      ..restore(message.id as ChatDraft)
      ..focus.requestFocus();
    widget.onChanged([
      for (final m in widget.messages)
        if (m != message.id) m,
    ]);
  }

  @override
  void didUpdateWidget(ChatQueue oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.messages != oldWidget.messages) _blocked = false;
  }

  @override
  Widget build(BuildContext context) {
    final stack = CoilQueuedStack(
      messages: [for (final draft in widget.messages) draft._queued],
      icon: const CatalogIcon(Glyph.cornerDownRight),
      editIcon: const CatalogIcon(Glyph.pencil),
      onChanged: (messages) => widget.onChanged([
        for (final m in messages) m.id as ChatDraft,
      ]),
      onEdit: _edit,
      child: widget.child,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.child == null) stack else Expanded(child: stack),
        if (_blocked)
          ListenableBuilder(
            listenable: Listenable.merge([widget.draft, widget.draft.text]),
            builder: (context, _) => widget.draft.empty
                ? const SizedBox.shrink()
                : Semantics(
                    liveRegion: true,
                    child: Text(
                      'Send or clear your draft before editing the queue.',
                      style: CoilTheme.textOf(context).muted.caption,
                    ),
                  ),
          ),
      ],
    );
  }
}

/// The catalog's Fold and Workbench recipes. The host owns delivery,
/// transcript and queue policy; neither layout is a Coil API.
class ChatComposer extends StatefulWidget {
  const ChatComposer({
    required this.draft,
    required this.onSend,
    super.key,
    this.onStop,
    this.onQueue,
    this.onResume,
    this.placeholder = 'Ask for a change…',
    this.workbench = false,
  });

  final ChatDraftController draft;
  final ValueChanged<ChatDraft> onSend;
  final ValueChanged<ChatDraft>? onQueue;
  final VoidCallback? onStop;
  final VoidCallback? onResume;
  final String placeholder;
  final bool workbench;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  ChatDraftController get _draft => widget.draft;

  void _submit() {
    if (!_draft.canSubmit) return;
    final queue = widget.onQueue;
    if (widget.onStop != null && queue == null) return;
    (queue ?? widget.onSend)(_draft.take(queue: queue != null));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _draft,
    builder: (context, _) {
      final geometry = ComposerShape(context, fold: !widget.workbench);
      return geometry.fold ? _fold(geometry) : _workbench(geometry);
    },
  );

  // #docregion fold
  Widget _fold(ComposerShape geometry) {
    final files = _tray(geometry);
    return _shell(
      geometry,
      header: widget.onResume == null ? null : _header(),
      editor: _editor(
        tray: files.isEmpty
            ? null
            : Wrap(spacing: 6, runSpacing: 6, children: files),
      ),
    );
  }
  // #enddocregion fold

  // #docregion workbench
  Widget _workbench(ComposerShape geometry) {
    final files = _tray(geometry);
    return _shell(
      geometry,
      header: _header(),
      shelf: files.isEmpty
          ? null
          : CoilScrollArea(
              axis: Axis.horizontal,
              keyboard: false,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(spacing: 6, children: files),
              ),
            ),
      editor: _editor(),
    );
  }
  // #enddocregion workbench

  Widget _editor({Widget? tray}) {
    final queueing = widget.onQueue != null;
    final label = queueing ? 'Queue' : 'Send';
    final icon = queueing
        ? const CatalogIcon(Glyph.cornerDownRight)
        : const CoilIcon(CoilIconRole.send);
    return TurnFlight(
      id: _draft._id,
      child: foldComposer(
        context,
        draft: _draft.text,
        focusNode: _draft.focus,
        alwaysOpen: widget.workbench,
        tray: tray,
        leading: _add(),
        placeholder: queueing ? 'Follow up…' : widget.placeholder,
        actions: ({required expanded}) => Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            if (widget.onStop != null)
              CoilButton.icon(
                size: CoilSize.compact,
                variant: CoilButtonVariant.ghost,
                onPressed: widget.onStop,
                semanticLabel: 'Stop',
                icon: const CoilIcon(CoilIconRole.stop),
              ),
            if (widget.onStop == null || queueing)
              Flexible(
                child: composerActions(
                  expanded: expanded,
                  model: _draft.model,
                  onModelChanged: (model) =>
                      setState(() => _draft.model = model),
                  label: label,
                  icon: icon,
                  draft: _draft.text,
                  hasFiles: _draft.files.isNotEmpty,
                  onPressed: _submit,
                ),
              ),
          ],
        ),
        onSubmit: _submit,
      ),
    );
  }

  Widget _header() {
    final text = CoilTheme.textOf(context);
    final paused = widget.onResume != null;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              paused ? 'Queue paused' : 'Website / main',
              style: text.muted.caption,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (paused)
            CoilButton(
              size: CoilSize.compact,
              variant: CoilButtonVariant.ghost,
              onPressed: widget.onResume,
              leading: const CatalogIcon(Glyph.play),
              child: const Text('Resume'),
            )
          else
            choiceMenu(
              _draft.mode,
              _modes,
              (mode) => setState(() => _draft.mode = mode),
            ),
        ],
      ),
    );
  }

  Widget _shell(
    ComposerShape geometry, {
    required Widget? header,
    required Widget editor,
    Widget? shelf,
  }) {
    final colors = CoilTheme.of(context).colors;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CoilPresentSlot(
          gap: 4,
          gapSide: CoilPresentSlotGap.after,
          child: header,
        ),
        CoilPresentSlot(
          gap: 8,
          gapSide: CoilPresentSlotGap.after,
          child: shelf == null
              ? null
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: shelf,
                ),
        ),
        editor,
      ],
    );
    // Keep the editor at the same element path across layout changes.
    return DecoratedBox(
      decoration: geometry.fold
          ? const BoxDecoration()
          : ShapeDecoration(
              color: colors.hover,
              shape: RoundedSuperellipseBorder(
                side: BorderSide(color: colors.border),
                borderRadius: BorderRadius.circular(
                  geometry.radii.concentric(geometry.editor, 4),
                ),
              ),
            ),
      child: Padding(
        padding: geometry.fold ? EdgeInsets.zero : const EdgeInsets.all(4),
        child: content,
      ),
    );
  }

  List<Widget> _tray(ComposerShape geometry) => [
    for (final file in _draft.files)
      _File(
        file,
        geometry: geometry,
        remove: () => _draft.toggle(file),
      ),
  ];

  Widget _add() => CoilDropdown(
    entries: [
      for (final file in demoFiles)
        CoilAction(
          leading: CatalogIcon(
            file.image == null ? Glyph.fileText : Glyph.image,
          ),
          label: Text(file.name),
          mark: CoilActionMark.check,
          selected: _draft.files.contains(file),
          onPressed: () => _draft.toggle(file),
        ),
    ],
    builder: (context, menu) => CoilButton.icon(
      size: CoilSize.compact,
      variant: CoilButtonVariant.ghost,
      style: const CoilButtonStyle(iconSize: 20),
      semanticLabel: 'Add context',
      icon: const CoilIcon(CoilIconRole.increment),
      onPressed: menu.open,
    ),
  );
}

class _File extends StatelessWidget {
  const _File(this.file, {required this.geometry, required this.remove});

  final DemoFile file;
  final ComposerShape geometry;
  final VoidCallback remove;

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    final image = file.image != null;
    final detailed = !geometry.fold;
    final radius = detailed
        ? geometry.radii.concentric(geometry.control, 4)
        : geometry.control;
    final inner = geometry.radii.container <= geometry.radii.item
        ? geometry.radii.item
        : CoilShape.nested(radius, 4);
    final thumbnail = CoilRadii(
      item: inner,
      container: radius,
      focusRing: inner + 2,
    );
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.hover,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          4,
          detailed ? 4 : 0,
          detailed ? 4 : 0,
          detailed ? 4 : 0,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (image)
              CoilTheme.override(
                transform: (theme) => theme.copyWith(
                  shape: CoilShape(pointer: thumbnail, touch: thumbnail),
                ),
                child: demoThumbnail(
                  file,
                  dimension: detailed ? geometry.target : geometry.target - 8,
                ),
              )
            else
              IconTheme(
                data: IconThemeData(
                  size: detailed ? 22 : 16,
                  color: colors.mutedForeground,
                ),
                child: const CatalogIcon(Glyph.fileText),
              ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(file.name, style: text.caption),
                if (detailed)
                  Text(
                    image
                        ? '256 × 256'
                        : file.name.split('.').last.toUpperCase(),
                    style: text.muted.micro,
                  ),
              ],
            ),
            CoilButton.icon(
              size: CoilSize.compact,
              variant: CoilButtonVariant.ghost,
              style: CoilButtonStyle(radius: geometry.control),
              icon: const CoilIcon(CoilIconRole.close),
              semanticLabel: 'Remove ${file.name}',
              onPressed: remove,
            ),
          ],
        ),
      ),
    );
  }
}
