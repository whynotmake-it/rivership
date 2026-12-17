// MotorInspectionScope is @experimental; the motor example uses it too.
// ignore_for_file: experimental_member_use
import 'dart:async';
import 'dart:ui' as ui;

import 'package:coil/foundation.dart';
import 'package:coil/primitives.dart';
import 'package:coil/src/components/select/option_list.dart';
import 'package:coil/src/components/select/picked_label.dart';
import 'package:coil/src/components/select/select_style.dart';
import 'package:coil/src/components/select/select_trigger.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/inspection.dart';
import 'package:motor_widgets/motor_widgets.dart';

/// Single-choice selector with adaptive popover and sheet presentations.
///
/// One API, two presentations, chosen when the list opens by
/// [CoilAdaptivePopup.presentationOf]:
///
/// * a popover anchored under the trigger, with the fluid highlight, arrow
///   keys, Home/End, typeahead, Enter/Space to pick, Escape, Tab, Shift+Tab
///   or an outside click to dismiss, and focus handed back to the trigger;
/// * a sheet with touch-sized rows, dismissed by dragging down or tapping the
///   scrim.
///
/// On a phone the hybrid rule keeps a short list (at most
/// [CoilAdaptivePopup.shortMenuMaxItems] options) anchored and sends longer
/// ones to a sheet. Pass [presentation] to pin it.
///
/// No icons are bundled: [icon], [indicator], [checkmark] and
/// [CoilOption.icon] take any widget and are styled through [IconTheme].
/// The chevron and check default to the theme's [CoilIcons.chevronDown]
/// and [CoilIcons.check], else Coil's drawn ones.
class CoilSelect<T> extends StatelessWidget {
  /// Creates a single-choice select.
  const CoilSelect({
    required this.options,
    required this.value,
    required this.onChanged,
    super.key,
    this.semanticLabel,
    this.invalid = false,
    this.placeholder = const Text('Select…'),
    this.icon,
    this.indicator,
    this.checkmark,
    this.sheetTitle,
    this.presentation,
    this.size,
    this.focusNode,
    this.autofocus = false,
    this.motion,
    this.style,
    this.controller,
  });

  /// The choices.
  final List<CoilOption<T>> options;

  /// The picked value, or null for none.
  final T? value;

  /// Called with the picked value.
  ///
  /// When null, disables the select.
  final ValueChanged<T>? onChanged;

  /// Names the trigger for screen readers when there's no field label.
  /// The picked option is still announced separately.
  final String? semanticLabel;

  /// Marks the trigger invalid. A surrounding field's error also sets this.
  final bool invalid;

  /// Shown, muted, in the trigger when nothing is picked.
  ///
  /// Usually a [Text].
  final Widget placeholder;

  /// A leading glyph in the trigger.
  final Widget? icon;

  /// Replaces the trigger's chevron ([CoilIcons.chevronDown]).
  final Widget? indicator;

  /// Replaces the check in the rows ([CoilIcons.check]).
  ///
  /// Appears in a [CoilIconPresence].
  final Widget? checkmark;

  /// A heading for the sheet presentation.
  final Widget? sheetTitle;

  /// Pins the presentation.
  ///
  /// When null, decides per open.
  final CoilPresentation? presentation;

  /// Pins the trigger's size step.
  ///
  /// When null, follows [CoilAdaptiveScope].
  final CoilSize? size;

  /// The trigger's focus node.
  final FocusNode? focusNode;

  /// Whether the trigger takes focus when first built.
  final bool autofocus;

  /// Motion tokens for this select (trigger, list, popover or sheet).
  final CoilMotion? motion;

  /// Overrides for this select's look, on top of the theme's
  /// [CoilSelectStyle] and the defaults.
  final CoilSelectStyle? style;

  /// Opens and closes the list from code.
  ///
  /// [CoilPopupController.open] resolves with why the list closed.
  final CoilPopupController? controller;

  @override
  Widget build(BuildContext context) => _SelectCore<T>(
    options: options,
    semanticLabel: semanticLabel,
    invalid: invalid,
    picked: {?value},
    multiple: false,
    onPick: switch (onChanged) {
      final onChanged? => (value, _) => onChanged(value),
      null => null,
    },
    placeholder: placeholder,
    icon: icon,
    indicator: indicator,
    checkmark: checkmark,
    sheetTitle: sheetTitle,
    presentation: presentation,
    size: size,
    focusNode: focusNode,
    autofocus: autofocus,
    motion: motion,
    style: style,
    controller: controller,
  );
}

/// Multi-choice selector with adaptive popover and sheet presentations.
///
/// Rows toggle and the list stays open; adjacent picked rows merge into one
/// rounded block. On a phone, a multi-select always opens as a sheet (the
/// hybrid rule). Otherwise the same as [CoilSelect].
class CoilMultiSelect<T> extends StatelessWidget {
  /// Creates a multi-select.
  const CoilMultiSelect({
    required this.options,
    required this.values,
    required this.onChanged,
    super.key,
    this.semanticLabel,
    this.invalid = false,
    this.placeholder = const Text('Select…'),
    this.icon,
    this.indicator,
    this.checkmark,
    this.sheetTitle,
    this.presentation,
    this.size,
    this.focusNode,
    this.autofocus = false,
    this.motion,
    this.style,
    this.controller,
  });

  /// The choices.
  final List<CoilOption<T>> options;

  /// The picked values.
  final Set<T> values;

  /// Called with the new set after each toggle.
  ///
  /// When null, disables the select.
  final ValueChanged<Set<T>>? onChanged;

  /// Names the trigger for screen readers when there's no field label.
  /// The picked options are still announced separately.
  final String? semanticLabel;

  /// Marks the trigger invalid. A surrounding field's error also sets this.
  final bool invalid;

  /// Shown, muted, in the trigger when nothing is picked.
  ///
  /// Usually a [Text].
  final Widget placeholder;

  /// A leading glyph in the trigger.
  final Widget? icon;

  /// Replaces the trigger's chevron ([CoilIcons.chevronDown]).
  final Widget? indicator;

  /// Replaces the check in the rows ([CoilIcons.check]).
  ///
  /// Appears in a [CoilIconPresence].
  final Widget? checkmark;

  /// A heading for the sheet presentation.
  final Widget? sheetTitle;

  /// Pins the presentation.
  ///
  /// When null, decides per open.
  final CoilPresentation? presentation;

  /// Pins the trigger's size step.
  ///
  /// When null, follows [CoilAdaptiveScope].
  final CoilSize? size;

  /// The trigger's focus node.
  final FocusNode? focusNode;

  /// Whether the trigger takes focus when first built.
  final bool autofocus;

  /// Motion tokens for this select.
  final CoilMotion? motion;

  /// Overrides for this select's look, on top of the theme's
  /// [CoilSelectStyle] and the defaults.
  final CoilSelectStyle? style;

  /// Opens and closes the list from code.
  ///
  /// [CoilPopupController.open] resolves with why the list closed.
  final CoilPopupController? controller;

  @override
  Widget build(BuildContext context) => _SelectCore<T>(
    options: options,
    semanticLabel: semanticLabel,
    invalid: invalid,
    picked: values,
    multiple: true,
    onPick: switch (onChanged) {
      final onChanged? => (_, picked) => onChanged(picked),
      null => null,
    },
    placeholder: placeholder,
    icon: icon,
    indicator: indicator,
    checkmark: checkmark,
    sheetTitle: sheetTitle,
    presentation: presentation,
    size: size,
    focusNode: focusNode,
    autofocus: autofocus,
    motion: motion,
    style: style,
    controller: controller,
  );
}

class _SelectCore<T> extends StatefulWidget {
  const _SelectCore({
    required this.options,
    required this.semanticLabel,
    required this.invalid,
    required this.picked,
    required this.multiple,
    required this.onPick,
    required this.placeholder,
    required this.icon,
    required this.indicator,
    required this.checkmark,
    required this.sheetTitle,
    required this.presentation,
    required this.size,
    required this.focusNode,
    required this.autofocus,
    required this.motion,
    required this.style,
    required this.controller,
  });

  final List<CoilOption<T>> options;
  final String? semanticLabel;
  final bool invalid;
  final Set<T> picked;
  final bool multiple;

  /// Reports the toggled or picked value and the new set.
  final void Function(T value, Set<T> picked)? onPick;
  final Widget placeholder;
  final Widget? icon;
  final Widget? indicator;
  final Widget? checkmark;
  final Widget? sheetTitle;
  final CoilPresentation? presentation;
  final CoilSize? size;
  final FocusNode? focusNode;
  final bool autofocus;
  final CoilMotion? motion;
  final CoilSelectStyle? style;
  final CoilPopupController? controller;

  @override
  State<_SelectCore<T>> createState() => _SelectCoreState<T>();
}

class _SelectCoreState<T> extends State<_SelectCore<T>> {
  FocusNode? _ownFocusNode;
  FocusNode get _focusNode =>
      widget.focusNode ??
      (_ownFocusNode ??= FocusNode(debugLabel: 'CoilSelect'));

  CoilPopupController? _ownController;
  CoilPopupController get _controller =>
      widget.controller ?? (_ownController ??= CoilPopupController());

  final _states = WidgetStatesController();

  /// Whether the list opened from the keyboard: then a row starts active.
  bool _keyboard = false;

  /// Holds a single-choice list open after a pick.
  Timer? _acknowledge;

  bool get _enabled => widget.onPick != null;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onOpenChanged);
  }

  @override
  void didUpdateWidget(_SelectCore<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.controller ?? _ownController;
    if (old != _controller) {
      old?.removeListener(_onOpenChanged);
      _controller.addListener(_onOpenChanged);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onOpenChanged);
    _acknowledge?.cancel();
    _ownController?.dispose();
    _ownFocusNode?.dispose();
    _states.dispose();
    super.dispose();
  }

  void _onOpenChanged() {
    if (!_controller.isOpen) _acknowledge?.cancel();
    setState(() {});
  }

  void _show({required bool keyboard}) {
    if (!_enabled) return;
    _keyboard = keyboard;
    unawaited(_controller.open());
  }

  Widget _buildList(BuildContext context, CoilPopupHandle popup) {
    final sheet = popup.presentation.usesSheetPanel;
    // The sheet is a touch surface whatever the tier: touch-sized rows.
    final metrics = sheet
        ? CoilTheme.metricsOf(
            context,
            tier: CoilTier.touch,
            size: CoilSize.regular,
          )
        : CoilTheme.metricsOf(context);
    return _withMotion(
      MotorInspectionScope(
        group: 'CoilSelect',
        child: CoilOptionList<T>(
          options: widget.options,
          picked: widget.picked,
          multiple: widget.multiple,
          checkmark: widget.checkmark,
          metrics: metrics,
          style: _resolveStyle(context, metrics),
          keyboardOpened: _keyboard,
          selectedFill: !sheet,
          fullEmphasis: sheet || CoilTheme.tierOf(context) == CoilTier.touch,
          onPick: (value) {
            final picked = widget.picked;
            if (widget.multiple) {
              widget.onPick?.call(
                value,
                picked.contains(value)
                    ? ({...picked}..remove(value))
                    : {...picked, value},
              );
              return;
            }
            widget.onPick?.call(value, {value});
            // Hold the list open long enough to see the check draw and the
            // selected fill land on the picked row, with the page already
            // handed back.
            popup.release();
            _acknowledge = Timer(
              CoilTheme.motionOf(
                context,
                override: widget.motion,
              ).acknowledgeDuration,
              () => popup.close(.selected),
            );
          },
          onDismiss: popup.close,
        ),
      ),
    );
  }

  /// Applies the per-instance motion to [child]'s subtree.
  Widget _withMotion(Widget child) {
    final override = widget.motion;
    // Always wrapped, so setting or clearing [motion] at runtime doesn't
    // move [child] in the tree (an open list would lose its state).
    return CoilTheme.override(
      transform: (t) => override == null ? t : t.copyWith(motion: override),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pointerTier = CoilTheme.tierOf(context) == CoilTier.pointer;
    return CoilAdaptivePopup(
      controller: _controller,
      presentation: widget.presentation,
      traits: () => CoilOverlayTraits(
        kind: CoilOverlayKind.select,
        itemCount: widget.options.length,
        multiSelect: widget.multiple,
      ),
      // Pointer: a 300 px cap. Touch popovers list at most eight rows, so
      // only the room on screen bounds them.
      maxHeight: pointerTier ? 300 : double.infinity,
      motion: widget.motion,
      content: _buildList,
      popover: (context, content) {
        final metrics = CoilTheme.metricsOf(context);
        final style = _resolveStyle(context, metrics);
        return CoilPopoverSurface(
          color: style.surface,
          // Concentric with the rows: their radius + the popup's inset.
          radius: CoilTheme.radiiOf(context).concentric(
            style.radius!,
            metrics.popupInset,
            innerExtent: metrics.controlHeight,
          ),
          child: content,
        );
      },
      sheet: (context, content) =>
          CoilSheetPanel(title: widget.sheetTitle, child: content),
      child: CoilFieldControl(
        onLabelTap: _enabled ? _focusNode.requestFocus : null,
        child: _withMotion(Builder(builder: _buildTrigger)),
      ),
    );
  }

  CoilSelectStyle _resolveStyle(
    BuildContext context,
    CoilMetrics metrics, {
    bool invalid = false,
  }) => CoilSelectStyle.fallback(
    CoilTheme.of(context),
    metrics,
    invalid: invalid,
  ).merge(CoilTheme.styleOf<CoilSelectStyle>(context)).merge(widget.style);

  Widget _buildTrigger(BuildContext context) {
    final metrics = CoilTheme.metricsOf(context, size: widget.size);
    final invalid =
        widget.invalid || (CoilFieldScope.maybeOf(context)?.invalid ?? false);
    final style = _resolveStyle(context, metrics, invalid: invalid);
    final picked = [
      for (final option in widget.options)
        if (widget.picked.contains(option.value)) option,
    ];
    final label = pickedLabel(
      picked,
      multiple: widget.multiple,
      placeholder: widget.placeholder,
      placeholderColor: style.placeholder!,
    );
    // Screen readers hear the picked options' text as the value; without
    // it they read the labels themselves.
    final value = pickedSemanticValue(picked);
    final motion = CoilTheme.motionOf(context);
    // A new value blur-fades in over the old one.
    final switched = MotionSwitcher(
      motion: motion.fade,
      exitMotion: motion.fadeExit,
      debugLabel: 'CoilSelect.label',
      transitionBuilder: CoilBlurFade.transition(
        blur: CoilBlurFade.defaultBlur / 2,
        scale: 1,
      ),
      layoutBuilder: (current, previous) => Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [...previous, ?current],
      ),
      child: KeyedSubtree(
        key: _PickedKey([for (final o in picked) o.value]),
        child: ExcludeSemantics(excluding: value != null, child: label),
      ),
    );

    return MotorInspectionScope(
      group: 'CoilSelect',
      child: Semantics(
        button: true,
        enabled: _enabled,
        label: widget.semanticLabel,
        validationResult: invalid
            ? ui.SemanticsValidationResult.invalid
            : ui.SemanticsValidationResult.none,
        expanded: _controller.isOpen,
        onTap: _enabled ? () => _show(keyboard: false) : null,
        value: value,
        child: Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.arrowDown): _OpenIntent(),
            SingleActivator(LogicalKeyboardKey.arrowUp): _OpenIntent(),
          },
          child: Actions(
            actions: {
              _OpenIntent: CallbackAction<_OpenIntent>(
                onInvoke: (_) => _show(keyboard: true),
              ),
            },
            child: CoilInteraction(
              onPressed: _enabled
                  ? () => _show(
                      keyboard:
                          CoilInputModality.instance.value ==
                          CoilModality.keyboard,
                    )
                  : null,
              focusNode: _focusNode,
              autofocus: widget.autofocus,
              statesController: _states,
              excludeFromSemantics: true,
              builder: (context, states, _) => CoilSelectTrigger(
                metrics: metrics,
                style: style,
                states: {
                  ...states,
                  if (invalid) WidgetState.error,
                  // The list shows where the pointer is while open.
                  if (_controller.isOpen) WidgetState.selected,
                },
                icon: widget.icon,
                indicator: widget.indicator,
                label: switched,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keys the trigger's label by the picked values, so the label switches only
/// when they change.
class _PickedKey extends LocalKey {
  const _PickedKey(this.values);

  final List<Object?> values;

  @override
  bool operator ==(Object other) =>
      other is _PickedKey && listEquals(other.values, values);

  @override
  int get hashCode => Object.hashAll(values);
}

/// Opens the list from the keyboard, with its first or selected row active.
class _OpenIntent extends Intent {
  const _OpenIntent();
}
