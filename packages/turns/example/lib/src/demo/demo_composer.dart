import 'dart:math' as math;

import 'package:coil/coil.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:motor/motor.dart';
import 'package:turns/turns.dart';

final _borderTrack = Track<Color>(.colorRgb, debugLabel: 'DemoComposer.border');
final _fillTrack = Track<Color>(.colorRgb, debugLabel: 'DemoComposer.fill');

/// The message field: a pill of a field in a card that floats over the
/// chat, an attach button at its start and the send button at its end.
///
/// The draft flies out of it as [draftId] when sent.
class DemoComposer extends StatelessWidget {
  const DemoComposer({
    required this.controller,
    required this.focusNode,
    required this.placeholder,
    required this.onSend,
    this.draftId,
    this.streaming = false,
    this.onStop,
    this.attach = true,
    super.key,
  });

  /// Whether the field has an attach button before it.
  final bool attach;

  final TextEditingController controller;
  final FocusNode focusNode;
  final String placeholder;
  final ValueChanged<String> onSend;

  /// The id the draft flies as, if it flies.
  final Object? draftId;

  /// Whether a reply is streaming: the send button stops it instead.
  final bool streaming;
  final VoidCallback? onStop;

  /// Between the card's edge and the field's.
  static const _cardPadding = 4.0;

  /// Between the field's edge and its buttons.
  static const _inset = 4.0;

  void _send() {
    final text = controller.text.trim();
    if (streaming || text.isEmpty) return;
    onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    final colors = theme.colors;
    final metrics = CoilTheme.metricsOf(context, size: CoilSize.compact);
    final look = CoilInputStyle.fallback(
      theme,
      CoilTheme.metricsOf(context),
    ).merge(CoilTheme.styleOf<CoilInputStyle>(context));
    final style = look.textStyle ?? const TextStyle();
    final line = MediaQuery.textScalerOf(
      context,
    ).scale((style.fontSize ?? 15) * (style.height ?? 1.3));
    final box = math.max(metrics.controlHeight, line + 8);
    final cardRadius = _inset + box / 2 + _cardPadding;
    final pillRadius = CoilShape.nested(cardRadius, _cardPadding);

    Widget field = CoilTextFieldCore(
      controller: controller,
      focusNode: focusNode,
      placeholder: Text(
        placeholder,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      placeholderColor: look.placeholder,
      style: style,
      strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
      cursorColor: look.cursorColor,
      cursorWidth: look.cursorWidth ?? 2,
      selectionColor: look.selectionColor,
      keyboardAppearance: theme.brightness,
      textCapitalization: TextCapitalization.sentences,
      minLines: 1,
      maxLines: 6,
      shortcuts: {
        const SingleActivator(LogicalKeyboardKey.enter): VoidCallbackIntent(
          _send,
        ),
        const SingleActivator(LogicalKeyboardKey.numpadEnter):
            VoidCallbackIntent(_send),
      },
    );
    if (draftId case final id?) field = TurnFlight(id: id, child: field);

    return CoilSurface(
      offset: 1,
      shadowLevel: 3,
      color: Color.alphaBlend(colors.fill, colors.background),
      borderRadius: BorderRadius.circular(cardRadius),
      child: Padding(
        padding: const EdgeInsets.all(_cardPadding),
        child: _FieldChrome(
          focusNode: focusNode,
          radius: pillRadius,
          fill: colors.surface(5),
          child: Padding(
            padding: const EdgeInsets.all(_inset),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (attach)
                  _Slot(
                    box: box,
                    child: CoilButton.icon(
                      size: CoilSize.compact,
                      variant: CoilButtonVariant.secondary,
                      style: const CoilButtonStyle(radius: 999),
                      onPressed: () {},
                      semanticLabel: 'Attach',
                      icon: const Icon(LucideIcons.plus),
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      attach ? 8 : 12,
                      (box - line) / 2,
                      8,
                      (box - line) / 2,
                    ),
                    child: field,
                  ),
                ),
                _Slot(
                  box: box,
                  child: _SendButton(
                    controller: controller,
                    streaming: streaming,
                    onSend: _send,
                    onStop: onStop,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.controller,
    required this.streaming,
    required this.onSend,
    required this.onStop,
  });

  final TextEditingController controller;
  final bool streaming;
  final VoidCallback onSend;
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context) {
    final motion = CoilTheme.motionOf(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final empty = controller.text.trim().isEmpty;
        return CoilPlasticityScope(
          elevated: false,
          child: CoilButton.icon(
            size: CoilSize.compact,
            variant: CoilButtonVariant.brand,
            style: const CoilButtonStyle(radius: 999),
            onPressed: streaming ? onStop : (empty ? null : onSend),
            semanticLabel: streaming ? 'Stop' : 'Send',
            icon: CoilIconSwitcher(
              motion: motion.quick,
              exitMotion: motion.quickExit,
              child: streaming
                  ? const KeyedSubtree(key: ValueKey('stop'), child: _Stop())
                  : const KeyedSubtree(
                      key: ValueKey('send'),
                      child: Icon(LucideIcons.arrowUp),
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// A filled square: stop.
class _Stop extends StatelessWidget {
  const _Stop();

  @override
  Widget build(BuildContext context) {
    final icon = IconTheme.of(context);
    final side = (icon.size ?? 16) * 0.62;
    return SizedBox.square(
      dimension: icon.size ?? 16,
      child: Center(
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: icon.color,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(side * 0.22),
            ),
          ),
          child: SizedBox.square(dimension: side),
        ),
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({required this.box, required this.child});

  final double box;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: box,
    child: Center(child: child),
  );
}

/// The field's fill and edge, which light up on hover and focus.
class _FieldChrome extends StatefulWidget {
  const _FieldChrome({
    required this.focusNode,
    required this.radius,
    required this.fill,
    required this.child,
  });

  final FocusNode focusNode;
  final double radius;
  final Color fill;
  final Widget child;

  @override
  State<_FieldChrome> createState() => _FieldChromeState();
}

class _FieldChromeState extends State<_FieldChrome> {
  final _states = WidgetStatesController();

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    final colors = theme.colors;
    final look = CoilInputStyle.fallback(
      theme,
      CoilTheme.metricsOf(context),
    ).merge(CoilTheme.styleOf<CoilInputStyle>(context));
    final fade = CoilTheme.motionOf(context).fade;
    ShapeBorder shape(BorderSide side) => RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(widget.radius),
      side: side,
    );
    return CoilInteractionDetector(
      states: _states,
      focusNode: widget.focusNode,
      onTap: widget.focusNode.requestFocus,
      trackPress: false,
      excludeFromSemantics: true,
      child: ListenableBuilder(
        listenable: _states,
        builder: (context, child) {
          final states = _states.value;
          final focused = states.contains(WidgetState.focused);
          final hovered = states.contains(WidgetState.hovered);
          final border =
              look.border?.resolve({
                if (focused) WidgetState.focused,
                if (hovered) WidgetState.hovered,
              }) ??
              colors.border;
          final fill = hovered
              ? Color.alphaBlend(colors.hover, widget.fill)
              : widget.fill;
          return TrackBuilder(
            initialValues: [
              _borderTrack.value(border),
              _fillTrack.value(fill),
            ],
            animations: [
              _borderTrack([.to(border, motion: fade)]),
              _fillTrack([.to(fill, motion: fade)]),
            ],
            builder: (context, value, child) => DecoratedBox(
              decoration: CoilRelief.decorate(
                ShapeDecoration(
                  color: value(_fillTrack),
                  shape: shape(BorderSide.none),
                ),
                CoilTheme.reliefOf(
                  context,
                  CoilReliefRole.field,
                  hover: hovered ? 1 : 0,
                ),
              ),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: shape(BorderSide(color: value(_borderTrack))),
                ),
                position: DecorationPosition.foreground,
                child: child,
              ),
            ),
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}
