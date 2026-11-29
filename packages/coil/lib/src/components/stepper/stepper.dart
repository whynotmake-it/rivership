/// @docImport 'package:coil/field.dart';
/// @docImport 'package:coil/slider.dart';
library;

import 'package:coil/button.dart';
import 'package:coil/foundation.dart';
import 'package:coil/primitives.dart';
import 'package:coil/src/components/stepper/stepper_style.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// The animated parts of a [CoilStepper], as Motor tracks.
///
/// Use these as keys of [CoilStepper.motions] or [CoilStepperStyle.motions].
final class CoilStepperTrack<T extends Object> extends Track<T> {
  CoilStepperTrack._(super.converter, {required String super.debugLabel});

  /// The outline color.
  ///
  /// Defaults to [CoilMotion.fade].
  static final border = CoilStepperTrack<Color>._(
    .colorRgb,
    debugLabel: 'CoilStepper.border',
  );

  /// The background color.
  ///
  /// Defaults to [CoilMotion.fade].
  static final fill = CoilStepperTrack<Color>._(
    .colorRgb,
    debugLabel: 'CoilStepper.fill',
  );
}

/// How a [CoilStepper] puts the number and its buttons together.
enum CoilStepperVariant {
  /// An outlined field like an input, with the buttons inside its edge.
  ///
  /// The buttons are [CoilButtonVariant.ghost] by default.
  field(CoilButtonVariant.ghost),

  /// An outlined field whose buttons are its ends: as tall as the field and
  /// with its corners, so a filled button covers the outline there.
  ///
  /// The buttons are [CoilButtonVariant.primary] by default.
  attached(CoilButtonVariant.primary),

  /// One filled control: minus, the number and plus, split by hairlines,
  /// like a segmented control.
  ///
  /// The buttons are [CoilButtonVariant.ghost] by default.
  segmented(CoilButtonVariant.ghost),

  /// Two separate buttons with the number between them, larger and with no
  /// box around it.
  ///
  /// The buttons are [CoilButtonVariant.secondary] by default.
  split(CoilButtonVariant.secondary);

  const CoilStepperVariant(this._buttonVariant);

  final CoilButtonVariant _buttonVariant;
}

/// What a [CoilStepper.buttonBuilder] builds: the minus or the plus.
@immutable
class CoilStepperButton {
  /// Describes one of a stepper's buttons.
  const CoilStepperButton({
    required this.increase,
    required this.onPressed,
    required this.icon,
    required this.semanticLabel,
    required this.focusNode,
  });

  /// Whether this is the plus (true) or the minus (false).
  final bool increase;

  /// Steps the value; null at the end the button moves toward.
  final VoidCallback? onPressed;

  /// The theme's [CoilIconRole.increment] or [CoilIconRole.decrement] icon.
  final Widget icon;

  /// The button's name for assistive technology, such as "Increase Weight".
  final String semanticLabel;

  /// A focus node that Tab skips: the stepper is one tab stop, and the
  /// arrow keys step it. Give it to the button.
  final FocusNode focusNode;
}

/// A number with a minus and a plus button, which can also be typed.
///
/// The stepper is controlled: it shows [value] and asks for changes through
/// [onChanged].
///
/// Minus and plus move to the previous and next allowed value: every [step]
/// from [min] (or from 0 without a [min]), or the values in [steps]. A value
/// between two steps, such as one that was typed, goes to the nearest step in
/// that direction, not a whole step away.
///
/// A tap on the number, or Enter while it is focused, turns it into a field.
/// Any number can be typed there, on a step or not; it is only kept within
/// [min] and [max]. Enter, Done or leaving the field applies it, and Escape
/// leaves the value as it was. Up and down arrows on the focused number step
/// it.
///
/// The stepper is one tab stop, the number: Tab skips the buttons, as it
/// does a slider's track. Keyboard focus rings the whole stepper. Inside a
/// [CoilField], it takes the field's invalid state, and a tap on the label
/// opens the number for typing.
///
/// To scrub the value by holding the stepper and dragging, wrap it in a
/// [CoilScrubSource] and drive a [CoilSlider] with the same steps from the
/// scrub (see [CoilScrubScope]).
class CoilStepper extends StatefulWidget {
  /// Creates a stepper.
  const CoilStepper({
    required this.value,
    required this.onChanged,
    super.key,
    this.min,
    this.max,
    this.step = 1,
    this.steps,
    this.valueBuilder,
    this.semanticFormatter,
    this.editFormatter,
    this.parser,
    this.editable = true,
    this.variant = CoilStepperVariant.field,
    this.buttonVariant,
    this.buttonBuilder,
    this.invalid = false,
    this.size,
    this.focusNode,
    this.autofocus = false,
    this.style,
    this.motion,
    this.motions,
    this.semanticLabel,
    this.increaseLabel = 'Increase',
    this.decreaseLabel = 'Decrease',
  }) : assert(step > 0, 'step must be positive'),
       assert(
         min == null || max == null || min <= max,
         'min must not be more than max',
       );

  /// The current value.
  final double value;

  /// Called with the new value.
  ///
  /// Null disables the stepper.
  final ValueChanged<double>? onChanged;

  /// The smallest value; none when null.
  final double? min;

  /// The largest value; none when null.
  final double? max;

  /// The distance between steps, counted from [min] (or 0), when [steps] is
  /// null.
  final double step;

  /// The values minus and plus move between, at any spacing, instead of
  /// [step].
  ///
  /// The order doesn't matter. Pass the same list to a [CoilSlider] that
  /// scrubs this stepper, so both stop at the same values.
  final List<double>? steps;

  /// Builds the shown value, styled by the stepper's text style.
  ///
  /// The default is a [Text] with up to two decimals and no trailing zeros,
  /// with a `.` decimal mark; it isn't localized.
  final Widget Function(BuildContext context, double value)? valueBuilder;

  /// The value as screen readers announce it.
  ///
  /// Defaults to the same plain number as [valueBuilder]'s default, so set
  /// both when the shown value isn't that number (a unit, a name).
  final String Function(double value)? semanticFormatter;

  /// The text the field opens with; the plain number by default.
  final String Function(double value)? editFormatter;

  /// Reads typed text back; null means it isn't a value and nothing changes.
  ///
  /// The default reads a number with a `.` or a `,` decimal mark.
  final double? Function(String text)? parser;

  /// Whether the number can be typed.
  final bool editable;

  /// How the number and the buttons are put together.
  final CoilStepperVariant variant;

  /// The minus and plus buttons' look; each [variant] has its own default.
  final CoilButtonVariant? buttonVariant;

  /// Builds the minus and plus buttons in place of Coil's, for a look the
  /// [buttonVariant] can't give.
  ///
  /// Wire the button to [CoilStepperButton.onPressed], which is null at an
  /// end, and give it [CoilStepperButton.semanticLabel].
  final Widget Function(BuildContext context, CoilStepperButton button)?
  buttonBuilder;

  /// Shows the invalid outline (typing wins).
  ///
  /// A [CoilField] with an error sets this for you.
  final bool invalid;

  /// Pins the stepper to one size step.
  ///
  /// Null follows [CoilAdaptiveScope].
  final CoilSize? size;

  /// The focus node of the number, the stepper's one tab stop.
  final FocusNode? focusNode;

  /// Whether the number takes focus when first built.
  final bool autofocus;

  /// Overrides for this stepper's look.
  final CoilStepperStyle? style;

  /// Overrides the theme's motion tokens ([CoilThemeData.motion]) for this
  /// instance.
  final CoilMotion? motion;

  /// Per-part motions for this instance, keyed by [CoilStepperTrack]s.
  ///
  /// They win over the style's [CoilStepperStyle.motions] and the tokens.
  final Map<CoilStepperTrack<Object>, Motion>? motions;

  /// What the value is, for assistive technology, such as "Weight".
  ///
  /// A [CoilField] around the stepper usually names it instead.
  final String? semanticLabel;

  /// The plus button's label for assistive technology, before
  /// [semanticLabel].
  final String increaseLabel;

  /// The minus button's label for assistive technology, before
  /// [semanticLabel].
  final String decreaseLabel;

  /// The value after [value] in [direction] (1 up, -1 down): the nearest
  /// allowed value past it, or null at an end.
  ///
  /// The steps are every [step] from [min] (or 0), or [steps]; the result
  /// stays within [min] and [max].
  static double? nextValue(
    double value,
    int direction, {
    double? min,
    double? max,
    double step = 1,
    List<double>? steps,
  }) {
    assert(direction == 1 || direction == -1, 'direction is 1 or -1');
    // Float noise, such as 0.1 + 0.2, shouldn't count as being past a step.
    final tolerance = (steps == null ? step : 1) * 1e-9;
    double? next;
    if (steps != null) {
      final sorted = [...steps]..sort();
      next = direction > 0
          ? sorted.where((s) => s > value + tolerance).firstOrNull
          : sorted.where((s) => s < value - tolerance).lastOrNull;
    } else {
      final origin = min ?? 0;
      final at = (value - origin) / step;
      final index = direction > 0
          ? (at + 1e-9).floorToDouble() + 1
          : (at - 1e-9).ceilToDouble() - 1;
      next = _clean(origin + index * step, step);
    }
    if (next == null) return null;
    if (min != null && next < min) return value > min ? min : null;
    if (max != null && next > max) return value < max ? max : null;
    return next;
  }

  /// [v] without the float noise a multiple of [step] picks up.
  static double _clean(double v, double step) {
    final decimals = _decimals(step);
    return double.parse(
      v.toStringAsFixed(decimals + 2 > 12 ? 12 : decimals + 2),
    );
  }

  static int _decimals(double v) {
    final text = v.toString();
    final dot = text.indexOf('.');
    if (text.contains('e')) return 10;
    return dot < 0 ? 0 : text.length - dot - 1;
  }

  @override
  State<CoilStepper> createState() => _CoilStepperState();
}

class _CoilStepperState extends State<CoilStepper> {
  bool _editing = false;
  final _text = TextEditingController();
  final _fieldFocus = FocusNode(debugLabel: 'CoilStepper.field');
  FocusNode? _ownFocus;
  FocusNode get _focus =>
      widget.focusNode ?? (_ownFocus ??= FocusNode(debugLabel: 'CoilStepper'));

  /// The number's hover and focus, which the whole box shows.
  final _numberStates = WidgetStatesController();

  /// The buttons' nodes: Tab skips them, so the stepper is one stop.
  final _decreaseFocus = FocusNode(
    debugLabel: 'CoilStepper.decrease',
    skipTraversal: true,
  );
  final _increaseFocus = FocusNode(
    debugLabel: 'CoilStepper.increase',
    skipTraversal: true,
  );

  bool get _enabled => widget.onChanged != null;

  @override
  void initState() {
    super.initState();
    _fieldFocus.addListener(_onFieldFocus);
    _numberStates.addListener(_onNumberStates);
  }

  @override
  void dispose() {
    _fieldFocus
      ..removeListener(_onFieldFocus)
      ..dispose();
    _numberStates
      ..removeListener(_onNumberStates)
      ..dispose();
    _decreaseFocus.dispose();
    _increaseFocus.dispose();
    _text.dispose();
    _ownFocus?.dispose();
    super.dispose();
  }

  void _onNumberStates() => setState(() {});

  @override
  void didUpdateWidget(CoilStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled && _editing) setState(() => _editing = false);
  }

  void _onFieldFocus() {
    if (!_fieldFocus.hasFocus && _editing) _commit(refocus: false);
  }

  static String _plain(double v) {
    final fixed = v.toStringAsFixed(2);
    return fixed.contains('.')
        ? fixed.replaceFirst(RegExp(r'\.?0+$'), '')
        : fixed;
  }

  static double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  String _semantic(double v) => (widget.semanticFormatter ?? _plain)(v);

  double _limit(double v) {
    final min = widget.min;
    final max = widget.max;
    if (min != null && v < min) return min;
    if (max != null && v > max) return max;
    return v;
  }

  double? _next(double from, int direction) => CoilStepper.nextValue(
    from,
    direction,
    min: widget.min,
    max: widget.max,
    step: widget.step,
    steps: widget.steps,
  );

  void _set(double v) {
    if (v != widget.value) widget.onChanged?.call(v);
  }

  /// Minus or plus: from the typed value while the field is open.
  void _bump(int direction) {
    if (!_enabled) return;
    var from = widget.value;
    if (_editing) {
      from = _typed() ?? from;
      setState(() => _editing = false);
    }
    final next = _next(from, direction);
    if (next != null) {
      _set(next);
    } else if (from != widget.value) {
      _set(from);
    }
  }

  double? _typed() {
    final v = (widget.parser ?? _parse)(_text.text);
    return v == null || !v.isFinite ? null : _limit(v);
  }

  void _startEdit() {
    if (!_enabled || !widget.editable || _editing) return;
    _text.value = TextEditingValue(
      text: (widget.editFormatter ?? _plain)(widget.value),
    );
    _text.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _text.text.length,
    );
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editing) _fieldFocus.requestFocus();
    });
  }

  void _commit({bool refocus = true}) {
    if (!_editing) return;
    final v = _typed();
    setState(() => _editing = false);
    if (v != null) _set(v);
    if (refocus) _focus.requestFocus();
  }

  void _cancel() {
    if (!_editing) return;
    setState(() => _editing = false);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = CoilTheme.of(context);
    final metrics = CoilTheme.metricsOf(context, size: widget.size);
    final variant = widget.variant;
    final style = CoilStepperStyle.fallback(
      theme,
      metrics,
      variant,
    ).merge(CoilTheme.styleOf<CoilStepperStyle>(context)).merge(widget.style);
    final invalid =
        widget.invalid || (CoilFieldScope.maybeOf(context)?.invalid ?? false);
    final number = _numberStates.value;
    final hovered =
        _enabled && !_editing && number.contains(WidgetState.hovered);
    final states = <WidgetState>{
      if (_editing) WidgetState.focused,
      if (hovered) WidgetState.hovered,
      if (invalid) WidgetState.error,
      if (!_enabled) WidgetState.disabled,
    };
    // Keyboard focus on the number rings the whole stepper, as a slider's
    // row does; typing shows in the outline instead, as an input's does.
    final ringed = !_editing && number.contains(WidgetState.focused);
    final value = widget.value;
    final down = _enabled ? _next(value, -1) : null;
    final up = _enabled ? _next(value, 1) : null;
    final label = widget.semanticLabel;
    final inset = style.buttonInset!;
    final radius = style.radius!;
    final height = style.height!;

    Widget button(int direction) {
      final increase = direction > 0;
      final name = increase ? widget.increaseLabel : widget.decreaseLabel;
      final enabled = (increase ? up : down) != null;
      final spec = CoilStepperButton(
        increase: increase,
        onPressed: enabled ? () => _bump(direction) : null,
        icon: CoilIcon(
          increase ? CoilIconRole.increment : CoilIconRole.decrement,
        ),
        semanticLabel: label == null ? name : '$name $label',
        focusNode: increase ? _increaseFocus : _decreaseFocus,
      );
      final custom = widget.buttonBuilder;
      if (custom != null) return custom(context, spec);
      final buttonVariant = widget.buttonVariant ?? variant._buttonVariant;
      return switch (variant) {
        // Inside the outline, concentric with it.
        // A square as far from the top and bottom as from the side, whatever
        // the tier's button heights.
        CoilStepperVariant.field => Padding(
          padding: EdgeInsets.all(inset),
          child: SizedBox.square(
            dimension: height - inset * 2,
            child: CoilButton.icon(
              variant: buttonVariant,
              size: CoilSize.compact,
              semanticLabel: spec.semanticLabel,
              focusNode: spec.focusNode,
              onPressed: spec.onPressed,
              icon: spec.icon,
              style: CoilButtonStyle(
                radius: radius - inset,
                minHeight: height - inset * 2,
              ),
            ),
          ),
        ),
        // As tall as the box and with its corners, so a filled button covers
        // the outline at that end.
        CoilStepperVariant.attached ||
        CoilStepperVariant.segmented => CoilButton.icon(
          variant: buttonVariant,
          size: widget.size,
          semanticLabel: spec.semanticLabel,
          focusNode: spec.focusNode,
          onPressed: spec.onPressed,
          icon: spec.icon,
          style: CoilButtonStyle(radius: radius, minHeight: height),
        ),
        CoilStepperVariant.split => CoilButton.icon(
          variant: buttonVariant,
          size: widget.size,
          semanticLabel: spec.semanticLabel,
          focusNode: spec.focusNode,
          onPressed: spec.onPressed,
          icon: spec.icon,
          style: CoilButtonStyle(minHeight: height),
        ),
      };
    }

    // Tabular whatever the style says, so the number keeps its width as it
    // steps, as the slider's value does.
    final text = style.textStyle!.tabular;
    final center = _editing
        ? _field(style, text)
        : _number(text, value: value, up: up, down: down);

    final divider = style.divider;
    final row = SizedBox(
      height: height,
      child: Row(
        children: [
          button(-1),
          if (divider != null && variant == CoilStepperVariant.segmented)
            _Hairline(color: divider, length: height / 2),
          Expanded(child: center),
          if (divider != null && variant == CoilStepperVariant.segmented)
            _Hairline(color: divider, length: height / 2),
          button(1),
        ],
      ),
    );

    final fade = CoilTheme.motionOf(context, override: widget.motion).fade;
    Motion colorMotion(CoilStepperTrack<Object> track) =>
        CoilTheme.trackMotionOf(
          context,
          track,
          instance: widget.motions,
          styled: style.motions,
          token: fade,
          spatial: false,
        );
    const none = Color(0x00000000);
    final border = style.border?.resolve(states) ?? none;
    final fill = style.fill?.resolve(states) ?? none;
    final outlined =
        variant == CoilStepperVariant.field ||
        variant == CoilStepperVariant.attached;
    final box = TrackBuilder(
      initialValues: [
        CoilStepperTrack.border.value(border),
        CoilStepperTrack.fill.value(fill),
      ],
      animations: [
        CoilStepperTrack.border([
          .to(border, motion: colorMotion(CoilStepperTrack.border)),
        ]),
        CoilStepperTrack.fill([
          .to(fill, motion: colorMotion(CoilStepperTrack.fill)),
        ]),
      ],
      // The outline goes under the buttons, so a filled one covers it.
      builder: (context, value, child) {
        final edge = value(CoilStepperTrack.border);
        return DecoratedBox(
          decoration: CoilRelief.decorate(
            ShapeDecoration(
              color: value(CoilStepperTrack.fill),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(radius),
                side: edge.a == 0 ? BorderSide.none : BorderSide(color: edge),
              ),
            ),
            // An outlined stepper is a field, a well under a plastic theme.
            outlined
                ? CoilTheme.reliefOf(
                    context,
                    CoilReliefRole.field,
                    override: style.plasticity,
                    hover: hovered ? 1 : 0,
                    enabled: _enabled,
                  )
                : null,
          ),
          child: child,
        );
      },
      child: row,
    );
    final onLabelTap = !_enabled
        ? null
        : widget.editable
        ? _startEdit
        : _focus.requestFocus;
    return CoilFieldControl(
      onLabelTap: onLabelTap,
      child: CoilFocusRing(
        visible: ringed,
        borderRadius: BorderRadius.circular(radius),
        child: Opacity(
          opacity: _enabled ? 1 : metrics.disabledOpacity,
          child: box,
        ),
      ),
    );
  }

  /// The number at rest: a focus stop that opens the field and steps on up
  /// and down.
  Widget _number(
    TextStyle text, {
    required double value,
    required double? up,
    required double? down,
  }) {
    final shown = _semantic(value);
    final number = Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: DefaultTextStyle(
          style: text,
          maxLines: 1,
          softWrap: false,
          child:
              widget.valueBuilder?.call(context, value) ?? Text(_plain(value)),
        ),
      ),
    );
    return Semantics(
      label: widget.semanticLabel,
      value: shown,
      increasedValue: up == null ? null : _semantic(up),
      decreasedValue: down == null ? null : _semantic(down),
      onIncrease: up == null ? null : () => _set(up),
      onDecrease: down == null ? null : () => _set(down),
      onTap: _enabled && widget.editable ? _startEdit : null,
      textField: _enabled && widget.editable,
      child: ExcludeSemantics(
        child: Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.arrowUp): _StepIntent(1),
            SingleActivator(LogicalKeyboardKey.arrowDown): _StepIntent(-1),
          },
          child: Actions(
            actions: {
              _StepIntent: CallbackAction<_StepIntent>(
                onInvoke: (i) => _bump(i.direction),
              ),
            },
            child: CoilInteraction(
              focusNode: _focus,
              autofocus: widget.autofocus,
              statesController: _numberStates,
              excludeFromSemantics: true,
              mouseCursor: widget.editable && _enabled
                  ? SystemMouseCursors.text
                  : null,
              onPressed: _enabled
                  ? (widget.editable ? _startEdit : () {})
                  : null,
              // The box shows the states, and the ring goes around it.
              builder: (context, states, child) => child!,
              child: SizedBox.expand(child: number),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(CoilStepperStyle style, TextStyle text) => Center(
    child: Semantics(
      container: true,
      label: widget.semanticLabel,
      child: CoilTextFieldCore(
        controller: _text,
        focusNode: _fieldFocus,
        style: text,
        textAlign: TextAlign.center,
        cursorColor: style.cursorColor,
        cursorWidth: 1,
        selectionColor: style.selectionColor,
        keyboardType: TextInputType.numberWithOptions(
          decimal: true,
          signed: widget.min == null || widget.min! < 0,
        ),
        textInputAction: TextInputAction.done,
        autocorrect: false,
        enableSuggestions: false,
        onSubmitted: (_) => _commit(),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.escape): _CancelIntent(),
        },
        actions: {
          _CancelIntent: CallbackAction<_CancelIntent>(
            onInvoke: (_) => _cancel(),
          ),
        },
      ),
    ),
  );
}

class _StepIntent extends Intent {
  const _StepIntent(this.direction);

  final int direction;
}

class _CancelIntent extends Intent {
  const _CancelIntent();
}

/// A vertical hairline between the segments of a
/// [CoilStepperVariant.segmented] stepper.
class _Hairline extends StatelessWidget {
  const _Hairline({required this.color, required this.length});

  final Color color;
  final double length;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 1,
    height: length,
    child: ColoredBox(color: color),
  );
}
