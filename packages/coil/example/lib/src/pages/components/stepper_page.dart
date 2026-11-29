import 'package:coil/coil.dart';
import 'package:coil_example/src/registry.dart';
import 'package:coil_example/src/widgets/catalog_page.dart';
import 'package:coil_example/src/widgets/reference.dart';
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

const stepperEntry = CatalogEntry(
  slug: 'stepper',
  title: 'Stepper',
  group: CatalogGroup.groupedControls,
  summary:
      'Steps a number with minus and plus, takes any typed value, and can '
      'turn into a scrubber while held.',
  page: StepperPage.new,
);

/// The playground's button choice: each variant's own, or one look for all.
enum _Buttons {
  auto(null),
  primary(CoilButtonVariant.primary),
  brand(CoilButtonVariant.brand),
  secondary(CoilButtonVariant.secondary),
  tertiary(CoilButtonVariant.tertiary),
  ghost(CoilButtonVariant.ghost);

  const _Buttons(this.variant);

  final CoilButtonVariant? variant;
}

class StepperPage extends StatefulWidget {
  const StepperPage({super.key});

  @override
  State<StepperPage> createState() => _StepperPageState();
}

class _StepperPageState extends State<StepperPage> {
  var _guests = 2.0;
  var _variant = CoilStepperVariant.field;
  var _buttons = _Buttons.auto;
  var _compact = false;
  var _disabled = false;

  @override
  Widget build(BuildContext context) => CatalogPage(
    title: 'Stepper',
    summary:
        'Minus and plus move to the previous or next step, and a tap on the '
        'number lets you type any value. Wrapped in a scrub source, dragging '
        'it sideways (or holding it) turns it into a slider that follows '
        'your finger from where it is.',
    hero: const SetLoggerDemo(),
    usage: '''
CoilScrubScope(
  child: Builder(
    builder: (context) => scrubbing
        ? CoilSlider(
            label: const Text('Weight'),
            min: 20,
            max: 120,
            steps: weights,
            value: weight,
            onChanged: setWeight,
            scrub: CoilScrubScope.of(context),
          )
        : CoilScrubSource(
            onScrubStart: () => setState(() => scrubbing = true),
            onScrubEnd: () => setState(() => scrubbing = false),
            child: CoilStepper(
              steps: weights,
              value: weight,
              onChanged: setWeight,
            ),
          ),
  ),
)''',
    notes: const [
      CatalogNote(
        'Steps',
        'Minus and plus walk the steps. A typed value between two steps goes '
            'to the nearest step in the direction you press, not a whole step '
            'away.',
      ),
      CatalogNote(
        'Typing',
        'Tap the number, or press Enter on it, to type. Any number is kept, '
            'within min and max. Enter or leaving the field applies it; Esc '
            'cancels.',
      ),
      CatalogNote(
        'Keyboard',
        'The stepper is one tab stop: Tab skips the buttons, and the up and '
            'down arrows step the value. Keyboard focus rings the whole '
            'stepper.',
      ),
      CatalogNote(
        'Scrubbing',
        'Drag the stepper sideways, or hold it still for a moment and '
            'drag. The slider starts where the value is and moves by how far '
            'your finger travels, measured against the width it grows into, '
            'so it keeps pace however the layout changes meanwhile. A tap '
            'still steps, and a number being typed keeps its own drags.',
      ),
    ],
    children: [
      DemoSection(
        title: 'Playground',
        description:
            'Field puts ghost buttons inside an outline. Attached makes the '
            'buttons the ends of the outline, so a filled button covers it. '
            'Segmented is one filled control split by hairlines, and Split is '
            'two buttons around a larger number. Any button look works with '
            'any variant, and buttonBuilder replaces the buttons altogether.',
        controls: DemoControls(
          children: [
            DemoControl.choice(
              label: 'Variant',
              value: _variant,
              values: CoilStepperVariant.values,
              labelOf: (v) => v.name,
              onChanged: (v) => setState(() => _variant = v),
            ),
            DemoControl.choice(
              label: 'Buttons',
              value: _buttons,
              values: _Buttons.values,
              labelOf: (v) => v.name,
              onChanged: (v) => setState(() => _buttons = v),
            ),
            DemoControl.toggle(
              label: 'Compact',
              value: _compact,
              onChanged: (v) => setState(() => _compact = v),
            ),
            DemoControl.toggle(
              label: 'Disabled',
              value: _disabled,
              onChanged: (v) => setState(() => _disabled = v),
            ),
          ],
        ),
        child: SizedBox(
          width: 200,
          child: CoilStepper(
            semanticLabel: 'Guests',
            variant: _variant,
            buttonVariant: _buttons.variant,
            size: _compact ? CoilSize.compact : null,
            min: 1,
            max: 12,
            value: _guests,
            onChanged: _disabled ? null : (v) => setState(() => _guests = v),
          ),
        ),
      ),
    ],
  );
}

/// Weight and reps of a set, as a workout logger shows them.
///
/// Holding the weight turns it into a full-width slider over the same
/// steps: the reps make room, and the weight follows the finger only once
/// it moves.
class SetLoggerDemo extends StatefulWidget {
  const SetLoggerDemo({super.key});

  @override
  State<SetLoggerDemo> createState() => _SetLoggerDemoState();
}

class _SetLoggerDemoState extends State<SetLoggerDemo> {
  static const _min = 20.0;
  static const _max = 120.0;
  static final _weights = [for (var w = _min; w <= _max; w += 2.5) w];

  var _weight = 60.0;
  var _reps = 8.0;
  var _scrubbing = false;

  static String _kg(double v) => '${v == v.roundToDouble() ? v.toInt() : v} kg';

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final colors = CoilTheme.of(context).colors;
    final label = text.caption.copyWith(color: colors.mutedForeground);
    return CoilScrubScope(
      child: SingleMotionBuilder(
        value: _scrubbing ? 1 : 0,
        motion: CoilTheme.motionOf(context).standard,
        builder: (context, t, _) => LayoutBuilder(
          builder: (context, constraints) {
            const gap = 12.0;
            final width = constraints.maxWidth;
            final half = (width - gap) / 2;
            final t1 = t.clamp(0.0, 1.0);
            final weightWidth = half + (width - half) * t1;
            final repsWidth = (width - weightWidth - gap * (1 - t1)).clamp(
              0.0,
              half,
            );
            return Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SizedBox(
                  width: weightWidth,
                  child: _column(
                    label,
                    'Weight',
                    _scrubbing
                        ? CoilSlider(
                            semanticLabel: 'Weight',
                            min: _min,
                            max: _max,
                            steps: _weights,
                            value: _weight,
                            valueBuilder: (_, v) => Text(_kg(v)),
                            semanticFormatter: _kg,
                            onChanged: (v) => setState(() => _weight = v),
                            scrub: CoilScrubScope.of(context),
                          )
                        : CoilScrubSource(
                            onScrubStart: () =>
                                setState(() => _scrubbing = true),
                            onScrubEnd: () =>
                                setState(() => _scrubbing = false),
                            child: CoilStepper(
                              semanticLabel: 'Weight',
                              min: 0,
                              steps: _weights,
                              value: _weight,
                              valueBuilder: (_, v) => Text(_kg(v)),
                              semanticFormatter: _kg,
                              onChanged: (v) => setState(() => _weight = v),
                            ),
                          ),
                  ),
                ),
                SizedBox(width: gap * (1 - t1)),
                SizedBox(
                  width: repsWidth,
                  child: Opacity(
                    opacity: 1 - t1,
                    child: UnconstrainedBox(
                      alignment: AlignmentDirectional.centerEnd,
                      constrainedAxis: Axis.vertical,
                      clipBehavior: Clip.hardEdge,
                      child: SizedBox(
                        width: half,
                        child: _column(
                          label,
                          'Reps',
                          CoilStepper(
                            semanticLabel: 'Reps',
                            min: 1,
                            value: _reps,
                            onChanged: (v) => setState(() => _reps = v),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _column(TextStyle label, String name, Widget control) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      Text(name, style: label),
      control,
    ],
  );
}

/// Every variant, with its default buttons and a few others: for reviews.
class StepperVariantsGallery extends StatelessWidget {
  const StepperVariantsGallery({super.key});

  static const rows = <(String, CoilStepperVariant, CoilButtonVariant?)>[
    ('field', CoilStepperVariant.field, null),
    (
      'field · secondary',
      CoilStepperVariant.field,
      CoilButtonVariant.secondary,
    ),
    ('attached', CoilStepperVariant.attached, null),
    ('attached · brand', CoilStepperVariant.attached, CoilButtonVariant.brand),
    (
      'attached · secondary',
      CoilStepperVariant.attached,
      CoilButtonVariant.secondary,
    ),
    ('segmented', CoilStepperVariant.segmented, null),
    ('split', CoilStepperVariant.split, null),
    ('split · primary', CoilStepperVariant.split, CoilButtonVariant.primary),
    ('split · ghost', CoilStepperVariant.split, CoilButtonVariant.ghost),
  ];

  @override
  Widget build(BuildContext context) {
    final text = CoilTheme.textOf(context);
    final muted = CoilTheme.of(context).colors.mutedForeground;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 14,
      children: [
        for (final (name, variant, buttons) in rows)
          Row(
            children: [
              SizedBox(
                width: 150,
                child: Text(name, style: text.caption.copyWith(color: muted)),
              ),
              Expanded(
                child: CoilStepper(
                  variant: variant,
                  buttonVariant: buttons,
                  min: 0,
                  step: 2.5,
                  value: 62.5,
                  valueBuilder: (_, v) => Text(_SetLoggerDemoState._kg(v)),
                  onChanged: (_) {},
                ),
              ),
            ],
          ),
      ],
    );
  }
}
