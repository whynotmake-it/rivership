import 'package:coil/coil.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The two chat demos keep a draft editable while a reply is streaming.
class PromptField extends StatelessWidget {
  const PromptField({
    required this.controller,
    required this.placeholder,
    required this.onSend,
    this.focusNode,
    this.onStop,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String placeholder;
  final ValueChanged<String> onSend;
  final VoidCallback? onStop;

  void _send() {
    final text = controller.text.trim();
    if (text.isEmpty || onStop != null) return;
    onSend(text);
    controller.clear();
  }

  @override
  Widget build(BuildContext context) => CoilInput.multiline(
    controller: controller,
    focusNode: focusNode,
    placeholder: Text(placeholder),
    semanticLabel: placeholder,
    minLines: 1,
    maxLines: 8,
    shortcuts: {
      if (CoilTheme.tierOf(context) == CoilTier.pointer)
        for (final key in [
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.numpadEnter,
        ])
          SingleActivator(key, includeRepeats: false): VoidCallbackIntent(
            _send,
          ),
    },
    trailing: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => CoilButton.icon(
        key: ValueKey(onStop == null ? 'send' : 'stop'),
        semanticLabel: onStop == null ? 'Send' : 'Stop',
        icon: CoilIcon(onStop == null ? CoilIconRole.send : CoilIconRole.stop),
        onPressed: onStop ?? (controller.text.trim().isEmpty ? null : _send),
      ),
    ),
  );
}
