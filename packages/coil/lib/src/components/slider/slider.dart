/// @docImport 'package:coil/stepper.dart';
library;

import 'package:coil/foundation.dart';
import 'package:coil/primitives.dart';
import 'package:coil/src/components/slider/range_slider.dart';
import 'package:coil/src/components/slider/slider_core.dart';
import 'package:coil/src/components/slider/slider_scale.dart';
import 'package:coil/src/components/slider/slider_style.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// The animated parts of a [CoilSlider] or a [CoilRangeSlider], as Motor
/// tracks.
///
/// Use these as keys of [CoilSlider.motions], [CoilRangeSlider.motions], or
/// [CoilSliderStyle.motions]. A custom motion replaces both the enter and the
/// exit of its part.
final class CoilSliderTrack<T extends Object> extends Track<T> {
  CoilSliderTrack._(super.converter, {required String super.debugLabel});

  /// A thumb and the fill moving to a new value.
  ///
  /// While dragging a continuous slider they follow the pointer directly; with
  /// steps they spring to each step. Both thumbs of a range use it. Defaults
  /// to [CoilMotion.standard].
  static final thumb = CoilSliderTrack<double>._(
    .single,
    debugLabel: 'CoilSlider.thumb',
  );

  /// The hover preview bar's end, springing from the nearest thumb toward
  /// the hover.
  ///
  /// The hover bubble rides it once the two meet. Defaults to
  /// [CoilMotion.quick].
  static final preview = CoilSliderTrack<double>._(
    .single,
    debugLabel: 'CoilSlider.preview',
  );

  /// The preview bar's opacity.
  ///
  /// Defaults to [CoilMotion.fade].
  static final previewOpacity = CoilSliderTrack<double>._(
    .single,
    debugLabel: 'CoilSlider.previewOpacity',
  );

  /// The value bubble's or the value tooltips' opacity.
  ///
  /// Defaults to [CoilMotion.fade].
  static final bubble = CoilSliderTrack<double>._(
    .single,
    debugLabel: 'CoilSlider.bubble',
  );

  /// A handle line's color.
  ///
  /// Defaults to [CoilMotion.fade].
  static final handle = CoilSliderTrack<Color>._(
    .colorRgb,
    debugLabel: 'CoilSlider.handle',
  );

  /// The pill's step dots growing while the slider is hovered.
  ///
  /// Defaults to [CoilMotion.standard].
  static final dots = CoilSliderTrack<double>._(
    .single,
    debugLabel: 'CoilSlider.dots',
  );

  /// The label and value turning foreground and semibold, and the handle
  /// growing.
  ///
  /// Defaults to [CoilMotion.fade].
  static final emphasis = CoilSliderTrack<double>._(
    .single,
    debugLabel: 'CoilSlider.emphasis',
  );
}

/// Visual track and thumb style for a [CoilSlider] or [CoilRangeSlider].
enum CoilSliderVariant {
  /// A full-width row with a continuous fill and a handle line.
  scrubber,

  /// Like [scrubber], plus a dot at every step.
  ///
  /// Requires [CoilSlider.divisions] or [CoilSlider.steps].
  pips,

  /// A thin pill track with a knob, between the label and the value.
  pill,

  /// Like [pill], plus a small dot at every step, hidden under the fill.
  ///
  /// Requires [CoilSlider.divisions] or [CoilSlider.steps].
  pillPips,
}

/// How and where a [CoilSlider] or [CoilRangeSlider] displays its value.
enum CoilSliderValueDisplay {
  /// As text at the end of the row, or after the pill.
  text,

  /// As [text], turning into an editable field on click, tap, or Enter on a
  /// focused thumb.
  ///
  /// Enter or Done applies the typed number, clamped to the range and snapped
  /// to a step; Escape leaves it unchanged. Leaving the field applies it too.
  editable,

  /// In a tooltip over each thumb while the slider is hovered, pressed, or
  /// focused with the keyboard.
  ///
  /// No separate value text is shown.
  tooltip,
}

/// What a drag on a [CoilSlider] does with the value.
enum CoilSliderDrag {
  /// A press jumps the value to the pointer, and the drag carries it there.
  jump,

  /// A press leaves the value where it is, and the drag moves it by how far
  /// the pointer travels: across the whole track for the whole range.
  ///
  /// A drag past an end holds the value there, and coming back moves it
  /// again at once. Taps change nothing; keys and screen readers work as
  /// usual.
  relative,
}

/// A slider for one value between [min] and [max].
///
/// The slider is controlled: it shows [value] and asks for changes through
/// [onChanged].
///
/// Dragging moves the value with the pointer and never coasts. A tap jumps.
/// A pointer that hovers previews the value under it. A touch shows the
/// value above the thumb.
///
/// Values snap to [divisions] equal steps, or to the values in [steps]. A
/// stepped slider triggers [CoilHapticEvent.step] as a drag or tap moves it
/// to another step; keys and screen readers don't.
///
/// Arrows step by one step, or 1 % when continuous. Shift+arrow, Page Up
/// and Page Down move 10 %. Home and End go to [min] and [max]. Left and
/// right follow the reading direction.
///
/// With [drag] set to [CoilSliderDrag.relative], a drag moves the value from
/// where it is instead of jumping to the pointer. A [scrub] drives the
/// slider the same way from a hold that started elsewhere, such as on a
/// [CoilStepper] inside a [CoilScrubSource].
///
/// For two values, use [CoilRangeSlider]. The animated parts are
/// [CoilSliderTrack] values; override them with [motions].
class CoilSlider extends StatelessWidget {
  /// Creates a slider.
  const CoilSlider({
    required this.value,
    required this.onChanged,
    super.key,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.steps,
    this.onChangeStart,
    this.onChangeEnd,
    this.label,
    this.valueBuilder,
    this.semanticFormatter,
    this.editFormatter,
    this.editParser,
    this.variant = CoilSliderVariant.scrubber,
    this.valueDisplay = CoilSliderValueDisplay.text,
    this.size,
    this.focusNode,
    this.autofocus = false,
    this.statesController,
    this.motion,
    this.motions,
    this.style,
    this.semanticLabel,
    this.drag = CoilSliderDrag.jump,
    this.scrub,
  }) : assert(min < max, 'min must be less than max'),
       assert(
         divisions == null || divisions > 0,
         'divisions must be positive',
       ),
       assert(
         divisions == null || steps == null,
         'use divisions or steps, not both',
       ),
       assert(
         (variant != CoilSliderVariant.pips &&
                 variant != CoilSliderVariant.pillPips) ||
             divisions != null ||
             steps != null,
         'pips need divisions or steps',
       );

  /// The current value, between [min] and [max].
  final double value;

  /// Called with the new value, snapped to [divisions] or [steps].
  ///
  /// Null disables the slider.
  final ValueChanged<double>? onChanged;

  /// The smallest value.
  final double min;

  /// The largest value.
  final double max;

  /// How many equal steps [min]..[max] is split into.
  ///
  /// Null, with no [steps], is continuous.
  final int? divisions;

  /// The values the slider can take, at any spacing, between [min] and [max];
  /// usually the first is [min] and the last is [max].
  ///
  /// The order doesn't matter. Arrows walk the list, and pips sit at each
  /// value.
  final List<double>? steps;

  /// Called with the current value when a change starts: a drag, a tap, a
  /// key, a typed value or a screen reader action.
  final ValueChanged<double>? onChangeStart;

  /// Called with the new value when that change ends.
  final ValueChanged<double>? onChangeEnd;

  /// The text before the track.
  ///
  /// It is built once, so a [GlobalKey] on it is safe.
  final Widget? label;

  /// Builds the value for the value text and the bubbles, styled by the
  /// slider's text style.
  ///
  /// The default is a [Text] with up to two decimals and no trailing zeros,
  /// with a `.` decimal mark; it isn't localized.
  ///
  /// The value text keeps the width of the widest value it can show, so it
  /// never moves the track: with up to 50 stops that is every stop, and
  /// beyond that only the ends and the current value.
  final Widget Function(BuildContext context, double value)? valueBuilder;

  /// The value as screen readers announce it.
  ///
  /// Defaults to the same plain number as [valueBuilder]'s default, so set both
  /// when the shown value isn't that number (a unit, a name).
  final String Function(double value)? semanticFormatter;

  /// The text a value field opens with, under
  /// [CoilSliderValueDisplay.editable].
  ///
  /// Defaults to the plain number.
  final String Function(double value)? editFormatter;

  /// Reads a typed value back, under [CoilSliderValueDisplay.editable].
  ///
  /// Null means the text isn't a value, and nothing changes. Defaults to
  /// [double.tryParse].
  final double? Function(String text)? editParser;

  /// How the track looks.
  final CoilSliderVariant variant;

  /// Where the value shows, and whether it can be typed.
  final CoilSliderValueDisplay valueDisplay;

  /// Pins the slider to one size step.
  ///
  /// Null follows [CoilAdaptiveScope].
  final CoilSize? size;

  /// The focus node.
  final FocusNode? focusNode;

  /// Whether to take focus when first built.
  final bool autofocus;

  /// Observes, and can force, hover/focus/press states.
  final WidgetStatesController? statesController;

  /// Overrides the theme's motion tokens ([CoilThemeData.motion]) for this
  /// instance.
  final CoilMotion? motion;

  /// Per-part motions for this instance, keyed by [CoilSliderTrack]s.
  ///
  /// They win over the style's [CoilSliderStyle.motions] and the tokens.
  final Map<CoilSliderTrack<Object>, Motion>? motions;

  /// Overrides for this slider's look.
  final CoilSliderStyle? style;

  /// A label for assistive technology when [label] is not plain text.
  final String? semanticLabel;

  /// What a drag on the track does with the value.
  final CoilSliderDrag drag;

  /// A scrub that drives this slider while it is active, as a relative drag
  /// by the scrubbing finger (see [CoilSliderDrag.relative]).
  ///
  /// Get one from [CoilScrubScope.of]. The slider can appear after the scrub
  /// started: it picks it up from the scrub's origin, so the travel of the
  /// drag that started it counts too (a hold starts still). The finger's
  /// travel counts against the track the slider has at the scope's full
  /// width ([CoilScrub.extent]), so a slider that grows into the scope while
  /// it is scrubbed keeps pace with the finger from the start.
  ///
  /// The scrub calls [onChangeStart] when it starts driving the slider and
  /// [onChangeEnd] when the finger lifts.
  final CoilScrub? scrub;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    final onChangeStart = this.onChangeStart;
    final onChangeEnd = this.onChangeEnd;
    return SliderCore(
      values: [value.clamp(min, max)],
      onChanged: onChanged == null ? null : (v) => onChanged(v.single),
      onChangeStart: onChangeStart == null
          ? null
          : (v) => onChangeStart(v.single),
      onChangeEnd: onChangeEnd == null ? null : (v) => onChangeEnd(v.single),
      scale: SliderScale(
        min: min,
        max: max,
        divisions: divisions,
        steps: steps,
      ),
      label: label,
      valueBuilder: valueBuilder,
      semanticFormatter: semanticFormatter,
      editFormatter: editFormatter,
      editParser: editParser,
      variant: variant,
      valueDisplay: valueDisplay,
      size: size,
      focusNode: focusNode,
      autofocus: autofocus,
      statesController: statesController,
      motion: motion,
      motions: motions,
      style: style,
      semanticLabel: semanticLabel,
      thumbLabels: const [],
      relative: drag == CoilSliderDrag.relative,
      scrub: scrub,
    );
  }
}
