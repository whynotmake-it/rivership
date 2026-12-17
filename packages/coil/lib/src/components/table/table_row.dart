import 'dart:ui' show SemanticsRole;

import 'package:coil/foundation.dart';
import 'package:coil/primitives.dart';
import 'package:coil/src/components/table/table_column.dart';
import 'package:coil/src/components/table/table_style.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// The motions a body row animates on, resolved from its tracks.
typedef TableRowMotions = ({
  Motion press,
  Motion pressExit,
  Motion rule,
  Motion ruleExit,
  Motion label,
});

/// One body row.
///
/// It draws only its label colors, its rule and its own press fill on touch;
/// the table's layer paints the highlight and the selection underneath.
class TableBodyRow<T> extends StatefulWidget {
  /// Creates a body row.
  const TableBodyRow({
    required this.index,
    required this.row,
    required this.columns,
    required this.widths,
    required this.focused,
    required this.labels,
    required this.selected,
    required this.nextSelected,
    required this.last,
    required this.metrics,
    required this.style,
    required this.motions,
    required this.onActivate,
    required this.onToggle,
    super.key,
  });

  /// The row's position, as the hover region knows it.
  final int index;

  /// The row's data.
  final T row;

  /// The columns.
  final List<CoilTableColumn<T>> columns;

  /// The resolved column widths.
  final List<double> widths;

  /// Whether this is the row the keyboard acts on.
  final bool focused;

  /// Accessible names for the row actions.
  final CoilTableLabels labels;

  /// Whether the row is selected.
  final bool selected;

  /// Whether the next row is selected, so the rule between them hides.
  final bool nextSelected;

  /// Whether this is the last row, which has no rule.
  final bool last;

  /// The table's metrics.
  final CoilMetrics metrics;

  /// The table's resolved style.
  final CoilTableStyle style;

  /// The row's motions.
  final TableRowMotions motions;

  /// Opens this row.
  final ValueChanged<T>? onActivate;

  /// Toggles this row's selection.
  final ValueChanged<T>? onToggle;

  @override
  State<TableBodyRow<T>> createState() => _TableBodyRowState<T>();
}

class _TableBodyRowState<T> extends State<TableBodyRow<T>> {
  final _states = WidgetStatesController();

  @override
  void initState() {
    super.initState();
    if (widget.focused) _reveal();
  }

  @override
  void didUpdateWidget(TableBodyRow<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focused &&
        (!oldWidget.focused || oldWidget.index != widget.index)) {
      _reveal();
    }
  }

  // Reveal the row in a scrolling page after layout, including after a sort.
  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.focused) context.findRenderObject()?.showOnScreen();
    });
  }

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TableBodyRow(:index, :metrics, :style, :motions) = widget;
    final lit = CoilHoverRegion.maybeOf(context)?.activeIndex;
    final color = style.cellLabel!.resolve({
      if (lit == index) WidgetState.hovered,
      if (widget.selected) WidgetState.selected,
    })!;
    // The rule hides where a fill touches it, so fills read as one shape.
    final ruleHidden =
        widget.last ||
        lit == index ||
        lit == index + 1 ||
        widget.selected ||
        widget.nextSelected;
    final radius = BorderRadius.circular(style.radius!);
    final tap = widget.onActivate ?? widget.onToggle;
    final onPressed = tap == null ? null : () => tap(widget.row);

    return Semantics(
      container: true,
      role: SemanticsRole.row,
      focused: widget.focused ? true : null,
      selected: widget.onToggle != null || widget.selected
          ? widget.selected
          : null,
      onTap: onPressed,
      customSemanticsActions: {
        if (widget.onToggle case final toggle? when widget.onActivate != null)
          CustomSemanticsAction(
            label: widget.selected
                ? widget.labels.deselectRowLabel
                : widget.labels.selectRowLabel,
          ): () =>
              toggle(widget.row),
      },
      child: CoilInteractionDetector(
        states: _states,
        enabled: onPressed != null,
        onTap: onPressed,
        excludeFromSemantics: true,
        child: ListenableBuilder(
          listenable: _states,
          builder: (context, child) {
            final states = CoilInteractionDetector.statesFor(
              _states.value,
              enabled: onPressed != null,
            );
            final pressed = states.contains(WidgetState.pressed);
            return MotionBuilder<Color>(
              // A finger pressing a row gets a fill that ends with the
              // press; hovering pointers already show the highlight.
              value: pressed && !states.contains(WidgetState.hovered)
                  ? style.pressedFill!
                  : style.pressedFill!.withValues(alpha: 0),
              converter: MotionConverter.colorRgb,
              motion: pressed ? motions.press : motions.pressExit,
              debugLabel: 'CoilTable row press',
              builder: (context, fill, child) => DecoratedBox(
                decoration: ShapeDecoration(
                  color: fill,
                  shape: RoundedSuperellipseBorder(borderRadius: radius),
                ),
                child: child,
              ),
              child: child,
            );
          },
          child: MotionBuilder<Color>(
            value: ruleHidden ? style.rule!.withValues(alpha: 0) : style.rule!,
            converter: MotionConverter.colorRgb,
            motion: ruleHidden ? motions.ruleExit : motions.rule,
            debugLabel: 'CoilTable rule',
            builder: (context, rule, child) => DecoratedBox(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: rule)),
              ),
              child: child,
            ),
            child: MotionBuilder<Color>(
              value: color,
              converter: MotionConverter.colorRgb,
              motion: motions.label,
              debugLabel: 'CoilTable row label',
              builder: (context, color, _) => IconTheme(
                data: IconThemeData(
                  size: metrics.iconSize,
                  applyTextScaling: true,
                  color: color,
                ),
                child: DefaultTextStyle(
                  style: style.cellStyle!.copyWith(color: color),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  child: Row(
                    children: [
                      for (final (i, column) in widget.columns.indexed)
                        SizedBox(
                          width: widget.widths[i],
                          child: Semantics(
                            container: true,
                            role: SemanticsRole.cell,
                            child: _CellFrame(
                              metrics: metrics,
                              text: style.cellStyle!,
                              child: Align(
                                alignment: column.alignment,
                                heightFactor: 1,
                                child: column.cellBuilder(context, widget.row),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The empty state: [child] centered over [rows] rows' height, as one row with
/// one cell for assistive technology.
///
/// Each row is framed like a body row around one line of
/// [CoilTableStyle.cellStyle], so the height follows the text scale as real
/// rows do.
class TableEmptyRow extends StatelessWidget {
  /// Creates the empty state.
  const TableEmptyRow({
    required this.rows,
    required this.metrics,
    required this.style,
    required this.child,
    super.key,
  });

  /// How many rows of height to hold.
  final int rows;

  /// The table's metrics.
  final CoilMetrics metrics;

  /// The table's resolved style.
  final CoilTableStyle style;

  /// What to show; nothing when null.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      role: SemanticsRole.row,
      child: Semantics(
        container: true,
        role: SemanticsRole.cell,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < rows; i++)
                  _CellFrame(
                    metrics: metrics,
                    text: style.cellStyle!,
                    child: CoilLineBox(
                      style: style.cellStyle!,
                      child: const SizedBox.shrink(),
                    ),
                  ),
              ],
            ),
            DefaultTextStyle(
              style: style.cellStyle!.copyWith(
                color: CoilTheme.of(context).colors.mutedForeground,
              ),
              textAlign: TextAlign.center,
              child: child ?? const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

/// A body cell's box: at least a control tall, padded like a control
/// around a line of [text].
class _CellFrame extends StatelessWidget {
  const _CellFrame({
    required this.metrics,
    required this.text,
    required this.child,
  });

  final CoilMetrics metrics;
  final TextStyle text;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: metrics.controlHeight),
    child: Padding(
      padding: EdgeInsets.symmetric(
        horizontal: metrics.controlPaddingX,
        vertical: metrics.controlPaddingY(text),
      ),
      child: child,
    ),
  );
}
