import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

Widget foldComposer(
  BuildContext context, {
  required TextEditingController draft,
  required Widget leading,
  required Widget Function({required bool expanded}) actions,
  required VoidCallback onSubmit,
  FocusNode? focusNode,
  Widget? tray,
  bool alwaysOpen = false,
  String placeholder = 'Ask for a change…',
}) {
  final style = CoilTheme.textOf(context).subtitle;
  final shape = ComposerShape(context, fold: !alwaysOpen);
  final radius = BorderRadius.circular(shape.editor);
  final scaled = style.copyWith(
    fontSize: MediaQuery.textScalerOf(context).scale(style.fontSize!),
  );
  // Leave room for Flutter to round the line box up to a whole pixel.
  final lineHeight = scaled.lineHeight.ceilToDouble();
  final inset = math.max<double>(0, (shape.target - lineHeight) / 2);

  Widget row(Widget field) =>
      // #docregion layout
      CoilFoldingRow(
        spacing: 4,
        expandedPadding: const EdgeInsets.symmetric(horizontal: 8),
        forceExpanded: alwaysOpen || tray != null,
        leading: leading,
        trailing: actions(expanded: false),
        expandedTrailing: actions(expanded: true),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: inset),
          child: CoilScrollEdgeFade(extent: lineHeight, child: field),
        ),
      );
  // #enddocregion layout

  return CoilTextFieldCore(
    controller: draft,
    focusNode: focusNode,
    style: style,
    strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
    cursorColor: CoilTheme.of(context).colors.mark,
    placeholder: Text(placeholder, maxLines: 1),
    minLines: 1,
    maxLines: 6,
    shortcuts: {
      if (CoilTheme.tierOf(context) == CoilTier.pointer)
        for (final key in [
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.numpadEnter,
        ])
          SingleActivator(key): VoidCallbackIntent(onSubmit),
    },
    decorationBuilder: (context, field) => CoilSurface(
      offset: 2,
      shadowLevel: 2,
      borderRadius: radius,
      child: ClipRSuperellipse(
        borderRadius: radius,
        child: Padding(
          padding: EdgeInsets.all(shape.padding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CoilPresentSlot(
                gap: 4,
                gapSide: CoilPresentSlotGap.after,
                child: tray,
              ),
              CoilTheme.override(
                transform: (theme) => theme.withComponentStyle(
                  CoilButtonStyle(radius: shape.control),
                ),
                child: row(Semantics(label: 'Message', child: field)),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Keep the same visible inset on touch, where the hit target already
/// extends past the button face.
@immutable
class ComposerShape {
  ComposerShape(BuildContext context, {required this.fold})
    : metrics = CoilTheme.metricsOf(context, size: CoilSize.compact),
      radii = CoilTheme.radiiOf(context);

  final bool fold;
  final CoilMetrics metrics;
  final CoilRadii radii;

  double get target => math.max(metrics.controlHeight, metrics.minHitTarget);
  double get hitPadding => (target - metrics.controlHeight) / 2;
  double get padding => math.max(0, 8 - hitPadding);
  double get control => fold && radii.container > radii.item
      ? metrics.controlHeight / 2
      : math.min(radii.item, metrics.controlHeight / 2);
  double get editor => radii.concentric(control, 8);
}

const models = ['Sonnet 4.6', 'Opus 4.6'];

// Scale the toolbar breakpoints with the text.
double _em(BuildContext context) {
  final body = CoilTheme.textOf(context).body;
  return MediaQuery.textScalerOf(context).scale(body.fontSize!);
}

Widget composerActions({
  required bool expanded,
  required String model,
  required ValueChanged<String> onModelChanged,
  required String label,
  required Widget icon,
  required TextEditingController draft,
  required bool hasFiles,
  required VoidCallback onPressed,
}) => LayoutBuilder(
  builder: (context, room) {
    Widget button(VoidCallback? submit) =>
        expanded && room.maxWidth >= 16 * _em(context)
        ? CoilButton(
            size: CoilSize.compact,
            trailing: icon,
            onPressed: submit,
            child: Text(label),
          )
        : CoilButton.icon(
            size: CoilSize.compact,
            icon: icon,
            semanticLabel: label,
            onPressed: submit,
          );
    // Typing and selection changes only switch the enabled state. Keep
    // both configurations outside the listener, not two mounted buttons.
    final enabled = button(onPressed);
    final disabled = button(null);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Flexible(
          child: choiceMenu(model, models, onModelChanged, inline: !expanded),
        ),
        ListenableBuilder(
          listenable: draft,
          builder: (_, _) =>
              hasFiles || draft.text.trim().isNotEmpty ? enabled : disabled,
        ),
      ],
    );
  },
);

Widget choiceMenu(
  String value,
  List<String> options,
  ValueChanged<String> select, {
  bool inline = false,
}) => CoilDropdown(
  entries: [
    for (final option in options)
      CoilAction(
        label: Text(option),
        mark: CoilActionMark.radio,
        selected: option == value,
        onPressed: () => select(option),
      ),
  ],
  builder: (context, menu) => LayoutBuilder(
    builder: (context, constraints) {
      const arrow = CoilIcon(CoilIconRole.chevronDown);
      // When the draft shares this row, leave it room to type.
      if (constraints.maxWidth < (inline ? 14 : 9) * _em(context)) {
        return CoilButton.icon(
          size: CoilSize.compact,
          variant: CoilButtonVariant.ghost,
          icon: arrow,
          semanticLabel: 'Model: $value',
          onPressed: menu.open,
        );
      }
      return CoilButton(
        size: CoilSize.compact,
        variant: CoilButtonVariant.ghost,
        trailing: arrow,
        onPressed: menu.open,
        child: Text(value),
      );
    },
  ),
);

List<Widget> conversation({ImageProvider? photo}) => [
  CoilChatMessage(
    sender: CoilChatSender.user,
    entrance: CoilChatMessageEntrance.none,
    attachments: [CoilFileThumbnail(name: 'dunes.jpg', image: photo)],
    child: const Text('Can we use this cover?'),
  ),
  const CoilChatMessage(
    sender: CoilChatSender.assistant,
    entrance: CoilChatMessageEntrance.none,
    child: Text('Yes. Title on the left or right?'),
  ),
];

/// Let the transcript yield space to the editor, not push it down.
Widget chatPanel({
  required BuildContext context,
  required Widget transcript,
  required Widget editor,
}) {
  final height = CoilTheme.tierOf(context) == CoilTier.touch ? 244.0 : 208.0;
  return SizedBox(
    height: height,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: transcript),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: height),
          child: SingleChildScrollView(
            primary: false,
            reverse: true,
            child: editor,
          ),
        ),
      ],
    ),
  );
}

class ComposerRecipe extends StatefulWidget {
  const ComposerRecipe({super.key});

  @override
  State<ComposerRecipe> createState() => ComposerRecipeState();
}

class ComposerRecipeState extends State<ComposerRecipe> {
  final draft = TextEditingController();
  final messages = conversation();
  String model = models.first;
  bool attached = false;

  void send() {
    final text = draft.text.trim();
    if (!attached && text.isEmpty) return;
    setState(() {
      messages.add(
        CoilChatMessage(
          sender: CoilChatSender.user,
          attachments: [
            if (attached) const CoilFileThumbnail(name: 'brief.pdf'),
          ],
          child: text.isEmpty ? null : Text(text),
        ),
      );
      attached = false;
      draft.clear();
    });
  }

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => chatPanel(
    context: context,
    transcript: ListView(
      reverse: true,
      primary: false,
      padding: const EdgeInsets.only(bottom: 12),
      children: [
        for (final message in messages.reversed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: message,
          ),
      ],
    ),
    editor: foldComposer(
      context,
      draft: draft,
      onSubmit: send,
      leading: CoilButton.icon(
        size: CoilSize.compact,
        variant: CoilButtonVariant.ghost,
        style: const CoilButtonStyle(iconSize: 20),
        icon: const CoilIcon(CoilIconRole.increment),
        semanticLabel: 'Attach brief.pdf',
        onPressed: () => setState(() => attached = !attached),
      ),
      tray: attached
          ? Align(
              alignment: AlignmentDirectional.centerStart,
              child: CoilFileThumbnail(
                name: 'brief.pdf',
                onRemove: () => setState(() => attached = false),
                removeLabel: 'Remove brief.pdf',
              ),
            )
          : null,
      actions: ({required expanded}) => composerActions(
        expanded: expanded,
        model: model,
        onModelChanged: (value) => setState(() => model = value),
        label: 'Send',
        icon: const CoilIcon(CoilIconRole.send),
        draft: draft,
        hasFiles: attached,
        onPressed: send,
      ),
    ),
  );
}

void main() => runApp(
  WidgetsApp(
    color: CoilColors.light.brand,
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (context, _, _) => ColoredBox(
        color: CoilTheme.of(context).colors.background,
        child: SafeArea(
          child: Padding(
            padding: MediaQuery.viewInsetsOf(context),
            child: const SingleChildScrollView(
              reverse: true,
              padding: EdgeInsets.all(16),
              child: ComposerRecipe(),
            ),
          ),
        ),
      ),
    ),
  ),
);
